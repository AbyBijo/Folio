import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'file_import.dart';
import 'glass.dart';
import 'onboarding.dart';
import 'models.dart';
import 'page_render.dart';
import 'pdf_editor.dart';
import 'pdf_export.dart';
import 'store.dart';
import 'text_utils.dart';
import 'ui_strings.dart';

const folioOrange = Color(0xFFED5325);

void main() => runApp(const FolioApp());

class FolioApp extends StatefulWidget {
  const FolioApp({super.key});
  @override
  State<FolioApp> createState() => _FolioAppState();
}

class _FolioAppState extends State<FolioApp> {
  ThemeMode _mode = ThemeMode.system;
  String _lang = 'en';
  bool _splashDone = false;
  // Blur transition overlay (language / theme change): centred
  // lines over a blurred page; the change applies mid-blur.
  List<String>? _overlayLines;
  IconData? _overlayIcon;
  bool _overlayVisible = false;
  bool _overlayBusy = false;
  bool _onboarded = true;
  DocStore? _store;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final store = await DocStore.open();
    await store.loadCustomFonts();
    final meta = await store.readMeta();
    if (!mounted) return;
    setState(() {
      _store = store;
      _mode = switch (meta['appearance']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      _lang = meta['language'] == 'ml' ? 'ml' : 'en';
      _onboarded = meta['onboarded'] == true;
    });
  }

  bool get _reducedMotion =>
      WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
          .disableAnimations;

  /// Runs [apply] mid-blur under a centred overlay, like the
  /// language change. ~800 ms total; instant with reduced motion.
  Future<void> _blurTransition(
      List<String> lines, IconData? icon, Future<void> Function() apply) async {
    if (_overlayBusy) {
      await apply();
      return;
    }
    if (_reducedMotion) {
      await apply();
      return;
    }
    _overlayBusy = true;
    setState(() {
      _overlayLines = lines;
      _overlayIcon = icon;
      _overlayVisible = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (!mounted) return;
    await apply();
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    setState(() => _overlayVisible = false);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (mounted) {
      setState(() {
        _overlayLines = null;
        _overlayIcon = null;
      });
    }
    _overlayBusy = false;
  }

  Future<void> _setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    final strings = FolioStrings(_lang);
    final (label, icon) = switch (mode) {
      ThemeMode.light => (strings.lightMode, Icons.light_mode_outlined),
      ThemeMode.dark => (strings.darkMode, Icons.dark_mode_outlined),
      ThemeMode.system =>
        (strings.systemMode, Icons.brightness_auto_outlined),
    };
    await _blurTransition([label], icon, () async {
      if (mounted) setState(() => _mode = mode);
      final store = _store;
      if (store != null) {
        final meta = await store.readMeta();
        meta['appearance'] = mode.name;
        await store.writeMeta(meta);
      }
    });
  }

  Future<void> _finishOnboarding() async {
    setState(() => _onboarded = true);
    final store = _store;
    if (store != null) {
      final meta = await store.readMeta();
      meta['onboarded'] = true;
      await store.writeMeta(meta);
    }
  }

  Future<void> _setLang(String lang) async {
    if (lang == _lang) return;
    // Blur overlay: 'Changing language' in the language being left
    // and the language being entered, centred on two lines.
    await _blurTransition(
      [
        FolioStrings(_lang).changingLanguage,
        FolioStrings(lang).changingLanguage,
      ],
      Icons.language_outlined,
      () async {
        if (mounted) setState(() => _lang = lang);
        final store = _store;
        if (store != null) {
          final meta = await store.readMeta();
          meta['language'] = lang;
          await store.writeMeta(meta);
        }
      },
    );
  }

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: folioOrange,
      brightness: brightness,
      surface: dark ? const Color(0xFF1C1C1E) : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          dark ? Colors.black : const Color(0xFFF5F5F7),
      fontFamily: 'DM',
      fontFamilyFallback: const ['Mala'],
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? Colors.black : const Color(0xFFF5F5F7),
        foregroundColor: dark ? Colors.white : const Color(0xFF1C1C1E),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: dark ? const Color(0xFF1C1C1E) : Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
            color: dark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.04),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(99)),
        side: BorderSide.none,
        backgroundColor:
            dark ? const Color(0xFF1C1C1E) : const Color(0xFFECECF0),
        selectedColor: dark
            ? Colors.white.withValues(alpha: 0.16)
            : const Color(0xFFDEDDE3),
        labelStyle: TextStyle(
            color: dark ? Colors.white : const Color(0xFF1C1C1E),
            fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99))),
          side: const WidgetStatePropertyAll(BorderSide.none),
          backgroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? (dark
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFDEDDE3))
                  : (dark
                      ? const Color(0xFF1C1C1E)
                      : const Color(0xFFECECF0))),
          foregroundColor: WidgetStatePropertyAll(
              dark ? Colors.white : const Color(0xFF1C1C1E)),
          padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? const Color(0xFF1C1C1E) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: folioOrange,
        thumbColor: folioOrange,
        inactiveTrackColor: dark
            ? Colors.white.withValues(alpha: 0.18)
            : Colors.black.withValues(alpha: 0.10),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        minVerticalPadding: 10,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Folio — PDF Studio',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _mode,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final reduced = folioReducedMotion(context);
        return Stack(
          children: [
            // Colour transitions glide instead of snapping when the
            // theme flips mid-blur.
            AnimatedTheme(
              data: Theme.of(context),
              duration: Duration(milliseconds: reduced ? 0 : 450),
              curve: Curves.easeOutCubic,
              child: child ?? const SizedBox.shrink(),
            ),
            if (_overlayLines != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _overlayVisible ? 1 : 0,
                    duration:
                        Duration(milliseconds: reduced ? 0 : 260),
                    curve: Curves.easeOutCubic,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter:
                            ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        child: Container(
                          color: dark
                              ? Colors.black.withValues(alpha: 0.35)
                              : Colors.white.withValues(alpha: 0.35),
                          alignment: Alignment.center,
                          child: AnimatedScale(
                            scale: _overlayVisible ? 1 : 0.96,
                            duration: Duration(
                                milliseconds: reduced ? 0 : 320),
                            curve: Curves.easeOutCubic,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_overlayIcon != null) ...[
                                  Icon(_overlayIcon,
                                      size: 34,
                                      color:
                                          dark ? Colors.white : Colors.black),
                                  const SizedBox(height: 14),
                                ],
                                for (final (i, line)
                                    in _overlayLines!.indexed) ...[
                                  if (i > 0) const SizedBox(height: 8),
                                  Text(
                                    line,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          dark ? Colors.white : Colors.black,
                                      fontFamilyFallback: const ['Mala'],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      home: !_splashDone
          ? SplashScreen(onDone: () => setState(() => _splashDone = true))
          : _store == null
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()))
              : !_onboarded
                  ? OnboardingScreen(lang: _lang, onDone: _finishOnboarding)
                  : LibraryScreen(
                  store: _store!,
                  onAppearance: _setMode,
                  mode: _mode,
                  lang: _lang,
                  onLang: _setLang),
    );
  }
}

/// Single icon splash: brief, elegant, tap to skip.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.onDone});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700))
      ..forward();
    _timer = Timer(const Duration(milliseconds: 950), _finish);
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final curved =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    return Scaffold(
      backgroundColor: dark ? Colors.black : const Color(0xFFF9F4E9),
      body: GestureDetector(
        onTap: _finish,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.86, end: 1).animate(curved),
              child: const FolioLogo(size: 112),
            ),
          ),
        ),
      ),
    );
  }
}

/// Folded orange F from the reference header SVG.
class FolioLogo extends StatelessWidget {
  final double size;
  const FolioLogo({super.key, this.size = 30});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = folioOrange;
    final s = size.width / 36;
    Path poly(List<List<double>> pts) {
      final path = Path()..moveTo(pts[0][0] * s, pts[0][1] * s);
      for (final p in pts.skip(1)) {
        path.lineTo(p[0] * s, p[1] * s);
      }
      return path..close();
    }

