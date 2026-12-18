import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'glass.dart';
import 'ui_strings.dart';
import 'store.dart';
import 'text_utils.dart';

/// Phase 3 — Edit PDF (honest slice).
///
/// Viewing uses Android's framework PdfRenderer through the native
/// channel: no new dependency, real rendering of any PDF the device
/// can open. Page reorder/rotate/delete and freehand/highlight
/// annotations work on a working copy; exporting writes a new PDF
/// whose pages are rendered images (clearly labelled in the UI), so
/// original text is not selectable in the edited copy.
///
/// Not included, and not faked: text search/extraction (PdfRenderer
/// exposes no text), form filling, OCR, redaction and true text
/// replacement. Those need a full PDF engine and are documented as
/// gaps in docs/parity.md.

class PdfPageRef {
  final int source; // index in the original PDF
  int rotation; // 0, 90, 180, 270 (clockwise, view + export)
  PdfPageRef(this.source, [this.rotation = 0]);
}

class PdfStroke {
  final List<Offset> points; // normalised 0..1 page coordinates
  final int color;
  final double width; // normalised to page width
  final bool highlight;
  const PdfStroke(this.points, this.color, this.width, this.highlight);

  Map<String, dynamic> toJson() => {
        'p': [for (final o in points) [o.dx, o.dy]],
        'c': color,
        'w': width,
        'h': highlight,
      };

  static PdfStroke? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final pts = <Offset>[];
    final list = raw['p'];
    if (list is List) {
      for (final pair in list) {
        if (pair is List && pair.length >= 2) {
          pts.add(Offset((pair[0] as num).toDouble().clamp(0, 1),
              (pair[1] as num).toDouble().clamp(0, 1)));
        }
      }
    }
    if (pts.isEmpty) return null;
    return PdfStroke(
      pts,
      (raw['c'] as num?)?.toInt() ?? 0xFFED5325,
      (raw['w'] as num?)?.toDouble() ?? 0.006,
      raw['h'] == true,
    );
  }
}

/// Pure page-list operations, unit-tested.
class PdfPageOps {
  static List<PdfPageRef> move(List<PdfPageRef> pages, int from, int to) {
    if (from < 0 || from >= pages.length) return pages;
    final target = to.clamp(0, pages.length - 1);
    final copy = [...pages];
    final item = copy.removeAt(from);
    copy.insert(target, item);
    return copy;
  }

  static int rotate(int rotation) => (rotation + 90) % 360;
}

enum _Tool { view, draw, highlight }

class PdfEditorScreen extends StatefulWidget {
  final DocStore store;
  final String name;
  final String path;
  final int size;
  final String lang;
  const PdfEditorScreen({
    super.key,
    required this.store,
    required this.name,
    required this.path,
    required this.size,
    this.lang = 'en',
  });
  @override
  State<PdfEditorScreen> createState() => _PdfEditorScreenState();
}

class _PdfEditorScreenState extends State<PdfEditorScreen> {
  bool _loading = true;
  String? _error;
  List<List<double>> _sizes = []; // points, per source page
  List<PdfPageRef> _pages = [];
  int _current = 0;
  int _direction = 1;
  _Tool _tool = _Tool.view;
  int _color = 0xFFED5325;
  bool _busy = false;

  final Map<int, Uint8List> _pageCache = {};
  final Map<int, Uint8List> _thumbCache = {};
  final Map<String, Future<Uint8List>> _inflight = {};
  final Map<int, List<PdfStroke>> _annotations = {};
  List<Offset> _liveStroke = [];

