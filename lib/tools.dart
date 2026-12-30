import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'glass.dart';
import 'pdf_editor.dart';
import 'settings.dart';
import 'store.dart';
import 'text_utils.dart';
import 'ui_strings.dart';

/// Folio Tools (1.5.0, Phase 1).
///
/// Real, offline utilities built on the existing native PdfRenderer
/// channel plus the `pdf` package. Honest limit, stated in every
/// tool's info popup: PDF-to-PDF outputs are page images, so text in
/// the copy is not selectable. Originals are never modified; outputs
/// are new files with a suffix by default.

class ToolDef {
  final String id;
  final String category;
  final IconData icon;
  final String Function(FolioStrings) title;
  final String Function(FolioStrings) info;
  final String synonyms;
  const ToolDef(this.id, this.category, this.icon, this.title, this.info,
      this.synonyms);
}

final folioTools = <ToolDef>[
  ToolDef('merge', 'organise', Icons.merge_type_outlined,
      (s) => s.toolMerge, (s) => s.toolMergeInfo,
      'join combine unite ചേർക്കുക ഒന്നാക്കുക'),
  ToolDef('split', 'organise', Icons.call_split_outlined,
      (s) => s.toolSplit, (s) => s.toolSplitInfo,
      'divide separate വിഭജിക്കുക വേർതിരിക്കുക'),
  ToolDef('extract', 'organise', Icons.content_cut_outlined,
      (s) => s.toolExtract, (s) => s.toolExtractInfo,
      'pages pick take പേജുകൾ എടുക്കുക'),
  ToolDef('imagesPdf', 'convert', Icons.image_outlined,
      (s) => s.toolImagesPdf, (s) => s.toolImagesPdfInfo,
      'photo picture jpg png ചിത്രം ഫോട്ടോ'),
  ToolDef('pdfImages', 'convert', Icons.photo_library_outlined,
      (s) => s.toolPdfImages, (s) => s.toolPdfImagesInfo,
      'photo picture jpg png ചിത്രം ഫോട്ടോ'),
  ToolDef('editPdf', 'edit', Icons.picture_as_pdf_outlined,
      (s) => s.toolEditPdf, (s) => s.toolEditPdfInfo,
      'annotate draw highlight rotate reorder തിരുത്തുക കുറിപ്പ്'),
  ToolDef('pageNumbers', 'edit', Icons.format_list_numbered_outlined,
      (s) => s.toolPageNumbers, (s) => s.toolPageNumbersInfo,
      'numbering folio നമ്പർ'),
  ToolDef('watermark', 'edit', Icons.water_drop_outlined,
      (s) => s.toolWatermark, (s) => s.toolWatermarkInfo,
      'stamp draft diagonal മുദ്ര'),
  ToolDef('compress', 'optimise', Icons.compress_outlined,
      (s) => s.toolCompress, (s) => s.toolCompressInfo,
      'smaller shrink size reduce ചുരുക്കുക ചെറുതാക്കുക'),
];

const folioToolCategories = ['organise', 'convert', 'edit', 'optimise'];

String toolCategoryTitle(FolioStrings s, String category) =>
    switch (category) {
      'organise' => s.catOrganise,
      'convert' => s.catConvert,
      'edit' => s.catEditMark,
      _ => s.catOptimise,
    };

ToolDef? toolById(String id) {
  for (final t in folioTools) {
    if (t.id == id) return t;
  }
  return null;
}

/// Parse "1, 3, 5-7" into 0-based page indexes, or null when any
/// part is invalid or outside 1..total.
List<int>? parsePageSpec(String spec, int total) {
  final out = <int>[];
  for (final raw in spec.split(',')) {
    final part = raw.trim();
    if (part.isEmpty) continue;
    final range = part.split('-');
    if (range.length == 1) {
      final n = int.tryParse(part);
      if (n == null || n < 1 || n > total) return null;
      out.add(n - 1);
    } else if (range.length == 2) {
      final a = int.tryParse(range[0].trim());
      final b = int.tryParse(range[1].trim());
      if (a == null || b == null || a < 1 || b > total || a > b) {
        return null;
      }
      for (var i = a; i <= b; i++) {
        out.add(i - 1);
      }
    } else {
      return null;
    }
  }
  return out.isEmpty ? null : out;
}