    canvas.drawPath(
        poly([
          [3, 8], [27, 1], [27, 7], [9, 12], [9, 31], [3, 33]
        ]),
        paint);
    canvas.drawPath(
        poly([
          [11, 14], [33, 8], [33, 15], [18, 19], [18, 22], [30, 19],
          [30, 25], [18, 28], [18, 34], [11, 36]
        ]),
        paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LibraryScreen extends StatefulWidget {
  final DocStore store;
  final ValueChanged<ThemeMode> onAppearance;
  final ThemeMode mode;
  final String lang;
  final ValueChanged<String> onLang;
  const LibraryScreen(
      {super.key,
      required this.store,
      required this.onAppearance,
      required this.mode,
      this.lang = 'en',
      required this.onLang});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<FolioDoc> _docs = [];
  String _query = '';
  bool _loading = true;
  String _filter = 'all'; // all | favourites | trash | folder:<name>
  final Set<String> _leaving = {}; // cards sliding out (trash/restore)
  FolioStrings get strings => FolioStrings(widget.lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final docs = await widget.store.loadAll();
    final shared = await FolioFiles.sharedText();
    if (shared != null && shared.trim().isNotEmpty) {
      final doc = FolioDoc.blank(widget.store.newId())
        ..title = shared.trim().split('\n').first.replaceAll('#', '').trim()
        ..body = shared;
      if (doc.title.isEmpty) doc.title = strings.sharedText;
      await widget.store.save(doc);
      docs.insert(0, doc);
    }
    if (!mounted) return;
    setState(() {
      _docs = docs;
      _loading = false;
    });
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _success(String message) {
    if (mounted) showSuccessSnack(context, message);
  }

  /// Slide/fade a card out, then run [action] (trash, restore,
  /// delete-forever) so removal feels physical, not abrupt.
  Future<void> _animateOut(
      FolioDoc doc, Future<void> Function() action) async {
    if (folioReducedMotion(context)) {
      await action();
      return;
    }
    setState(() => _leaving.add(doc.id));
    await Future<void>.delayed(const Duration(milliseconds: 240));
    await action();
    if (mounted) setState(() => _leaving.remove(doc.id));
  }

  Future<void> _open(FolioDoc doc) async {
    await Navigator.of(context).push(folioRoute(
        EditorScreen(store: widget.store, doc: doc, lang: widget.lang)));
    _load();
  }

  Future<void> _newDoc() async {
    final doc = FolioDoc.blank(widget.store.newId());
    await widget.store.save(doc);
    _open(doc);
  }

  Future<void> _import() async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null) return;
      final name = picked['name'] as String? ?? strings.imported;
      final bytes = picked['bytes'] as Uint8List;
      final FolioDoc doc;
      if (name.toLowerCase().endsWith('.json') &&
          decodeTextBytes(bytes).contains('"folio"')) {
        final text = decodeTextBytes(bytes);
        doc = FolioDoc.fromBackup(text, widget.store.newId());
        for (final font in FolioDoc.backupFonts(text)) {
          try {
            await widget.store.addCustomFont(
                font['name'] as String? ?? strings.importedFont,
                base64Decode(font['data'] as String));
          } catch (_) {}
        }
      } else {
        final extracted = extractImportedText(name, bytes);
        if (extracted.kind == ImportKind.docUnsupported) {
          _snack(strings.docUnsupported);
          return;
        }
        if (extracted.kind == ImportKind.unsupported) {
          _snack(strings.fileTypeUnsupported);
          return;
        }
        if (extracted.text.isEmpty) {
          _snack(strings.fileEmpty);
          return;
        }
        doc = FolioDoc.blank(widget.store.newId())
          ..title = name.replaceAll(RegExp(r'\.[^.]+$'), '')
          ..body = extracted.text
          ..syntax = name.toLowerCase().endsWith('.md');
        if (doc.title.isEmpty) doc.title = strings.imported;
      }
      await widget.store.save(doc);
      _open(doc);
    } catch (e) {
      _snack(strings.importFailed(e));
    }
  }

  Future<void> _duplicate(FolioDoc doc) async {
    final copy = doc.duplicate(widget.store.newId());
    copy.title = '${doc.title} ${strings.copySuffix}';
    await widget.store.save(copy);
    _load();
  }