  FolioStrings get strings => FolioStrings(widget.lang);
  String get _annotationKey =>
      widget.store.annotationKey(widget.name, widget.size);
  PdfPageRef? get _ref =>
      _pages.isEmpty ? null : _pages[_current.clamp(0, _pages.length - 1)];

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    FolioFiles.pdfClose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final info = await FolioFiles.pdfOpen(widget.path);
      final count = (info['pageCount'] as num?)?.toInt() ?? 0;
      if (count <= 0) throw StateError(strings.pdfNoPages);
      final rawSizes = info['sizes'];
      _sizes = [
        if (rawSizes is List)
          for (final s in rawSizes)
            if (s is List && s.length >= 2)
              [(s[0] as num).toDouble(), (s[1] as num).toDouble()],
      ];
      while (_sizes.length < count) {
        _sizes.add([595, 842]);
      }
      _pages = [for (var i = 0; i < count; i++) PdfPageRef(i)];
      final saved = await widget.store.loadAnnotations(_annotationKey);
      final raw = saved['annotations'];
      if (raw is Map) {
        raw.forEach((key, value) {
          final page = int.tryParse('$key');
          if (page == null || value is! List) return;
          final strokes = <PdfStroke>[
            for (final s in value)
              if (PdfStroke.fromJson(s) != null) PdfStroke.fromJson(s)!,
          ];
          if (strokes.isNotEmpty) _annotations[page] = strokes;
        });
      }
      if (!mounted) return;
      setState(() => _loading = false);
      _prefetch();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<Uint8List> _render(int source, int width) {
    final cache = width <= 220 ? _thumbCache : _pageCache;
    final hit = cache[source];
    if (hit != null) return Future.value(hit);
    final key = '$source@$width';
    return _inflight.putIfAbsent(key, () async {
      try {
        final bytes = await FolioFiles.pdfRender(source, width);
        cache[source] = bytes;
        // Keep memory bounded on long documents.
        if (_pageCache.length > 8) {
          _pageCache.removeWhere((k, _) => k != source);
        }
        return bytes;
      } finally {
        _inflight.remove(key);
      }
    });
  }

  void _prefetch() {
    final ref = _ref;
    if (ref == null) return;
    for (final i in [_current - 1, _current, _current + 1]) {
      if (i >= 0 && i < _pages.length) {
        _render(_pages[i].source, 1080).ignore();
      }
    }
  }