/// Parse "1-3, 4-6" into groups of 0-based page indexes.
List<List<int>>? parsePageRanges(String spec, int total) {
  final groups = <List<int>>[];
  for (final raw in spec.split(',')) {
    final part = raw.trim();
    if (part.isEmpty) continue;
    final pages = parsePageSpec(part, total);
    if (pages == null) return null;
    groups.add(pages);
  }
  return groups.isEmpty ? null : groups;
}

/// Persisted Tools state: usage, Quick, favourites, pinned
/// categories and per-tool recent files, in the store meta file.
class ToolsState {
  Map<String, int> usage;
  Map<String, int> lastUsed;
  List<String> quick;
  List<String> favourites;
  List<String> pinnedCats;
  Map<String, List<Map<String, dynamic>>> recents;

  ToolsState({
    Map<String, int>? usage,
    Map<String, int>? lastUsed,
    List<String>? quick,
    List<String>? favourites,
    List<String>? pinnedCats,
    Map<String, List<Map<String, dynamic>>>? recents,
  })  : usage = usage ?? {},
        lastUsed = lastUsed ?? {},
        quick = quick ?? [],
        favourites = favourites ?? [],
        pinnedCats = pinnedCats ?? [],
        recents = recents ?? {};

  static Future<ToolsState> load(DocStore store) async {
    final meta = await store.readMeta();
    final raw = meta['tools'];
    if (raw is! Map) return ToolsState();
    final m = Map<String, dynamic>.from(raw);
    Map<String, int> intMap(dynamic v) => {
          if (v is Map)
            for (final e in v.entries)
              '${e.key}': (e.value as num?)?.toInt() ?? 0,
        };
    List<String> strList(dynamic v) => [
          if (v is List)
            for (final e in v)
              if (toolById('$e') != null ||
                  folioToolCategories.contains('$e'))
                '$e',
        ];
    return ToolsState(
      usage: intMap(m['usage']),
      lastUsed: intMap(m['lastUsed']),
      quick: strList(m['quick']),
      favourites: strList(m['favourites']),
      pinnedCats: strList(m['pinnedCats']),
      recents: {
        if (m['recents'] is Map)
          for (final e in (m['recents'] as Map).entries)
            '${e.key}': [
              if (e.value is List)
                for (final r in e.value as List)
                  if (r is Map) Map<String, dynamic>.from(r),
            ],
      },
    );
  }

  Future<void> save(DocStore store) async {
    final meta = await store.readMeta();
    meta['tools'] = {
      'usage': usage,
      'lastUsed': lastUsed,
      'quick': quick,
      'favourites': favourites,
      'pinnedCats': pinnedCats,
      'recents': recents,
    };
    await store.writeMeta(meta);
  }

  void recordUse(String toolId) {
    usage[toolId] = (usage[toolId] ?? 0) + 1;
    lastUsed[toolId] = DateTime.now().millisecondsSinceEpoch;
  }

  void addRecent(String toolId, Map<String, dynamic> file) {
    final list = recents.putIfAbsent(toolId, () => []);
    list.removeWhere((r) => r['path'] == file['path']);
    list.insert(0, {
      'name': file['name'],
      'path': file['path'],
      'size': file['size'],
      'when': DateTime.now().millisecondsSinceEpoch,
    });
    if (list.length > 5) list.removeRange(5, list.length);
  }
}

void _toolHaptic() {
  if (FolioPrefs.current.toolHaptics) folioHaptic();
}

// ---------------------------------------------------------------------
// Tools page
// ---------------------------------------------------------------------

class ToolsScreen extends StatefulWidget {
  final DocStore store;
  final String lang;
  const ToolsScreen({super.key, required this.store, required this.lang});
  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  ToolsState _state = ToolsState();
  String _query = '';
  bool _loaded = false;

  FolioStrings get strings => FolioStrings(widget.lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = await ToolsState.load(widget.store);
    if (!mounted) return;
    setState(() {
      _state = state;
      _loaded = true;
    });
  }

  Future<void> _persist() => _state.save(widget.store);