  Future<void> _emptyTrash() async {
    final trashed = _docs.where((d) => d.trashed).toList();
    if (trashed.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.emptyTrashTitle),
        content: Text(strings.emptyTrashBody(trashed.length)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.emptyTrash)),
        ],
      ),
    );
    if (ok != true) return;
    for (final doc in trashed) {
      await widget.store.delete(doc);
    }
    _success(strings.trashEmptied);
    _load();
  }

  Future<void> _delete(FolioDoc doc) async {
    if (!doc.trashed) {
      await _animateOut(doc, () async {
        doc.trashed = true;
        await widget.store.save(doc);
      });
      _snack(strings.movedToTrash);
      _load();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.deleteForeverTitle(doc.title)),
        content: Text(strings.cannotUndo),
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
    if (ok == true) {
      await _animateOut(doc, () => widget.store.delete(doc));
      _load();
    }
  }

  Future<void> _toggleFavourite(FolioDoc doc) async {
    // In place, so the star can pop and the list does not replay
    // its entrance; only leaving the favourites filter reloads.
    setState(() => doc.favourite = !doc.favourite);
    HapticFeedback.selectionClick();
    await widget.store.save(doc);
    if (_filter == 'favourites' && !doc.favourite) _load();
  }

  Future<void> _moveToFolder(FolioDoc doc) async {
    final controller = TextEditingController(text: doc.folder);
    final folder = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.folder),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: strings.folderHint),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: Text(strings.save)),
        ],
      ),
    );
    if (folder != null) {
      doc.folder = folder;
      await widget.store.save(doc);
      _load();
    }
  }

  void _settings() {
    Navigator.of(context).push(folioRoute(SettingsScreen(
      store: widget.store,
      mode: widget.mode,
      onAppearance: widget.onAppearance,
      lang: widget.lang,
      onLang: widget.onLang,
      docCount: _docs.where((d) => !d.trashed).length,
    )));
  }

  @override
  Widget build(BuildContext context) {
    final folders = <String>{
      for (final d in _docs)
        if (!d.trashed && d.folder.isNotEmpty) d.folder,
    }.toList()
      ..sort();
    final filtered = _docs.where((d) {
      final inFilter = switch (_filter) {
        'favourites' => d.favourite && !d.trashed,
        'trash' => d.trashed,
        _ when _filter.startsWith('folder:') =>
          !d.trashed && d.folder == _filter.substring(7),
        _ => !d.trashed,
      };
      final matches = d.title.toLowerCase().contains(_query.toLowerCase()) ||
          d.author.toLowerCase().contains(_query.toLowerCase());
      return inFilter && matches;
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          FolioLogo(size: 28),
          SizedBox(width: 10),
          Text('Folio', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: () async {
                    try {
                      await openPdfEditor(context, widget.store,
                          lang: widget.lang);
                    } catch (e) {
                      _snack(strings.couldNotOpenPdf(e));
                    }
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  tooltip: strings.openPdf)),
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _import,
                  icon: const Icon(Icons.file_upload_outlined),
                  tooltip: strings.import)),
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _settings,
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: strings.settings)),
        ],
      ),
      floatingActionButton: Pressable(
        scale: 0.94,
        child: FloatingActionButton.extended(
        onPressed: _newDoc,
        backgroundColor: folioOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(strings.newDoc),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: SearchBar(
                    hintText: strings.search,
                    leading: const Icon(Icons.search),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final chip in [
                        ('all', strings.all),
                        ('favourites', strings.favourites),
                        for (final f in folders) ('folder:$f', f),
                        ('trash', strings.trash),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Pressable(
                            scale: 0.94,
                            child: ChoiceChip(
                              label: Text(chip.$2),
                              selected: _filter == chip.$1,
                              onSelected: (_) {
                                HapticFeedback.selectionClick();
                                setState(() => _filter = chip.$1);
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_filter == 'trash' &&
                    _docs.any((d) => d.trashed))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _emptyTrash,
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: Text(strings.emptyTrashCount(
                            _docs.where((d) => d.trashed).length)),
                      ),
                    ),
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text(strings.emptyLibrary,
                              textAlign: TextAlign.center))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final doc = filtered[i];
                            final date = DateTime.fromMillisecondsSinceEpoch(
                                doc.updatedAt);
                            final leaving = _leaving.contains(doc.id);
                            return Entrance(
                              key: ValueKey('doc-${doc.id}'),
                              index: i,
                              child: AnimatedSlide(
                                offset: leaving
                                    ? const Offset(-0.08, 0)
                                    : Offset.zero,
                                duration:
                                    const Duration(milliseconds: 240),
                                curve: Curves.easeInCubic,
                                child: AnimatedOpacity(
                                  opacity: leaving ? 0 : 1,
                                  duration:
                                      const Duration(milliseconds: 240),
                                  child: Pressable(
                                    scale: 0.985,
                                    child: Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                leading: _DocThumbnail(doc: doc),
                                title: Text(
                                    doc.title.isEmpty ||
                                            doc.title == 'Untitled'
                                        ? strings.untitled
                                        : doc.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                    '${doc.author.isEmpty ? strings.noAuthor : doc.author} · ${date.day}/${date.month}/${date.year} · ${strings.wordsCount(wordCount(doc.body))}${doc.folder.isEmpty ? '' : ' · ${doc.folder}'}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AnimatedSwitcher(
                                      duration: const Duration(
                                          milliseconds: 260),
                                      transitionBuilder: (child, anim) =>
                                          ScaleTransition(
                                              scale: anim, child: child),
                                      child: doc.favourite
                                          ? const PopIn(
                                              key: ValueKey('star'),
                                              child: Icon(Icons.star,
                                                  color: folioOrange,
                                                  size: 18))
                                          : const SizedBox(
                                              key: ValueKey('nostar'),
                                              width: 0),
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (v) async {
                                        if (v == 'duplicate') {
                                          _duplicate(doc);
                                        }
                                        if (v == 'favourite') {
                                          _toggleFavourite(doc);
                                        }
                                        if (v == 'folder') {
                                          _moveToFolder(doc);
                                        }
                                        if (v == 'restore') {
                                          await _animateOut(doc,
                                              () async {
                                            doc.trashed = false;
                                            await widget.store
                                                .save(doc);
                                          });
                                          _load();
                                        }
                                        if (v == 'delete') _delete(doc);
                                      },
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                            value: 'favourite',
                                            child: Text(doc.favourite
                                                ? strings.removeFavourite
                                                : strings.favourite)),
                                        PopupMenuItem(
                                            value: 'folder',
                                            child: Text(strings.moveToFolder)),
                                        PopupMenuItem(
                                            value: 'duplicate',
                                            child: Text(strings.duplicate)),
                                        if (doc.trashed)
                                          PopupMenuItem(
                                              value: 'restore',
                                              child: Text(strings.restore)),
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: Text(doc.trashed
                                                ? strings.deleteForever
                                                : strings.moveToTrash)),
                                      ],
                                    ),
                                  ],
                                ),
                                onTap: () => _open(doc),
                              ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}



/// Library thumbnail: the document's actual first page (cover when
/// enabled, else page 1), painted scaled — no bitmap work. 'Aa'
/// only for a completely empty document.
class _DocThumbnail extends StatefulWidget {
  final FolioDoc doc;
  const _DocThumbnail({required this.doc});
  @override
  State<_DocThumbnail> createState() => _DocThumbnailState();
}

class _DocThumbnailState extends State<_DocThumbnail> {
  ui.Image? _photo;

  @override
  void initState() {
    super.initState();
    if (widget.doc.hasPhoto) {
      decodePhoto(widget.doc).then((image) {
        if (!mounted) {
          image?.dispose();
          return;
        }
        setState(() => _photo = image);
      });
    }
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.doc;
    final empty = doc.body.trim().isEmpty &&
        (doc.title.trim().isEmpty || doc.title.trim() == 'Untitled') &&
        doc.author.trim().isEmpty &&
        doc.sub.trim().isEmpty;
    return Container(
      width: 48,
      height: 60,
      decoration: BoxDecoration(
        color: docColor(doc.bg),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      clipBehavior: Clip.antiAlias,
      child: FadeIn(
          child: empty
          ? Center(
              child: Text('Aa',
                  style: TextStyle(
                      color: docColor(doc.ink),
                      fontFamily: doc.bodyFontFamily,
                      fontSize: 18)),
            )
          : IgnorePointer(
              child: LayoutBuilder(builder: (context, constraints) {
                final scaleX = constraints.maxWidth / doc.pageWidth;
                final scaleY = constraints.maxHeight / doc.pageHeight;
                final scale = scaleX < scaleY ? scaleX : scaleY;
                return Center(
                  child: CustomPaint(
                    size: Size(doc.pageWidth * scale, doc.pageHeight * scale),
                    painter: FolioPagePainter(
                      doc: doc,
                      page: 0,
                      totalPages:
                          paginateMeasured(doc).length + (doc.cover ? 1 : 0),
                      scale: scale,
                      photo: _photo,
                    ),
                  ),
                );
              }),
            )),
    );
  }
}

/// Settings has its own full page (user requirement, Phase 2).
class SettingsScreen extends StatefulWidget {
  final DocStore store;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onAppearance;
  final String lang;
  final ValueChanged<String> onLang;
  final int docCount;
  const SettingsScreen({
    super.key,
    required this.store,
    required this.mode,
    required this.onAppearance,
    required this.lang,
    required this.onLang,
    required this.docCount,
  });
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late ThemeMode _mode;
  late String _lang;
  List<Map<String, dynamic>> _fonts = [];
  List<Map<String, dynamic>> _templates = [];
  int _exportDpi = 200;

  FolioStrings get strings => FolioStrings(_lang);

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _lang = widget.lang;
    _load();
  }

  Future<void> _load() async {
    final fonts = await widget.store.customFonts();
    final templates = await widget.store.templates();
    final meta = await widget.store.readMeta();
    if (!mounted) return;
    setState(() {
      _fonts = fonts;
      _templates = templates;
      final dpi = (meta['exportDpi'] as num?)?.toInt() ?? 200;
      _exportDpi = [150, 200, 300, 400].contains(dpi) ? dpi : 200;
    });
  }

  Future<void> _setExportDpi(int dpi) async {
    setState(() => _exportDpi = dpi);
    final meta = await widget.store.readMeta();
    meta['exportDpi'] = dpi;
    await widget.store.writeMeta(meta);
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _addFont() async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null) return;
      final name = picked['name'] as String? ?? strings.font;
      if (!RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(name)) {
        _snack(strings.chooseFontFile);
        return;
      }
      await widget.store
          .addCustomFont(name, picked['bytes'] as Uint8List);
      await _load();
      showSuccessSnack(context, strings.fontAdded);
    } catch (e) {
      _snack(strings.fontImportFailed(e));
    }
  }

  /// Animated capsule selector: the selected pill slides under the
  /// labels (appearance / language), with press-scale + haptic.
  Widget _capsule<T>({
    required List<(T, String)> options,
    required T selected,
    required ValueChanged<T> onChanged,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final index = options.indexWhere((o) => o.$1 == selected);
    final alignX = options.length <= 1
        ? 0.0
        : -1 + 2 * (index < 0 ? 0 : index) / (options.length - 1);
    return Container(
      height: 48,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFECECF0),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(alignX, 0),
            duration: Duration(
                milliseconds: folioReducedMotion(context) ? 0 : 340),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / options.length,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFDEDDE3),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final option in options)
                Expanded(
                  child: Pressable(
                    scale: 0.95,
                    onTap: () {
                      if (option.$1 != selected) onChanged(option.$1);
                    },
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 240),
                        style: TextStyle(
                          fontFamilyFallback: const ['Mala'],
                          color: dark ? Colors.white : Colors.black,
                          fontWeight: option.$1 == selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        child: Text(option.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  int _sectionIndex = 0;

  Widget _section(String title, List<Widget> children) {
    return Entrance(
        index: _sectionIndex++,
        child: Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(title.toUpperCase(),
                style: const TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.2,
                    color: Color(0xFF636366),
                    fontWeight: FontWeight.w700)),
          ),
          Glass(
            radius: 26,
            child: Column(children: children),
          ),
        ],
      ),
        ));
  }

  Widget _developerLink({
    required IconData icon,
    required String title,
    required String url,
    required String label,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(label),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () async {
        final ok = await FolioFiles.openUrl(url);
        if (!ok && mounted) _snack(strings.linkOpenFailed);
      },
      onLongPress: () async {
        await Clipboard.setData(ClipboardData(text: url));
        if (mounted) _snack(strings.linkCopied);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _sectionIndex = 0;
    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(strings.settings,
              style: const TextStyle(
                  fontSize: 32, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          _section(strings.appearance, [
            Padding(
              padding: const EdgeInsets.all(16),
              child: _capsule<ThemeMode>(
                options: [
                  (ThemeMode.system, strings.system),
                  (ThemeMode.light, strings.light),
                  (ThemeMode.dark, strings.dark),
                ],
                selected: _mode,
                onChanged: (mode) {
                  setState(() => _mode = mode);
                  widget.onAppearance(mode);
                },
              ),
            ),
          ]),
          _section(strings.language, [
            Padding(
              padding: const EdgeInsets.all(16),
              child: _capsule<String>(
                options: const [('en', 'English'), ('ml', 'മലയാളം')],
                selected: _lang,
                onChanged: (lang) {
                  setState(() => _lang = lang);
                  widget.onLang(lang);
                },
              ),
            ),
          ]),
          _section(strings.exportQuality, [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final dpi in const [150, 200, 300, 400])
                    Pressable(
                      scale: 0.94,
                      child: ChoiceChip(
                        label:
                            Text('${strings.qualityName(dpi)} · $dpi DPI'),
                        selected: _exportDpi == dpi,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          _setExportDpi(dpi);
                        },
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Text(
                '${(595 * _exportDpi / 72).round()} × '
                '${(842 * _exportDpi / 72).round()} px · A4\n'
                '${strings.exportQualityHint}',
                style: const TextStyle(color: Color(0xFF636366)),
              ),
            ),
          ]),
          _section(strings.customFonts, [
            if (_fonts.isEmpty)
              ListTile(
                  title: Text(strings.noCustomFonts),
                  subtitle: Text(strings.importFontHint)),
            for (final font in _fonts)
              ListTile(
                title: Text(font['name'] as String? ?? strings.font,
                    style: TextStyle(
                        fontFamily: font['key'] as String?,
                        fontSize: 18)),
                subtitle: Text(strings.availableInDesign),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await widget.store
                        .removeCustomFont(font['key'] as String);
                    _load();
                  },
                ),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(strings.addCustomFontShort),
              onTap: _addFont,
            ),
          ]),
          _section(strings.templates, [
            if (_templates.isEmpty)
              ListTile(
                  title: Text(strings.noSavedTemplates),
                  subtitle: Text(strings.saveTemplateHint)),
            for (final template in _templates)
              ListTile(
                title: Text(template['name'] as String? ?? strings.template),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await widget.store
                        .deleteTemplate(template['name'] as String);
                    _load();
                  },
                ),
              ),
          ]),
          _section(strings.about, [
            ListTile(
              leading: const FolioLogo(size: 30),
              title: const Text('Folio — PDF Studio'),
              subtitle: Text(strings.aboutVersion(widget.docCount)),
            ),
            ListTile(
              title: Text(strings.viewOnboarding),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(folioRoute(
                  OnboardingScreen(
                      lang: _lang,
                      onDone: () => Navigator.of(context).pop()))),
            ),
            ListTile(
              title: Text(strings.openSourceLicenses),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Folio',
                  applicationVersion: '1.3.5'),
            ),
          ]),
          _section(strings.aboutDeveloper, [
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: folioOrange,
                foregroundColor: Colors.white,
                child: Text('AB',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              title: const Text('Aby Bijo'),
              subtitle: Text(strings.developerOfFolio),
            ),
            _developerLink(
              icon: Icons.language_outlined,
              title: strings.website,
              url: 'https://abybijo.web.app',
              label: 'abybijo.web.app',
            ),
            _developerLink(
              icon: Icons.code_outlined,
              title: 'GitHub',
              url: 'https://github.com/AbyBijo',
              label: 'github.com/AbyBijo',
            ),
            _developerLink(
              icon: Icons.coffee_outlined,
              title: strings.buyMeCoffee,
              url: 'https://www.buymeacoffee.com/AbyBijo',
              label: 'buymeacoffee.com/AbyBijo',
            ),
          ]),
        ],
      ),
    );
  }
}