  void _go(int index) {
    if (_pages.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _direction = index >= _current ? 1 : -1;
      _current = index.clamp(0, _pages.length - 1);
    });
    _prefetch();
  }

  Future<void> _persistAnnotations() async {
    await widget.store.saveAnnotations(_annotationKey, {
      'name': widget.name,
      'annotations': {
        for (final e in _annotations.entries)
          '${e.key}': [for (final s in e.value) s.toJson()],
      },
    });
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  // ---- page operations ------------------------------------------------

  void _rotate() {
    final ref = _ref;
    if (ref == null) return;
    setState(() => ref.rotation = PdfPageOps.rotate(ref.rotation));
  }

  Future<void> _deletePage() async {
    if (_pages.length <= 1) {
      _snack(strings.pdfAtLeastOnePage);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.deletePageTitle(_current + 1)),
        content: Text(strings.deletePageBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.delete)),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _pages.removeAt(_current);
      _current = _current.clamp(0, _pages.length - 1);
    });
    _prefetch();
  }

  void _move(int delta) {
    final target = _current + delta;
    if (target < 0 || target >= _pages.length) return;
    setState(() {
      _pages = PdfPageOps.move(_pages, _current, target);
      _current = target;
    });
    _prefetch();
  }

  // ---- annotations ------------------------------------------------------

  void _finishStroke() {
    final ref = _ref;
    if (ref == null || _liveStroke.length < 2) {
      setState(() => _liveStroke = []);
      return;
    }
    final highlight = _tool == _Tool.highlight;
    final stroke = PdfStroke(
      List.of(_liveStroke),
      highlight ? 0xFFFFD54F : _color,
      highlight ? 0.035 : 0.006,
      highlight,
    );
    setState(() {
      (_annotations[ref.source] ??= []).add(stroke);
      _liveStroke = [];
    });
    _persistAnnotations();
  }

  void _undoStroke() {
    final ref = _ref;
    final list = ref == null ? null : _annotations[ref.source];
    if (list == null || list.isEmpty) return;
    setState(() => list.removeLast());
    _persistAnnotations();
  }

  void _clearStrokes() {
    final ref = _ref;
    if (ref == null) return;
    setState(() => _annotations.remove(ref.source));
    _persistAnnotations();
  }

  // ---- export -----------------------------------------------------------

  /// Compose one edited page (rotation + annotations) to PNG bytes.
  Future<Uint8List> _composePage(PdfPageRef ref, int exportWidth) async {
    // Bypass the view cache for export widths.
    final png = exportWidth == 1480
        ? await _render(ref.source, 1480)
        : await FolioFiles.pdfRender(ref.source, exportWidth);
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final rotated = ref.rotation == 90 || ref.rotation == 270;
    final outW = rotated ? image.height : image.width;
    final outH = rotated ? image.width : image.height;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Offset.zero & Size(outW.toDouble(), outH.toDouble()),
        Paint()..color = Colors.white);
    canvas.save();
    canvas.translate(outW / 2, outH / 2);
    canvas.rotate(ref.rotation * 3.141592653589793 / 180);
    canvas.drawImage(
        image, Offset(-image.width / 2, -image.height / 2), Paint());
    // Strokes are stored in unrotated page space; draw them in the
    // same rotated frame so they stay glued to the page content.
    final strokes = _annotations[ref.source] ?? const <PdfStroke>[];
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = Color(stroke.color)
            .withValues(alpha: stroke.highlight ? 0.45 : 1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke.width * image.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = Path();
      for (var i = 0; i < stroke.points.length; i++) {
        final p = stroke.points[i];
        final x = (p.dx - 0.5) * image.width;
        final y = (p.dy - 0.5) * image.height;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
    final picture = recorder.endRecording();
    final out = await picture.toImage(outW, outH);
    try {
      final data = await out.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError(strings.pageComposeFailed);
      return data.buffer.asUint8List();
    } finally {
      out.dispose();
      picture.dispose();
      image.dispose();
    }
  }

  Future<void> _exportEdited({required bool share}) async {
    if (_busy || _pages.isEmpty) return;
    setState(() => _busy = true);
    final progress = ValueNotifier<(int, int)>((0, _pages.length));
    var progressOpen = false;
    void closeProgress() {
      if (progressOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      progressOpen = false;
    }

    try {
      progressOpen = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: ValueListenableBuilder<(int, int)>(
            valueListenable: progress,
            builder: (context, value, _) {
              final (done, total) = value;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.preparingPdf,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(
                    value: total <= 0 ? null : done / total,
                    color: const Color(0xFFED5325),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  const SizedBox(height: 12),
                  Text(strings.renderingPage(done.clamp(0, total), total)),
                ],
              );
            },
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final meta = await widget.store.readMeta();
      final dpi = (meta['exportDpi'] as num?)?.toInt() ?? 200;
      final pdf = pw.Document(title: widget.name, creator: 'Folio PDF Studio');
      var done = 0;
      for (final ref in _pages) {
        final pageWidthPt = _sizes[ref.source][0];
        final exportWidth =
            (pageWidthPt * dpi / 72).round().clamp(600, 3500);
        final png = await _composePage(ref, exportWidth);
        final size = _sizes[ref.source];
        final rotated = ref.rotation == 90 || ref.rotation == 270;
        final w = rotated ? size[1] : size[0];
        final h = rotated ? size[0] : size[1];
        pdf.addPage(pw.Page(
          pageFormat: PdfPageFormat(w, h),
          margin: pw.EdgeInsets.zero,
          build: (context) => pw.Image(pw.MemoryImage(png),
              width: w, height: h, fit: pw.BoxFit.fill),
        ));
        progress.value = (++done, _pages.length);
        await Future<void>.delayed(Duration.zero);
      }
      final bytes = await pdf.save();
      closeProgress();
      final base = safeFileBase(
          widget.name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), ''));
      final name = '$base-edited.pdf';
      if (share) {
        final ok = await FolioFiles.shareFile(name, 'application/pdf', bytes);
        if (!ok) _snack(strings.shareFailed);
      } else {
        final savedName =
            await FolioFiles.saveFile(name, 'application/pdf', bytes);
        if (savedName == null) {
          _snack(strings.saveCancelled);
        } else if (mounted) {
          showSuccessSnack(context, strings.savedFileNamed(savedName));
        }
      }
    } catch (e) {
      closeProgress();
      _snack(strings.exportFailed(e));
    } finally {
      // Dispose after the dialog exit animation finishes.
      Future<void>.delayed(
          const Duration(milliseconds: 450), progress.dispose);
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final ref = _ref;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name,
            maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4))),
            )
          else
            PopupMenuButton<String>(
              tooltip: strings.exportEditedCopy,
              onSelected: (v) => _exportEdited(share: v == 'share'),
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'save', child: Text(strings.saveEditedPdf)),
                PopupMenuItem(
                    value: 'share', child: Text(strings.shareEditedPdf)),
              ],
              icon: const Icon(Icons.ios_share),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(strings.couldNotOpenPdfBody(_error ?? ''),
                        textAlign: TextAlign.center),
                  ),
                )
              : Column(
                  children: [
                    Expanded(child: _pageView(ref!)),
                    _thumbnails(),
                    _toolbar(),
                  ],
                ),
    );
  }

  Widget _pageView(PdfPageRef ref) {
    final size = _sizes[ref.source];
    final rotated = ref.rotation == 90 || ref.rotation == 270;
    final aspect = rotated ? size[1] / size[0] : size[0] / size[1];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: AnimatedSwitcher(
            duration: Duration(
                milliseconds: folioReducedMotion(context) ? 0 : 340),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeOutCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                        begin: Offset(0.045 * _direction, 0),
                        end: Offset.zero)
                    .animate(anim),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey('${ref.source}-${ref.rotation}'),
              child: _pageSurface(ref),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageSurface(PdfPageRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final surface = Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder<Uint8List>(
              future: _render(ref.source, 1080),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const ColoredBox(
                    color: Colors.white,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return FadeIn(
                  key: ValueKey('page-img-${ref.source}'),
                  child: RotatedBox(
                    quarterTurns: ref.rotation ~/ 90,
                    child: Image.memory(snapshot.data!,
                        fit: BoxFit.fill, gaplessPlayback: true),
                  ),
                );
              },
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _StrokePainter(
                    strokes: _annotations[ref.source] ?? const [],
                    live: _liveStroke,
                    liveHighlight: _tool == _Tool.highlight,
                    liveColor: _color,
                    rotation: ref.rotation,
                  ),
                ),
              ),
            ),
          ],
        );
        final framed = DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(10), child: surface),
        );
        if (_tool == _Tool.view) {
          return InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: framed,
          );
        }
        // Drawing: map touches into unrotated normalised page space.
        Offset toPage(Offset local) {
          var x = local.dx / constraints.maxWidth;
          var y = local.dy / constraints.maxHeight;
          switch (ref.rotation) {
            case 90:
              final t = x;
              x = y;
              y = 1 - t;
              break;
            case 180:
              x = 1 - x;
              y = 1 - y;
              break;
            case 270:
              final t = x;
              x = 1 - y;
              y = t;
              break;
          }
          return Offset(x.clamp(0, 1), y.clamp(0, 1));
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) =>
              setState(() => _liveStroke = [toPage(d.localPosition)]),
          onPanUpdate: (d) => setState(
              () => _liveStroke = [..._liveStroke, toPage(d.localPosition)]),
          onPanEnd: (_) => _finishStroke(),
          onPanCancel: () => setState(() => _liveStroke = []),
          child: framed,
        );
      },
    );
  }

  Widget _thumbnails() {
    return SizedBox(
      height: 76,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: _pages.length,
        itemBuilder: (context, i) {
          final ref = _pages[i];
          final selected = i == _current;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Pressable(
              scale: 0.94,
              onTap: () => _go(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                width: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFFED5325)
                        : Colors.black.withValues(alpha: 0.12),
                    width: selected ? 2.2 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: FutureBuilder<Uint8List>(
                    future: _render(ref.source, 160),
                      builder: (context, snapshot) => snapshot.hasData
                        ? FadeIn(
                            key: ValueKey('thumb-${ref.source}'),
                            child: Image.memory(snapshot.data!,
                                fit: BoxFit.cover))
                        : const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _toolbar() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget toolButton(_Tool tool, IconData icon, String label) {
      final selected = _tool == tool;
      return Expanded(
        child: Pressable(
          onTap: () => setState(() => _tool = tool),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? (dark
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFDEDDE3))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 19),
                Text(label, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ),
      );
    }

    Widget action(IconData icon, String tip, VoidCallback? onTap) {
      return Pressable(
        scale: 0.88,
        child: IconButton(
          onPressed: onTap,
          icon: Icon(icon, size: 21),
          tooltip: tip,
          visualDensity: VisualDensity.compact,
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                action(Icons.chevron_left, strings.previousPage,
                    _current > 0 ? () => _go(_current - 1) : null),
                Text('${_current + 1} / ${_pages.length}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                action(
                    Icons.chevron_right,
                    strings.nextPage,
                    _current < _pages.length - 1
                        ? () => _go(_current + 1)
                        : null),
                const Spacer(),
                action(Icons.rotate_right, strings.rotatePage, _rotate),
                action(Icons.arrow_back, strings.movePageEarlier,
                    _current > 0 ? () => _move(-1) : null),
                action(
                    Icons.arrow_forward,
                    strings.movePageLater,
                    _current < _pages.length - 1 ? () => _move(1) : null),
                action(Icons.delete_outline, strings.deletePage, _deletePage),
              ],
            ),
            const SizedBox(height: 6),
            Glass(
              radius: 99,
              padding: const EdgeInsets.all(5),
              child: Row(
                children: [
                  toolButton(_Tool.view, Icons.pan_tool_outlined, strings.view),
                  toolButton(_Tool.draw, Icons.draw_outlined, strings.draw),
                  toolButton(
                      _Tool.highlight, Icons.highlight_outlined, strings.highlight),
                ],
              ),
            ),
            if (_tool != _Tool.view)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    for (final c in const [
                      0xFFED5325,
                      0xFF1C1C1E,
                      0xFF1565C0,
                      0xFF2E7D32,
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Pressable(
                          scale: 0.85,
                          onTap: () => setState(() => _color = c),
                          child: AnimatedContainer(
                            duration:
                                const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _color == c
                                    ? const Color(0xFFED5325)
                                    : Colors.black26,
                                width: _color == c ? 2.6 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _undoStroke,
                      icon: const Icon(Icons.undo, size: 18),
                      label: Text(strings.undo),
                    ),
                    TextButton(
                        onPressed: _clearStrokes, child: Text(strings.clear)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  final List<PdfStroke> strokes;
  final List<Offset> live;
  final bool liveHighlight;
  final int liveColor;
  final int rotation;
  const _StrokePainter({
    required this.strokes,
    required this.live,
    required this.liveHighlight,
    required this.liveColor,
    required this.rotation,
  });

  Offset _map(Offset p, Size size) {
    // Stored unrotated; rotate into display space.
    final (x, y) = switch (rotation) {
      90 => (1 - p.dy, p.dx),
      180 => (1 - p.dx, 1 - p.dy),
      270 => (p.dy, 1 - p.dx),
      _ => (p.dx, p.dy),
    };
    return Offset(x * size.width, y * size.height);
  }

  void _draw(Canvas canvas, Size size, List<Offset> points, int color,
      double width, bool highlight) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = Color(color).withValues(alpha: highlight ? 0.45 : 1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * size.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = _map(points[i], size);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      _draw(canvas, size, s.points, s.color, s.width, s.highlight);
    }
    _draw(canvas, size, live, liveHighlight ? 0xFFFFD54F : liveColor,
        liveHighlight ? 0.035 : 0.006, liveHighlight);
  }

  @override
  bool shouldRepaint(_StrokePainter old) =>
      old.strokes != strokes ||
      old.live != live ||
      old.rotation != rotation ||
      old.liveColor != liveColor ||
      old.liveHighlight != liveHighlight;
}

/// Helper for the Library entry point.
Future<void> openPdfEditor(BuildContext context, DocStore store,
    {String lang = 'en'}) async {
  final picked = await FolioFiles.pickPdf();
  if (picked == null || !context.mounted) return;
  final name = picked['name'] as String? ?? 'Document.pdf';
  final path = picked['path'] as String?;
  final size = (picked['size'] as num?)?.toInt() ?? 0;
  if (path == null) return;
  await Navigator.of(context).push(folioRoute(PdfEditorScreen(
    store: store,
    name: name,
    path: path,
    size: size,
    lang: lang,
  )));
}

// Kept for JSON shape documentation/tests.
String encodeAnnotations(Map<int, List<PdfStroke>> annotations) =>
    jsonEncode({
      for (final e in annotations.entries)
        '${e.key}': [for (final s in e.value) s.toJson()],
    });