  bool _matches(ToolDef tool) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final mode = FolioPrefs.current.toolSearchLang;
    final haystacks = <String>[
      if (mode != 'ml') tool.title(const FolioStrings('en')).toLowerCase(),
      if (mode != 'en') tool.title(const FolioStrings('ml')).toLowerCase(),
      tool.synonyms.toLowerCase(),
      toolCategoryTitle(strings, tool.category).toLowerCase(),
    ];
    return haystacks.any((h) => h.contains(q));
  }

  Future<void> _open(ToolDef tool) async {
    _state.recordUse(tool.id);
    await _persist();
    if (!mounted) return;
    await Navigator.of(context).push(folioRoute(ToolPage(
      store: widget.store,
      lang: widget.lang,
      tool: tool,
    )));
    _load();
  }

  void _tileMenu(ToolDef tool) {
    _toolHaptic();
    final inQuick = _state.quick.contains(tool.id);
    final isFav = _state.favourites.contains(tool.id);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: folioSheetAnimation,
      builder: (context) => GlassSheet(
        heading: tool.title(strings),
        scrollable: false,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(inQuick
                ? Icons.bolt
                : Icons.bolt_outlined),
            title: Text(inQuick ? strings.removeFromQuick : strings.addToQuick),
            onTap: () {
              Navigator.pop(context);
              setState(() {
                if (inQuick) {
                  _state.quick.remove(tool.id);
                } else {
                  _state.quick.add(tool.id);
                }
              });
              _persist();
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(isFav ? Icons.star : Icons.star_outline),
            title: Text(isFav ? strings.removeFavourite : strings.favourite),
            onTap: () {
              Navigator.pop(context);
              setState(() {
                if (isFav) {
                  _state.favourites.remove(tool.id);
                } else {
                  _state.favourites.add(tool.id);
                }
              });
              _persist();
            },
          ),
        ],
      ),
    );
  }

  Widget _tile(ToolDef tool) {
    final compact = FolioPrefs.current.compactTiles;
    final accent = FolioPrefs.current.accentColor;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final used = _state.usage[tool.id] ?? 0;
    return Semantics(
      button: true,
      label: tool.title(strings),
      child: Pressable(
        scale: 0.95,
        onTap: () => _open(tool),
        child: GestureDetector(
          onLongPress: () => _tileMenu(tool),
          child: Container(
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF1C1C1E) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.04),
              ),
            ),
            padding: EdgeInsets.all(compact ? 10 : 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: compact ? 38 : 46,
                  height: compact ? 38 : 46,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(tool.icon,
                      color: accent, size: compact ? 20 : 24),
                ),
                SizedBox(height: compact ? 7 : 10),
                Text(
                  tool.title(strings),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 12 : 13,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    fontFamilyFallback: const ['Mala'],
                  ),
                ),
                if (used > 0 && !compact)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      strings.usedTimes(used),
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF8E8E93)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _grid(List<ToolDef> tools) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tools.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1, // square tiles, 3 across
      ),
      itemBuilder: (context, i) => _tile(tools[i]),
    );
  }

  Widget _sectionHeader(String title, {String? category}) {
    final pinned =
        category != null && _state.pinnedCats.contains(category);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  fontFamilyFallback: ['Mala']),
            ),
          ),
          if (category != null)
            Semantics(
              button: true,
              label: pinned ? strings.unpinCategory : strings.pinCategory,
              child: IconButton(
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  pinned ? Icons.push_pin : Icons.push_pin_outlined,
                  size: 19,
                  color: pinned
                      ? FolioPrefs.current.accentColor
                      : const Color(0xFF8E8E93),
                ),
                tooltip:
                    pinned ? strings.unpinCategory : strings.pinCategory,
                onPressed: () {
                  _toolHaptic();
                  setState(() {
                    if (pinned) {
                      _state.pinnedCats.remove(category);
                    } else {
                      _state.pinnedCats.add(category);
                    }
                  });
                  _persist();
                },
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = FolioPrefs.current;
    final searching = _query.trim().isNotEmpty;
    final frequent = folioTools.where((t) {
      if (!prefs.showFrequent || prefs.frequentThreshold == 0) return false;
      return (_state.usage[t.id] ?? 0) > prefs.frequentThreshold;
    }).toList()
      ..sort((a, b) => (_state.usage[b.id] ?? 0)
          .compareTo(_state.usage[a.id] ?? 0));
    final quick = [
      for (final id in _state.quick)
        if (toolById(id) != null) toolById(id)!,
    ];
    final favourites = [
      for (final id in _state.favourites)
        if (toolById(id) != null) toolById(id)!,
    ];
    final categories = [...folioToolCategories]..sort((a, b) {
        final pa = _state.pinnedCats.contains(a) ? 0 : 1;
        final pb = _state.pinnedCats.contains(b) ? 0 : 1;
        if (pa != pb) return pa - pb;
        return folioToolCategories.indexOf(a) -
            folioToolCategories.indexOf(b);
      });

    return Scaffold(
      appBar: AppBar(title: Text(strings.tools)),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
              physics: const BouncingScrollPhysics(),
              children: [
                Text(strings.tools,
                    style: const TextStyle(
                        fontSize: 32, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                SearchBar(
                  hintText: strings.searchTools,
                  leading: const Icon(Icons.search),
                  onChanged: (v) => setState(() => _query = v),
                ),
                if (searching) ...[
                  _sectionHeader(strings.tools),
                  if (folioTools.where(_matches).isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(strings.noToolsFound,
                          textAlign: TextAlign.center),
                    )
                  else
                    _grid(folioTools.where(_matches).toList()),
                ] else ...[
                  // Quick stash: only after something is added.
                  if (prefs.showQuick && quick.isNotEmpty) ...[
                    _sectionHeader(strings.quickTools),
                    _grid(quick),
                  ],
                  // Frequent stash: only after a tool passes the
                  // threshold (default: used more than 3 times).
                  if (frequent.isNotEmpty) ...[
                    _sectionHeader(strings.frequentTools),
                    _grid(frequent),
                  ],
                  if (prefs.showFavouritesSection &&
                      favourites.isNotEmpty) ...[
                    _sectionHeader(strings.favourites),
                    _grid(favourites),
                  ],
                  for (final category in categories) ...[
                    _sectionHeader(
                        toolCategoryTitle(strings, category),
                        category: category),
                    _grid(folioTools
                        .where((t) => t.category == category)
                        .toList()),
                  ],
                ],
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------
// Tool page
// ---------------------------------------------------------------------

class _Output {
  final String name;
  final String mime;
  final Uint8List bytes;
  const _Output(this.name, this.mime, this.bytes);
}

class ToolPage extends StatefulWidget {
  final DocStore store;
  final String lang;
  final ToolDef tool;
  const ToolPage(
      {super.key, required this.store, required this.lang, required this.tool});
  @override
  State<ToolPage> createState() => _ToolPageState();
}

class _ToolPageState extends State<ToolPage> {
  ToolsState _state = ToolsState();
  final List<Map<String, dynamic>> _files = [];
  final List<_Output> _outputs = [];
  bool _busy = false;
  double? _progress;
  String _quality = FolioPrefs.current.toolQuality;
  final _specController = TextEditingController();
  final _watermarkController = TextEditingController(text: 'DRAFT');
  int _startNumber = 1;
  String _numberPosition = 'bottom';

  FolioStrings get strings => FolioStrings(widget.lang);
  String get _id => widget.tool.id;
  bool get _isFav => _state.favourites.contains(_id);

  @override
  void initState() {
    super.initState();
    ToolsState.load(widget.store).then((s) {
      if (mounted) setState(() => _state = s);
    });
  }

  @override
  void dispose() {
    _specController.dispose();
    _watermarkController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  int get _renderWidth => switch (_quality) {
        'fast' => 900,
        'best' => 1800,
        _ => 1300,
      };

  int get _jpegQuality => switch (_quality) {
        'fast' => 55,
        'best' => 85,
        _ => 72,
      };

  Future<void> _pick() async {
    try {
      final List<Map<String, dynamic>> picked;
      if (_id == 'merge') {
        picked = await FolioFiles.pickPdfs();
      } else if (_id == 'imagesPdf') {
        picked = await FolioFiles.pickImages();
      } else {
        final one = await FolioFiles.pickPdf();
        picked = one == null ? [] : [one];
      }
      if (picked.isEmpty || !mounted) return;
      setState(() {
        if (_id == 'merge' || _id == 'imagesPdf') {
          _files.addAll(picked);
        } else {
          _files
            ..clear()
            ..addAll(picked);
        }
      });
      for (final f in picked) {
        _state.addRecent(_id, f);
      }
      await _state.save(widget.store);
    } catch (e) {
      _snack(strings.toolFailed(e));
    }
  }

  String _outputName(String base, String suffix, String ext) {
    final prefs = FolioPrefs.current;
    final clean = safeFileBase(
        base.replaceAll(RegExp(r'\.[^.]+$'), ''));
    final stem = clean.isEmpty ? 'Folio' : clean;
    return switch (prefs.outputNaming) {
      'date' =>
        '$stem-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}.$ext',
      _ => prefs.keepOriginalSuffix ? '$stem-$suffix.$ext' : '$stem.$ext',
    };
  }

  /// Render selected pages of one PDF. Returns (pageSizePt, png).
  Future<List<(List<double>, Uint8List)>> _renderPages(
    String path, {
    List<int>? pages,
    required void Function(int done, int total) onProgress,
  }) async {
    final info = await FolioFiles.pdfOpen(path);
    try {
      final count = (info['pageCount'] as num?)?.toInt() ?? 0;
      if (count <= 0) throw StateError(strings.pdfNoPages);
      final rawSizes = info['sizes'];
      final sizes = <List<double>>[
        if (rawSizes is List)
          for (final s in rawSizes)
            if (s is List && s.length >= 2)
              [(s[0] as num).toDouble(), (s[1] as num).toDouble()],
      ];
      while (sizes.length < count) {
        sizes.add([595, 842]);
      }
      final wanted = pages ?? [for (var i = 0; i < count; i++) i];
      final out = <(List<double>, Uint8List)>[];
      var done = 0;
      for (final page in wanted) {
        if (page < 0 || page >= count) {
          throw StateError(strings.invalidPages);
        }
        final png = await FolioFiles.pdfRender(page, _renderWidth);
        out.add((sizes[page], png));
        onProgress(++done, wanted.length);
        await Future<void>.delayed(Duration.zero);
      }
      return out;
    } finally {
      await FolioFiles.pdfClose();
    }
  }

  Future<int> _pageCount(String path) async {
    final info = await FolioFiles.pdfOpen(path);
    try {
      return (info['pageCount'] as num?)?.toInt() ?? 0;
    } finally {
      await FolioFiles.pdfClose();
    }
  }

  pw.Widget _pageWidget(
    List<double> size,
    Uint8List image, {
    String? numberText,
    String? watermark,
  }) {
    final w = size[0];
    final h = size[1];
    return pw.Stack(
      children: [
        pw.Image(pw.MemoryImage(image),
            width: w, height: h, fit: pw.BoxFit.fill),
        if (watermark != null && watermark.trim().isNotEmpty)
          pw.Positioned(
            left: 0,
            top: 0,
            right: 0,
            bottom: 0,
            child: pw.Center(
              child: pw.Transform.rotate(
                angle: -math.pi / 5,
                child: pw.Opacity(
                  opacity: 0.18,
                  child: pw.Text(
                    watermark.trim(),
                    style: pw.TextStyle(
                      fontSize: w / 7,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (numberText != null)
          pw.Positioned(
            left: 0,
            right: 0,
            top: _numberPosition == 'top' ? 18 : null,
            bottom: _numberPosition == 'bottom' ? 18 : null,
            child: pw.Center(
              child: pw.Text(
                numberText,
                style: pw.TextStyle(
                    fontSize: 11, color: PdfColors.grey800),
              ),
            ),
          ),
      ],
    );
  }

  Future<Uint8List> _buildPdf(
    List<(List<double>, Uint8List)> pages, {
    bool jpeg = false,
    bool numbers = false,
    String? watermark,
    required void Function(int done, int total) onProgress,
  }) async {
    final pdf = pw.Document(creator: 'Folio PDF Studio');
    var done = 0;
    for (var i = 0; i < pages.length; i++) {
      final (size, png) = pages[i];
      final image =
          jpeg ? await FolioFiles.jpegEncode(png, _jpegQuality) : png;
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat(size[0], size[1]),
        margin: pw.EdgeInsets.zero,
        build: (context) => _pageWidget(
          size,
          image,
          numberText: numbers ? '${_startNumber + i}' : null,
          watermark: watermark,
        ),
      ));
      onProgress(++done, pages.length);
      await Future<void>.delayed(Duration.zero);
    }
    return pdf.save();
  }

  Future<void> _process() async {
    if (_busy) return;
    // Validation with plain messages, before any work.
    if (_id == 'merge' && _files.length < 2) {
      _snack(strings.needTwoPdfs);
      return;
    }
    if (_id == 'imagesPdf' && _files.isEmpty) {
      _snack(strings.needImages);
      return;
    }
    if (_id != 'merge' && _id != 'imagesPdf' && _files.isEmpty) {
      _snack(strings.needOnePdf);
      return;
    }
    setState(() {
      _busy = true;
      _progress = null;
      _outputs.clear();
    });
    void progress(int done, int total) {
      if (mounted) {
        setState(() => _progress = total <= 0 ? null : done / total);
      }
    }

    try {
      final outputs = <_Output>[];
      switch (_id) {
        case 'merge':
          final all = <(List<double>, Uint8List)>[];
          for (final f in _files) {
            all.addAll(await _renderPages(f['path'] as String,
                onProgress: progress));
          }
          final bytes = await _buildPdf(all, onProgress: progress);
          outputs.add(_Output(
              _outputName('Merged', 'merged', 'pdf'),
              'application/pdf',
              bytes));
        case 'split':
          final file = _files.first;
          final total = await _pageCount(file['path'] as String);
          final ranges = parsePageRanges(_specController.text, total);
          if (ranges == null) throw StateError(strings.invalidPages);
          for (var i = 0; i < ranges.length; i++) {
            final pages = await _renderPages(file['path'] as String,
                pages: ranges[i], onProgress: progress);
            final bytes = await _buildPdf(pages, onProgress: progress);
            outputs.add(_Output(
                _outputName(file['name'] as String? ?? 'Document',
                    'part-${i + 1}', 'pdf'),
                'application/pdf',
                bytes));
          }
        case 'extract':
          final file = _files.first;
          final total = await _pageCount(file['path'] as String);
          final wanted = parsePageSpec(_specController.text, total);
          if (wanted == null) throw StateError(strings.invalidPages);
          final pages = await _renderPages(file['path'] as String,
              pages: wanted, onProgress: progress);
          final bytes = await _buildPdf(pages, onProgress: progress);
          outputs.add(_Output(
              _outputName(
                  file['name'] as String? ?? 'Document', 'extract', 'pdf'),
              'application/pdf',
              bytes));
        case 'compress':
          final file = _files.first;
          final pages = await _renderPages(file['path'] as String,
              onProgress: progress);
          final bytes =
              await _buildPdf(pages, jpeg: true, onProgress: progress);
          outputs.add(_Output(
              _outputName(file['name'] as String? ?? 'Document',
                  'compressed', 'pdf'),
              'application/pdf',
              bytes));
        case 'pageNumbers':
          final file = _files.first;
          final pages = await _renderPages(file['path'] as String,
              onProgress: progress);
          final bytes =
              await _buildPdf(pages, numbers: true, onProgress: progress);
          outputs.add(_Output(
              _outputName(file['name'] as String? ?? 'Document',
                  'numbered', 'pdf'),
              'application/pdf',
              bytes));
        case 'watermark':
          final file = _files.first;
          final pages = await _renderPages(file['path'] as String,
              onProgress: progress);
          final bytes = await _buildPdf(pages,
              watermark: _watermarkController.text,
              onProgress: progress);
          outputs.add(_Output(
              _outputName(file['name'] as String? ?? 'Document',
                  'watermarked', 'pdf'),
              'application/pdf',
              bytes));
        case 'pdfImages':
          final file = _files.first;
          final pages = await _renderPages(file['path'] as String,
              onProgress: progress);
          for (var i = 0; i < pages.length; i++) {
            final jpeg =
                await FolioFiles.jpegEncode(pages[i].$2, _jpegQuality);
            outputs.add(_Output(
                _outputName(file['name'] as String? ?? 'Document',
                    'page-${i + 1}', 'jpg'),
                'image/jpeg',
                jpeg));
            progress(i + 1, pages.length);
          }
        case 'imagesPdf':
          final pdf = pw.Document(creator: 'Folio PDF Studio');
          var done = 0;
          for (final f in _files) {
            final bytes = await File(f['path'] as String).readAsBytes();
            final codec = await ui.instantiateImageCodec(bytes);
            final frame = await codec.getNextFrame();
            final iw = frame.image.width.toDouble();
            final ih = frame.image.height.toDouble();
            frame.image.dispose();
            final landscape = iw > ih;
            final format = landscape
                ? PdfPageFormat.a4.landscape
                : PdfPageFormat.a4;
            pdf.addPage(pw.Page(
              pageFormat: format,
              margin: const pw.EdgeInsets.all(24),
              build: (context) => pw.Center(
                child: pw.Image(pw.MemoryImage(bytes),
                    fit: pw.BoxFit.contain),
              ),
            ));
            progress(++done, _files.length);
            await Future<void>.delayed(Duration.zero);
          }
          outputs.add(_Output(_outputName('Images', 'folio', 'pdf'),
              'application/pdf', await pdf.save()));
        default:
          throw StateError(strings.toolFailed(_id));
      }
      if (!mounted) return;
      setState(() => _outputs.addAll(outputs));
      folioHaptic();
      // After-processing choice from Tools settings.
      final after = FolioPrefs.current.afterProcessing;
      if (after == 'save') {
        for (final o in outputs) {
          await _saveOutput(o);
        }
      } else if (after == 'share' && outputs.isNotEmpty) {
        await FolioFiles.shareFile(
            outputs.first.name, outputs.first.mime, outputs.first.bytes);
      }
    } catch (e) {
      _snack(strings.toolFailed(e));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _saveOutput(_Output output) async {
    var name = output.name;
    if (FolioPrefs.current.outputNaming == 'ask' && mounted) {
      final controller = TextEditingController(text: name);
      final chosen = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.saveOutput),
          content: TextField(controller: controller, autofocus: true),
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
      if (chosen == null || chosen.isEmpty) return;
      name = chosen;
    }
    try {
      String? saved;
      if (FolioPrefs.current.outputFolderName.isNotEmpty) {
        saved = await FolioFiles.saveToOutputFolder(
            name, output.mime, output.bytes);
      } else {
        saved =
            await FolioFiles.saveFile(name, output.mime, output.bytes);
      }
      if (!mounted) return;
      if (saved == null) {
        _snack(strings.saveCancelled);
      } else {
        showSuccessSnack(context, strings.savedFileNamed(saved));
      }
    } catch (e) {
      _snack(strings.toolFailed(e));
    }
  }

  void _infoPopup() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(widget.tool.title(strings)),
        content: Text(widget.tool.info(strings)),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.save)),
        ],
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Glass(
      radius: 26,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }

  Widget _qualityChips() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.quality,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final (value, label) in [
              ('fast', strings.qualityFast),
              ('balanced', strings.qualityBalanced),
              ('best', strings.qualityBest),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _quality == value,
                onSelected: (_) => setState(() => _quality = value),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = FolioPrefs.current.accentColor;
    final recents = _state.recents[_id] ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tool.title(strings)),
        actions: [
          // Favourite star, then information icon at the very top
          // right (user spec, clutterless tool page).
          Semantics(
            button: true,
            label: _isFav ? strings.removeFavourite : strings.favourite,
            child: IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(_isFav ? Icons.star : Icons.star_outline,
                  color: _isFav ? accent : null),
              tooltip:
                  _isFav ? strings.removeFavourite : strings.favourite,
              onPressed: () async {
                _toolHaptic();
                setState(() {
                  if (_isFav) {
                    _state.favourites.remove(_id);
                  } else {
                    _state.favourites.add(_id);
                  }
                });
                await _state.save(widget.store);
              },
            ),
          ),
          Semantics(
            button: true,
            label: strings.help,
            child: IconButton(
              constraints:
                  const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.info_outline),
              tooltip: strings.help,
              onPressed: _infoPopup,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        physics: const BouncingScrollPhysics(),
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(widget.tool.icon, color: accent, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(widget.tool.title(strings),
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // ---- Setup ----
          _card([
            if (_id == 'editPdf') ...[
              Text(strings.toolEditPdfInfo,
                  style: const TextStyle(height: 1.45)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: () async {
                    try {
                      await openPdfEditor(context, widget.store,
                          lang: widget.lang);
                    } catch (e) {
                      _snack(strings.couldNotOpenPdf(e));
                    }
                  },
                  style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99))),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(strings.openPdf),
                ),
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _pick,
                  style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99))),
                  icon: const Icon(Icons.folder_open_outlined),
                  label: Text(_id == 'merge'
                      ? strings.choosePdfs
                      : _id == 'imagesPdf'
                          ? strings.chooseImages
                          : strings.choosePdf),
                ),
              ),
              if (_files.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(strings.filesChosen(_files.length),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                for (final f in _files)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(_id == 'imagesPdf'
                        ? Icons.image_outlined
                        : Icons.picture_as_pdf_outlined),
                    title: Text('${f['name']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _busy
                          ? null
                          : () => setState(() => _files.remove(f)),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(_files.clear),
                    child: Text(strings.clearSelection),
                  ),
                ),
              ],
              if (_id == 'split' || _id == 'extract') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _specController,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: strings.pagesLabel,
                    hintText: _id == 'split'
                        ? strings.pageRangesHint
                        : strings.pagesHint,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ],
              if (_id == 'watermark') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _watermarkController,
                  decoration: InputDecoration(
                    labelText: strings.watermarkText,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ],
              if (_id == 'pageNumbers') ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text(strings.startNumber)),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => setState(() =>
                          _startNumber = math.max(0, _startNumber - 1)),
                    ),
                    Text('$_startNumber',
                        style:
                            const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () =>
                          setState(() => _startNumber++),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (value, label) in [
                      ('bottom', strings.posBottom),
                      ('top', strings.posTop),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _numberPosition == value,
                        onSelected: (_) =>
                            setState(() => _numberPosition = value),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              _qualityChips(),
              const SizedBox(height: 14),
              Text(strings.pageImageNote,
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF8E8E93))),
            ],
          ]),
          // ---- Recent files (existence-checked) ----
          if (recents.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(strings.recentFiles,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            _card([
              for (final r in recents)
                Builder(builder: (context) {
                  final path = '${r['path']}';
                  final exists = File(path).existsSync();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    enabled: exists,
                    leading: Icon(
                      Icons.history_outlined,
                      color: exists ? null : const Color(0xFF8E8E93),
                    ),
                    title: Text('${r['name']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color:
                                exists ? null : const Color(0xFF8E8E93))),
                    subtitle: exists
                        ? null
                        : Text(strings.removedFromDevice),
                    onTap: exists
                        ? () => setState(() {
                              if (_id == 'merge' || _id == 'imagesPdf') {
                                _files.add(r);
                              } else {
                                _files
                                  ..clear()
                                  ..add(r);
                              }
                            })
                        : null,
                  );
                }),
            ]),
          ],
          // ---- Processing / output ----
          if (_id != 'editPdf') ...[
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: _busy ? null : _process,
                style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99))),
                icon: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.play_arrow_outlined),
                label: Text(_busy ? strings.processing : strings.process),
              ),
            ),
            if (_busy) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _progress,
                color: accent,
                minHeight: 6,
                borderRadius: BorderRadius.circular(99),
              ),
            ],
            if (_outputs.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(strings.outputReady,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              _card([
                for (final o in _outputs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(o.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '${(o.bytes.length / 1024).toStringAsFixed(0)} KB'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.save_alt_outlined),
                          tooltip: strings.saveOutput,
                          onPressed: () => _saveOutput(o),
                        ),
                        IconButton(
                          icon: const Icon(Icons.share_outlined),
                          tooltip: strings.shareOutput,
                          onPressed: () =>
                              FolioFiles.shareFile(o.name, o.mime, o.bytes),
                        ),
                      ],
                    ),
                  ),
              ]),
            ],
          ],
        ],
      ),
    );
  }
}