class EditorScreen extends StatefulWidget {
  final DocStore store;
  final FolioDoc doc;
  final String lang;
  const EditorScreen(
      {super.key, required this.store, required this.doc, this.lang = 'en'});
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  Timer? _saveTimer;
  String _saveState = ''; // set localised in initState
  bool _preview = false;
  int _inspectorIndex = 0;
  int _page = 0;
  int _pageDirection = 1; // for page-turn slide
  double _zoom = 1;
  final List<String> _undo = [];
  final List<String> _redo = [];
  String _lastBody = '';
  ui.Image? _photoImage;
  List<Map<String, dynamic>> _customFonts = [];
  List<Map<String, dynamic>> _templates = [];
  FolioStrings get strings => FolioStrings(widget.lang);

  FolioDoc get doc => widget.doc;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: doc.title);
    _body = TextEditingController(text: doc.body);
    _lastBody = doc.body;
    _saveState = strings.saved;
    if (doc.title == 'Untitled' && strings.ml) {
      _title.text = strings.untitled;
    }
    _loadPhoto();
    _loadDesignAssets();
  }

  Future<void> _loadPhoto() async {
    final image = await decodePhoto(doc);
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() {
      _photoImage?.dispose();
      _photoImage = image;
    });
  }

  Future<void> _loadDesignAssets() async {
    final fonts = await widget.store.customFonts();
    final templates = await widget.store.templates();
    if (!mounted) return;
    setState(() {
      _customFonts = fonts;
      _templates = templates;
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _photoImage?.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _changed({bool bodyChanged = false}) {
    if (bodyChanged && _body.text != _lastBody) {
      _undo.add(_lastBody);
      if (_undo.length > 80) _undo.removeAt(0);
      _redo.clear();
      _lastBody = _body.text;
    }
    doc.title = _title.text;
    doc.body = _body.text;
    setState(() => _saveState = strings.saving);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 550), () async {
      try {
        await widget.store.save(doc);
        if (mounted) setState(() => _saveState = strings.saved);
      } catch (_) {
        if (mounted) setState(() => _saveState = strings.unsaved);
      }
    });
  }

  void _applyBody(String text) {
    _body.text = text;
    _body.selection =
        TextSelection.collapsed(offset: text.length);
    _changed(bodyChanged: true);
    setState(() {});
  }

  void _doUndo() {
    if (_undo.isEmpty) return;
    _redo.add(_body.text);
    final text = _undo.removeLast();
    _lastBody = text;
    _body.text = text;
    doc.body = text;
    _changed();
    setState(() {});
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    _undo.add(_body.text);
    final text = _redo.removeLast();
    _lastBody = text;
    _body.text = text;
    doc.body = text;
    _changed();
    setState(() {});
  }

  void _insert(String snippet) {
    final sel = _body.selection;
    final text = _body.text;
    final at = sel.isValid ? sel.start : text.length;
    final prefix = at > 0 && !text.substring(0, at).endsWith('\n') ? '\n' : '';
    _applyBody(text.replaceRange(at, sel.isValid ? sel.end : at,
        '$prefix$snippet'));
  }

  String get _fileBase => safeFileBase(doc.title);

  bool _exporting = false;

  /// Printable (exact-look) bytes with honest fallback: if page
  /// rendering fails, use the searchable exporter and say so.
  Future<(Uint8List, bool)> _pdfBytes(
      void Function(int done, int total) onProgress) async {
    try {
      final meta = await widget.store.readMeta();
      final dpi = (meta['exportDpi'] as num?)?.toInt() ?? 200;
      return (
        await buildExactPdf(doc, onProgress: onProgress, dpi: dpi),
        true
      );
    } catch (_) {
      return (await buildPdf(doc, onProgress: onProgress), false);
    }
  }

  Future<void> _export(String kind) async {
    if (_exporting) return;
    _exporting = true;
    final progress = ValueNotifier<(int, int)>((0, _totalPages));
    var progressOpen = false;
    void closeProgress() {
      if (progressOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      progressOpen = false;
    }

    try {
      final needsRender =
          kind == 'pdf' || kind == 'pdfSearchable' || kind == 'print';
      if (needsRender) {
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
                      color: folioOrange,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    const SizedBox(height: 12),
                    Text(strings.renderingPage(
                        done.clamp(0, total), total)),
                  ],
                );
              },
            ),
          ),
        );
        // Let the dialog paint before the heavy render starts.
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      void report(int done, int total) => progress.value = (done, total);
      if (kind == 'print') {
        final (bytes, exact) = await _pdfBytes(report);
        closeProgress();
        final ok = await FolioFiles.printPdf(_fileBase, bytes);
        if (!ok) {
          _snack(strings.printFailed);
        } else if (!exact) {
          _snack(strings.printSearchableNote);
        }
        return;
      }
      final Uint8List bytes;
      final String name;
      final String mime;
      var exact = true;
      if (kind == 'pdf') {
        (bytes, exact) = await _pdfBytes(report);
        name = '$_fileBase.pdf';
        mime = 'application/pdf';
      } else if (kind == 'pdfSearchable') {
        bytes = await buildPdf(doc, onProgress: report);
        name = '$_fileBase.pdf';
        mime = 'application/pdf';
      } else if (kind == 'template') {
        // Save the design as a reusable template in the app, and
        // export it as a .folio.json template file (design only).
        await widget.store.saveTemplate(
            doc.title.trim().isEmpty ? strings.template : doc.title, doc);
        await _loadDesignAssets();
        final templateDoc = FolioDoc.fromDocMap(doc.id, doc.toDocMap())
          ..body = ''
          ..trashed = false;
        bytes = Uint8List.fromList(utf8.encode(templateDoc.backupJson()));
        name = '$_fileBase-template.folio.json';
        mime = 'application/json';
      } else if (kind == 'txt') {
        bytes = Uint8List.fromList(utf8.encode(doc.body));
        name = '$_fileBase.txt';
        mime = 'text/plain';
      } else {
        bytes = Uint8List.fromList(utf8.encode(doc.backupJson()));
        name = '$_fileBase.folio.json';
        mime = 'application/json';
      }
      closeProgress();
      if (!mounted) return;
      if (!exact) _snack(strings.exactRenderFallback);
      if (kind == 'template') showSuccessSnack(context, strings.templateSaved);
      final action = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.50)
            : Colors.black.withValues(alpha: 0.16),
        sheetAnimationStyle: folioSheetAnimation,
        builder: (context) => GlassSheet(
          heading: name,
          scrollable: false,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.save_alt),
              title: Text(strings.saveFileNamed(name)),
              onTap: () => Navigator.pop(context, 'save'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.share_outlined),
              title: Text(strings.shareFileNamed(name)),
              onTap: () => Navigator.pop(context, 'share'),
            ),
          ],
        ),
      );
      if (action == 'save') {
        // Success only after native write + byte verification.
        final savedName = await FolioFiles.saveFile(name, mime, bytes);
        if (!mounted) return;
        if (savedName == null) {
          _snack(strings.saveCancelled);
        } else {
          showSuccessSnack(context, strings.savedFileNamed(savedName));
        }
      } else if (action == 'share') {
        final ok = await FolioFiles.shareFile(name, mime, bytes);
        if (!ok && mounted) _snack(strings.shareFailed);
      }
    } catch (e) {
      closeProgress();
      if (mounted) _snack(strings.exportFailed(e));
    } finally {
      _exporting = false;
      // Dispose after the dialog exit animation finishes.
      Future<void>.delayed(
          const Duration(milliseconds: 450), progress.dispose);
    }
  }

  /// Text inspector: upload a file and append/replace the body.
  Future<void> _uploadIntoText(
      void Function(void Function()) update) async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null || !mounted) return;
      final name = picked['name'] as String? ?? strings.imported;
      final bytes = picked['bytes'] as Uint8List;
      final extracted = extractImportedText(name, bytes);
      if (!mounted) return;
      if (extracted.kind == ImportKind.docUnsupported) {
        _snack(strings.docUnsupported);
        return;
      }
      if (extracted.kind == ImportKind.unsupported) {
        _snack(strings.fileTypeUnsupported);
        return;
      }
      if (extracted.text.isEmpty) {
        if (extracted.kind == ImportKind.pdf) {
          final open = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(strings.pdfNoTextTitle),
              content: Text(strings.pdfNoTextBody),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(strings.cancel)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(strings.openInEditPdf)),
              ],
            ),
          );
          if (open == true && mounted) {
            final file = File('${widget.store.dir.path}/imported.pdf');
            await file.writeAsBytes(bytes, flush: true);
            if (!mounted) return;
            await Navigator.of(context).push(folioRoute(PdfEditorScreen(
              store: widget.store,
              name: name,
              path: file.path,
              size: bytes.length,
              lang: widget.lang,
            )));
          }
        } else {
          _snack(strings.fileEmpty);
        }
        return;
      }
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.uploadFromFile),
          content:
              Text(strings.uploadChoiceBody(name, extracted.text.length)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.cancel)),
            TextButton(
                onPressed: () => Navigator.pop(context, 'replace'),
                child: Text(strings.replace)),
            FilledButton(
                onPressed: () => Navigator.pop(context, 'append'),
                child: Text(strings.append)),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'append') {
        final current = _body.text.trimRight();
        _applyBody(current.isEmpty
            ? extracted.text
            : '$current\n\n${extracted.text}');
        _snack(strings.textAdded);
      } else {
        _applyBody(extracted.text);
        _snack(strings.textReplaced);
      }
      update(() {});
      setState(() => _preview = false);
    } catch (e) {
      if (mounted) _snack(strings.importFailed(e));
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  int get _totalPages =>
      paginateMeasured(doc).length + (doc.cover ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    if (_page >= _totalPages) _page = _totalPages - 1;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _title,
          onChanged: (_) => _changed(),
          decoration: InputDecoration(
              border: InputBorder.none, hintText: strings.untitled),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: _saveState == strings.saved
                    ? const PopIn(
                        key: ValueKey('saved-check'),
                        child: Icon(Icons.check_circle,
                            size: 15, color: folioOrange))
                    : const SizedBox(key: ValueKey('no-check'), width: 15),
              ),
              const SizedBox(width: 4),
              Text(_saveState,
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF636366))),
            ]),
          ),
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _undo.isEmpty ? null : _doUndo,
                  icon: const Icon(Icons.undo),
                  tooltip: strings.undo)),
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _redo.isEmpty ? null : _doRedo,
                  icon: const Icon(Icons.redo),
                  tooltip: strings.redo)),
          PopupMenuButton<String>(
            tooltip: strings.export,
            onSelected: _export,
            itemBuilder: (_) => [
              _exportItem('pdf', Icons.picture_as_pdf_outlined,
                  strings.exportPrintablePdf),
              _exportItem('pdfSearchable', Icons.text_snippet_outlined,
                  strings.exportSearchablePdf),
              _exportItem('print', Icons.print_outlined, strings.print),
              const PopupMenuDivider(),
              _exportItem('template', Icons.dashboard_customize_outlined,
                  strings.exportTemplate),
              _exportItem('txt', Icons.description_outlined,
                  strings.exportTxt),
              _exportItem('backup', Icons.backup_outlined,
                  strings.backUpProject),
            ],
            child: Pressable(
              scale: 0.94,
              child: Container(
              height: 42,
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                  color: folioOrange,
                  borderRadius: BorderRadius.circular(10)),
              child: Center(
                  child: Text(strings.export,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700))),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
            child: _modeCapsule(context),
          ),
          Expanded(child: _preview ? _previewBody() : _writeBody()),
          if (_preview) _pageControls(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Glass(
            radius: 99,
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                for (final (i, item) in [
                  (Icons.text_fields, strings.text),
                  (Icons.palette_outlined, strings.design),
                  (Icons.description_outlined, strings.page),
                  (Icons.image_outlined, strings.cover),
                  (Icons.tune, strings.details),
                ].indexed)
                  Expanded(child: _navItem(context, i, item.$1, item.$2)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _exportItem(
      String value, IconData icon, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ]),
    );
  }

  Widget _modeCapsule(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget segment(bool value, IconData icon, String label) {
      final selected = _preview == value;
      return Expanded(
        child: Pressable(
          onTap: () => setState(() => _preview = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected
                  ? (dark
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFDEDDE3))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 7),
                Text(label,
                    style: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500)),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFECECF0),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(children: [
        segment(false, Icons.edit_outlined, strings.write),
        segment(true, Icons.visibility_outlined, strings.preview),
      ]),
    );
  }

  Widget _navItem(
      BuildContext context, int index, IconData icon, String label) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selected = _inspectorIndex == index;
    return Pressable(
      onTap: () {
        setState(() => _inspectorIndex = index);
        _openInspector(index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? (dark
                  ? Colors.white.withValues(alpha: 0.16)
                  : const Color(0xFFDEDDE3).withValues(alpha: 0.85))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _writeBody() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: TextField(
        controller: _body,
        onChanged: (_) => _changed(bodyChanged: true),
        expands: true,
        maxLines: null,
        textAlignVertical: TextAlignVertical.top,
        style: TextStyle(
          fontFamily: doc.bodyFontFamily,
          fontFamilyFallback: [doc.malayalamFamily],
          fontSize: 16,
          height: 1.65,
        ),
        decoration: InputDecoration(
          hintText:
              doc.syntax ? strings.writeHintSyntax : strings.writeHint,
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(26),
              borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.all(22),
        ),
      ),
    );
  }

  Widget _pageControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _page > 0
                      ? () => setState(() {
                            _pageDirection = -1;
                            _page--;
                          })
                      : null,
                  icon: const Icon(Icons.chevron_left))),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            transitionBuilder: (child, anim) =>
                FadeTransition(opacity: anim, child: child),
            child: Text('${_page + 1} / $_totalPages',
                key: ValueKey(_page)),
          ),
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _page < _totalPages - 1
                      ? () => setState(() {
                            _pageDirection = 1;
                            _page++;
                          })
                      : null,
                  icon: const Icon(Icons.chevron_right))),
          const SizedBox(width: 12),
          IconButton(
              onPressed: () =>
                  setState(() => _zoom = (_zoom - 0.25).clamp(0.5, 3)),
              icon: const Icon(Icons.remove)),
          TextButton(
            onPressed: () => setState(() => _zoom = 1),
            child: Text('${(_zoom * 100).round()}%'),
          ),
          IconButton(
              onPressed: () =>
                  setState(() => _zoom = (_zoom + 0.25).clamp(0.5, 3)),
              icon: const Icon(Icons.add)),
        ],
      ),
    );
  }

  Widget _previewBody() {
    return LayoutBuilder(builder: (context, constraints) {
      final scale = (constraints.maxWidth - 32) / doc.pageWidth * _zoom;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              width: doc.pageWidth * scale,
              height: doc.pageHeight * scale,
              decoration: BoxDecoration(
                color: docColor(doc.bg),
                borderRadius: BorderRadius.circular(4),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 18)
                ],
              ),
              child: GestureDetector(
                onPanUpdate: (doc.cover &&
                        _page == 0 &&
                        (doc.art == 'PhotoFull' ||
                            doc.art == 'PhotoLower'))
                    ? (details) {
                        setState(() {
                          doc.photoX = (doc.photoX +
                                  details.delta.dx / (120 * scale))
                              .clamp(-1, 1);
                          doc.photoY = (doc.photoY +
                                  details.delta.dy / (120 * scale))
                              .clamp(-1, 1);
                        });
                        _changed();
                      }
                    : null,
                child: AnimatedSwitcher(
                  duration: Duration(
                      milliseconds:
                          folioReducedMotion(context) ? 0 : 340),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) {
                    final slide = Tween<Offset>(
                      begin: Offset(0.045 * _pageDirection, 0),
                      end: Offset.zero,
                    ).animate(anim);
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(position: slide, child: child),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey('preview-page-$_page'),
                    child: CustomPaint(
                    key: ValueKey(
                        '${doc.updatedAt}-${doc.photoX}-${doc.photoY}'),
                    size: Size(
                        doc.pageWidth * scale, doc.pageHeight * scale),
                    painter: FolioPagePainter(
                      doc: doc,
                      page: _page,
                      totalPages: _totalPages,
                      scale: scale,
                      photo: _photoImage,
                    ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  void _openInspector(int index) {
    HapticFeedback.selectionClick();
    if (index == 3) {
      // Cover editing: keep the preview page in view above the sheet.
      setState(() {
        _preview = true;
        if (doc.cover) _page = 0;
      });
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.black.withValues(alpha: 0.50)
          : Colors.black.withValues(alpha: 0.16),
      sheetAnimationStyle: folioSheetAnimation,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          void update(void Function() fn) {
            fn();
            _changed();
            setSheet(() {});
            setState(() {});
          }

          return DraggableScrollableSheet(
            expand: false,
            // Cover opens at half height and stays there while
            // adjusting; only the user's drag expands it.
            initialChildSize: index == 3 ? 0.5 : 0.62,
            minChildSize: 0.35,
            maxChildSize: 0.92,
            snap: index == 3,
            snapSizes: index == 3 ? const [0.5, 0.92] : null,
            builder: (context, controller) => GlassSheet(
              heading: [
                strings.text,
                strings.design,
                strings.page,
                strings.cover,
                strings.details
              ][index],
              controller: controller,
              children: [
                for (final (i, field)
                    in _inspectorFields(index, update).indexed)
                  Entrance(index: i, child: field),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _inspectorFields(
      int index, void Function(void Function()) update) {
    switch (index) {
      case 0:
        return [
          FilledButton.icon(
            onPressed: () => _uploadIntoText(update),
            icon: const Icon(Icons.upload_file_outlined),
            label: Text(strings.uploadFromFile),
          ),
          const SizedBox(height: 8),
          Text(strings.uploadFromFileHint,
              style: const TextStyle(color: Color(0xFF636366))),
          const SizedBox(height: 16),
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: () => _insert('# ${strings.title}\n'),
                child: Text(strings.insertHeading)),
            OutlinedButton(
                onPressed: () => _insert('> ${strings.insertQuote.substring(2)}\n'),
                child: Text(strings.insertQuote)),
            OutlinedButton(
                onPressed: () => _insert('- ${strings.insertList.substring(2)}\n'),
                child: Text(strings.insertList)),
            OutlinedButton(
                onPressed: () => _insert('---\n'),
                child: Text(strings.insertBreak)),
            OutlinedButton(
                onPressed: () => _insert('**${strings.bold.toLowerCase()}**'),
                child: Text(strings.bold)),
            OutlinedButton(
                onPressed: () => _insert('*${strings.italic.toLowerCase()}*'),
                child: Text(strings.italic)),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.markdownShortcuts),
            value: doc.syntax,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              update(() => doc.syntax = v);
            },
          ),
          Text(strings.wordsChars(wordCount(doc.body), doc.body.length)),
          const SizedBox(height: 8),
          Text(strings.textHelp),
        ];
      case 1:
        final ratio = contrastRatio(doc.ink, doc.bg);
        return [
          Text(strings.themes,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.1,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (var i = 0; i < folioThemes.length; i++)
                Pressable(
                  scale: 0.97,
                  onTap: () => update(() => doc.applyTheme(i)),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: docColor(folioThemes[i].bg),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: doc.theme == i
                            ? folioOrange
                            : Colors.black12,
                        width: doc.theme == i ? 2.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Aa',
                            style: TextStyle(
                                fontSize: 26,
                                color: docColor(folioThemes[i].ink),
                                fontFamily: folioThemes[i].font)),
                        Text(strings.themeName(i),
                            style: TextStyle(
                                color: docColor(folioThemes[i].ink))),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          _dropdown(
              strings.bodyFont,
              doc.font,
              [
                'Lora',
                'DM',
                for (final f in _customFonts) 'custom:${f['key']}',
              ],
              (v) => update(() => doc.font = v),
              labels: {
                'Lora': 'Lora',
                'DM': 'DM Sans',
                for (final f in _customFonts)
                  'custom:${f['key']}': f['name'] as String? ?? strings.custom,
              }),
          _dropdown(
              strings.titleHeadings,
              doc.heading,
              [
                'Match body',
                'Lora',
                'DM',
                for (final f in _customFonts) 'custom:${f['key']}',
              ],
              (v) => update(() => doc.heading = v),
              labels: {
                'Match body': strings.matchBody,
                'Lora': 'Lora',
                'DM': 'DM Sans',
                for (final f in _customFonts)
                  'custom:${f['key']}': f['name'] as String? ?? strings.custom,
              }),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await FolioFiles.pickFile();
              if (picked == null) return;
              final name = picked['name'] as String? ?? strings.font;
              if (!RegExp(r'\.(ttf|otf)$', caseSensitive: false)
                  .hasMatch(name)) {
                _snack(strings.chooseFontFile);
                return;
              }
              try {
                final key = await widget.store.addCustomFont(
                    name, picked['bytes'] as Uint8List);
                await _loadDesignAssets();
                update(() => doc.font = 'custom:$key');
              } catch (e) {
                _snack(strings.fontImportFailed(e));
              }
            },
            icon: const Icon(Icons.font_download_outlined),
            label: Text(strings.addCustomFont),
          ),
          const SizedBox(height: 14),
          Text(strings.templates,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (presetIndex, preset) in const [
              (0, 13.0, 1.9),
              (3, 12.0, 1.6),
              (1, 12.5, 1.7),
              (2, 12.0, 1.65),
            ].indexed)
              Pressable(
                scale: 0.94,
                child: ActionChip(
                label: Text(strings.presetName(presetIndex)),
                onPressed: () => update(() {
                  doc.applyTheme(preset.$1);
                  doc.size = preset.$2;
                  doc.leading = preset.$3;
                }),
                ),
              ),
            for (final template in _templates)
              Pressable(
                scale: 0.94,
                child: ActionChip(
                label: Text(template['name'] as String? ?? strings.template),
                onPressed: () {
                  final map = template['doc'];
                  if (map is! Map) return;
                  final design = FolioDoc.fromDocMap(
                      doc.id, Map<String, dynamic>.from(map));
                  update(() {
                    doc.theme = design.theme;
                    doc.bg = design.bg;
                    doc.ink = design.ink;
                    doc.accent = design.accent;
                    doc.font = design.font;
                    doc.heading = design.heading;
                    doc.ml = design.ml;
                    doc.size = design.size;
                    doc.leading = design.leading;
                    doc.gap = design.gap;
                    doc.align = design.align;
                    doc.scale = design.scale;
                    doc.margin = design.margin;
                    doc.format = design.format;
                    doc.orientation = design.orientation;
                  });
                },
                ),
              ),
          ]),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final controller = TextEditingController();
              final name = await showDialog<String>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(strings.saveDesignTemplate),
                  content: TextField(
                      controller: controller,
                      autofocus: true,
                      decoration:
                          InputDecoration(hintText: strings.templateName)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(strings.cancel)),
                    FilledButton(
                        onPressed: () =>
                            Navigator.pop(context, controller.text.trim()),
                        child: Text(strings.save)),
                  ],
                ),
              );
              if (name != null && name.isNotEmpty) {
                await widget.store.saveTemplate(name, doc);
                await _loadDesignAssets();
                update(() {});
                showSuccessSnack(context, strings.templateSaved);
              }
            },
            icon: const Icon(Icons.bookmark_add_outlined),
            label: Text(strings.saveCurrentDesignTemplate),
          ),
          _dropdown(strings.malayalamFallback, doc.ml,
              const ['Serif', 'Sans'], (v) => update(() => doc.ml = v),
              labels: {'Serif': strings.serif, 'Sans': strings.sans}),
          _slider(strings.textSize, doc.size, 8, 32, 'pt',
              (v) => update(() => doc.size = v)),
          _slider(strings.lineSpacing, doc.leading, 1.2, 2.4, '',
              (v) => update(() => doc.leading = v)),
          _slider(strings.paragraphSpacing, doc.gap, 0, 28, 'pt',
              (v) => update(() => doc.gap = v)),
          _slider(strings.headingScale, doc.scale, 1.1, 3, '',
              (v) => update(() => doc.scale = v)),
          _dropdown(strings.alignment, doc.align,
              const ['Left', 'Center', 'Right'],
              (v) => update(() => doc.align = v),
              labels: {
                'Left': strings.left,
                'Center': strings.center,
                'Right': strings.right
              }),
          const SizedBox(height: 8),
          Text(strings.colors,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          _colorField(strings.paper, doc.bg, (v) => update(() => doc.bg = v)),
          _colorField(strings.ink, doc.ink, (v) => update(() => doc.ink = v)),
          _colorField(
              strings.accent, doc.accent, (v) => update(() => doc.accent = v)),
          Text(ratio >= 4.5
              ? strings.contrastGood(ratio.toStringAsFixed(1))
              : strings.contrastLow(ratio.toStringAsFixed(1))),
        ];
      case 2:
        final dims = pageSizes[doc.format]!;
        return [
          _dropdown(strings.paperSize, doc.format, pageSizes.keys.toList(),
              (v) => update(() => doc.format = v),
              labels: {
                for (final f in pageSizes.keys) f: strings.pageFormatName(f)
              }),
          Text('${dims[0].round()} × ${dims[1].round()} pt'),
          _dropdown(strings.orientation, doc.orientation,
              const ['Portrait', 'Landscape'],
              (v) => update(() => doc.orientation = v),
              labels: {
                'Portrait': strings.portrait,
                'Landscape': strings.landscape
              }),
          _slider(strings.pageMargins, doc.margin, 32, 90, 'pt',
              (v) => update(() => doc.margin = v)),
        ];
      case 3:
        // Cover editor lives inside this project's Cover section:
        // upload + placement/scale/X/Y/crop, live in Preview.
        final isPhoto = doc.art == 'PhotoFull' || doc.art == 'PhotoLower';
        return [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.includeCover),
            value: doc.cover,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              update(() => doc.cover = v);
            },
          ),
          if (!doc.cover)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(strings.enableCoverPhoto,
                  style: const TextStyle(color: Color(0xFF636366))),
            ),
          _dropdown(
              strings.artwork,
              doc.art,
              const ['Mountains', 'Plain', 'PhotoFull', 'PhotoLower'],
              (v) => update(() => doc.art = v),
              enabled: doc.cover,
              labels: {
                'Mountains': strings.mountains,
                'Plain': strings.plain,
                'PhotoFull': strings.photoFull,
                'PhotoLower': strings.photoLower,
              }),
          const SizedBox(height: 6),
          Text(strings.customCoverImage,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (doc.hasPhoto && _photoImage != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: RawImage(
                  image: _photoImage, height: 150, fit: BoxFit.cover),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: !doc.cover
                    ? null
                    : () async {
                  final picked = await FolioFiles.pickImage();
                  if (picked == null) return;
                  final name = picked['name'] as String? ?? 'cover.jpg';
                  final bytes = picked['bytes'] as Uint8List;
                  if (bytes.length > 12 * 1024 * 1024) {
                    _snack(strings.imageTooLarge);
                    return;
                  }
                  doc.photo = photoDataUrl(name, bytes);
                  if (!isPhoto) doc.art = 'PhotoFull';
                  await _loadPhoto();
                        update(() {});
                        setState(() => _preview = true);
                      },
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(doc.hasPhoto
                    ? strings.replaceCoverImage
                    : strings.uploadCoverImage),
              ),
            ),
            if (doc.hasPhoto) ...[
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: !doc.cover
                    ? null
                    : () {
                        update(() {
                          doc.photo = '';
                          if (isPhoto) doc.art = 'Mountains';
                        });
                        _loadPhoto();
                      },
                child: Text(strings.remove),
              ),
            ],
          ]),
          if (isPhoto && doc.hasPhoto) ...[
            const SizedBox(height: 6),
            Text(strings.dragCoverHint),
            _slider(strings.photoScale, doc.photoScale, 0.5, 3, '×',
                (v) => update(() => doc.photoScale = v), enabled: doc.cover),
            _slider(strings.photoX, doc.photoX, -1, 1, '',
                (v) => update(() => doc.photoX = v), enabled: doc.cover),
            _slider(strings.photoY, doc.photoY, -1, 1, '',
                (v) => update(() => doc.photoY = v), enabled: doc.cover),
            _slider(strings.cropLeft, doc.photoCropL, 0, 0.45, '',
                (v) => update(() => doc.photoCropL = v), enabled: doc.cover),
            _slider(strings.cropRight, doc.photoCropR, 0, 0.45, '',
                (v) => update(() => doc.photoCropR = v), enabled: doc.cover),
            _slider(strings.cropTop, doc.photoCropT, 0, 0.45, '',
                (v) => update(() => doc.photoCropT = v), enabled: doc.cover),
            _slider(strings.cropBottom, doc.photoCropB, 0, 0.45, '',
                (v) => update(() => doc.photoCropB = v), enabled: doc.cover),
            _slider(strings.darkOverlay, doc.photoOverlay, 0, 0.8, '',
                (v) => update(() => doc.photoOverlay = v), enabled: doc.cover),
            TextButton(
              onPressed: !doc.cover ? null : () => update(() {
                doc.photoScale = 1;
                doc.photoX = 0;
                doc.photoY = 0;
                doc.photoCropL = 0;
                doc.photoCropT = 0;
                doc.photoCropR = 0;
                doc.photoCropB = 0;
                doc.photoOverlay = 0.25;
              }),
              child: Text(strings.resetPhotoEditing),
            ),
          ],
          _textField(strings.title, doc.title, (v) {
            _title.text = v;
            update(() => doc.title = v);
          }),
          _textField(strings.subtitle, doc.sub, (v) => update(() => doc.sub = v)),
          _textField(
              strings.author, doc.author, (v) => update(() => doc.author = v)),
          _slider(strings.titleSize, doc.titleSize, 24, 110, 'pt',
              (v) => update(() => doc.titleSize = v)),
          _dropdown(strings.position, doc.position,
              const ['Left', 'Center', 'Right'],
              (v) => update(() => doc.position = v),
              labels: {
                'Left': strings.left,
                'Center': strings.center,
                'Right': strings.right
              }),
        ];
      default:
        return [
          Text(strings.headerFooter,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          _textField(strings.runningHeader, doc.header,
              (v) => update(() => doc.header = v)),
          _textField(
              strings.footer, doc.footer, (v) => update(() => doc.footer = v)),
          Text(strings.templateTokensHint),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.pageNumbers),
            value: doc.numbers,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              update(() => doc.numbers = v);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.dividerLines),
            value: doc.rule,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              update(() => doc.rule = v);
            },
          ),
          _slider(strings.firstPageNumber, doc.start.toDouble(), 1, 100, '',
              (v) => update(() => doc.start = v.round())),
          _slider(strings.headerFooterSize, doc.footSize, 7, 14, 'pt',
              (v) => update(() => doc.footSize = v)),
          const Divider(),
          Text(strings.wordsCharsPages(
              wordCount(doc.body), doc.body.length, _totalPages)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _export('backup'),
            icon: const Icon(Icons.backup_outlined),
            label: Text(strings.backUpCurrentProject),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await FolioFiles.pickFile();
              if (picked == null) return;
              try {
                final backupText =
                    decodeTextBytes(picked['bytes'] as Uint8List);
                final restored = FolioDoc.fromBackup(
                    backupText, widget.store.newId());
                for (final font in FolioDoc.backupFonts(backupText)) {
                  try {
                    await widget.store.addCustomFont(
                        font['name'] as String? ?? strings.importedFont,
                        base64Decode(font['data'] as String));
                  } catch (_) {}
                }
                await widget.store.save(restored);
                if (mounted) {
                  Navigator.of(context).pop();
                  _snack(strings.restoredToLibrary(restored.title));
                }
              } catch (e) {
                if (mounted) _snack(strings.restoreFailed(e));
              }
            },
            icon: const Icon(Icons.restore),
            label: Text(strings.restoreFolioProject),
          ),
        ];
    }
  }

  Widget _dropdown(String label, String value, List<String> options,
      ValueChanged<String> onChanged,
      {Map<String, String>? labels, bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DropdownButtonFormField<String>(
        initialValue: options.contains(value) ? value : options.first,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final o in options)
            DropdownMenuItem(value: o, child: Text(labels?[o] ?? o)),
        ],
        onChanged: enabled
            ? (v) {
                if (v != null) onChanged(v);
              }
            : null,
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max,
      String unit, ValueChanged<double> onChanged,
      {bool enabled = true}) {
    return _FolioSlider(
      label: label,
      value: value,
      min: min,
      max: max,
      unit: unit,
      onChanged: onChanged,
      enabled: enabled,
    );
  }

  Widget _textField(
      String label, String value, ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextFormField(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        onChanged: onChanged,
      ),
    );
  }

  Widget _colorField(
      String label, String value, ValueChanged<String> onChanged) {
    const swatches = [
      '#f9f4e9', '#ffffff', '#1c293a', '#e4eddf', '#f2effc',
      '#22231f', '#f6f2e6', '#203c34', '#28243a', '#df5024',
      '#ed5325', '#ebad64', '#548466', '#8052cf', '#000000',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: docColor(value),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Colors.black26),
              ),
            ),
            const SizedBox(width: 10),
            Text('$label  $value'),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hex in swatches)
                Pressable(
                  scale: 0.88,
                  onTap: () => onChanged(hex),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: docColor(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: value == hex
                              ? folioOrange
                              : Colors.black26,
                          width: value == hex ? 2.5 : 1),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextFormField(
                key: ValueKey('$label$value'),
                initialValue: value,
                decoration: InputDecoration(
                    labelText: strings.customHex, hintText: '#RRGGBB'),
                onFieldSubmitted: (v) {
                  if (parseHexColor(v) != null) {
                    onChanged(v.startsWith('#') ? v : '#$v');
                  } else {
                    _snack(strings.enterColour);
                  }
                },
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Slider with thumb feedback: value label pops and the thumb grows
/// while dragging; a soft haptic marks grab and release.
class _FolioSlider extends StatefulWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final ValueChanged<double> onChanged;
  final bool enabled;
  const _FolioSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
    this.enabled = true,
  });
  @override
  State<_FolioSlider> createState() => _FolioSliderState();
}

class _FolioSliderState extends State<_FolioSlider> {
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final display = value == value.roundToDouble()
        ? '${value.round()}${widget.unit}'
        : '${value.toStringAsFixed(2)}${widget.unit}';
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(child: Text(widget.label)),
        AnimatedScale(
          scale: _dragging ? 1.18 : 1,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Text(display,
              style: TextStyle(
                  fontWeight:
                      _dragging ? FontWeight.w800 : FontWeight.w500,
                  color: _dragging ? folioOrange : null)),
        ),
        SizedBox(
          width: 170,
          child: SliderTheme(
            data: theme.sliderTheme.copyWith(
              thumbShape: RoundSliderThumbShape(
                  enabledThumbRadius: _dragging ? 14 : 11),
              overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: 22),
            ),
            child: Slider(
              value: value.clamp(widget.min, widget.max),
              min: widget.min,
              max: widget.max,
              onChangeStart: widget.enabled
                  ? (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _dragging = true);
                    }
                  : null,
              onChangeEnd: widget.enabled
                  ? (_) => setState(() => _dragging = false)
                  : null,
              onChanged: widget.enabled ? widget.onChanged : null,
            ),
          ),
        ),
      ]),
    );
  }
}
