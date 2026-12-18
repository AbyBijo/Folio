import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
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
    });
  }

  Future<void> _setMode(ThemeMode mode) async {
    setState(() => _mode = mode);
    final store = _store;
    if (store != null) {
      final meta = await store.readMeta();
      meta['appearance'] = mode.name;
      await store.writeMeta(meta);
    }
  }

  Future<void> _setLang(String lang) async {
    setState(() => _lang = lang);
    final store = _store;
    if (store != null) {
      final meta = await store.readMeta();
      meta['language'] = lang;
      await store.writeMeta(meta);
    }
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
      home: !_splashDone
          ? SplashScreen(onDone: () => setState(() => _splashDone = true))
          : _store == null
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()))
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
      if (doc.title.isEmpty) doc.title = 'Shared text';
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
      final name = picked['name'] as String? ?? 'Imported';
      final bytes = picked['bytes'] as Uint8List;
      final text = decodeTextBytes(bytes);
      final FolioDoc doc;
      if (name.toLowerCase().endsWith('.json')) {
        doc = FolioDoc.fromBackup(text, widget.store.newId());
        for (final font in FolioDoc.backupFonts(text)) {
          try {
            await widget.store.addCustomFont(
                font['name'] as String? ?? 'Imported font',
                base64Decode(font['data'] as String));
          } catch (_) {}
        }
      } else {
        doc = FolioDoc.blank(widget.store.newId())
          ..title = name.replaceAll(RegExp(r'\.[^.]+$'), '')
          ..body = text
          ..syntax = name.toLowerCase().endsWith('.md');
        if (doc.title.isEmpty) doc.title = 'Imported';
      }
      await widget.store.save(doc);
      _open(doc);
    } catch (e) {
      _snack('Import failed: $e');
    }
  }

  Future<void> _duplicate(FolioDoc doc) async {
    await widget.store.save(doc.duplicate(widget.store.newId()));
    _load();
  }

  Future<void> _delete(FolioDoc doc) async {
    if (!doc.trashed) {
      doc.trashed = true;
      await widget.store.save(doc);
      _snack('Moved to Trash');
      _load();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete “${doc.title}” forever?'),
        content: const Text('This cannot be undone.'),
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
      await widget.store.delete(doc);
      _load();
    }
  }

  Future<void> _toggleFavourite(FolioDoc doc) async {
    doc.favourite = !doc.favourite;
    await widget.store.save(doc);
    _load();
  }

  Future<void> _moveToFolder(FolioDoc doc) async {
    final controller = TextEditingController(text: doc.folder);
    final folder = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
              hintText: 'Folder name (empty = no folder)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Save')),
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
          IconButton(
              onPressed: () async {
                try {
                  await openPdfEditor(context, widget.store);
                } catch (e) {
                  _snack('Could not open PDF: $e');
                }
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'Open PDF'),
          IconButton(
              onPressed: _import,
              icon: const Icon(Icons.file_upload_outlined),
              tooltip: strings.import),
          IconButton(
              onPressed: _settings,
              icon: const Icon(Icons.settings_outlined),
              tooltip: strings.settings),
        ],
      ),
      floatingActionButton: Pressable(
        onTap: _newDoc,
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
                          child: ChoiceChip(
                            label: Text(chip.$2),
                            selected: _filter == chip.$1,
                            onSelected: (_) =>
                                setState(() => _filter = chip.$1),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                              'No documents yet.\nTap New, Import, or Open PDF to begin.',
                              textAlign: TextAlign.center))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final doc = filtered[i];
                            final date = DateTime.fromMillisecondsSinceEpoch(
                                doc.updatedAt);
                            return Entrance(
                              index: i,
                              child: Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                leading: Container(
                                  width: 48,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: docColor(doc.bg),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: Colors.black12),
                                  ),
                                  child: Center(
                                    child: Text('Aa',
                                        style: TextStyle(
                                            color: docColor(doc.ink),
                                            fontFamily: doc.bodyFontFamily,
                                            fontSize: 18)),
                                  ),
                                ),
                                title: Text(
                                    doc.title.isEmpty
                                        ? 'Untitled'
                                        : doc.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                    '${doc.author.isEmpty ? 'No author' : doc.author} · ${date.day}/${date.month}/${date.year} · ${wordCount(doc.body)} words${doc.folder.isEmpty ? '' : ' · ${doc.folder}'}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (doc.favourite)
                                      const Icon(Icons.star,
                                          color: folioOrange, size: 18),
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
                                          doc.trashed = false;
                                          await widget.store.save(doc);
                                          _load();
                                        }
                                        if (v == 'delete') _delete(doc);
                                      },
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                            value: 'favourite',
                                            child: Text(doc.favourite
                                                ? 'Remove favourite'
                                                : 'Favourite')),
                                        PopupMenuItem(
                                            value: 'folder',
                                            child: const Text('Move to folder')),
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
                                                ? 'Delete forever'
                                                : 'Move to Trash')),
                                      ],
                                    ),
                                  ],
                                ),
                                onTap: () => _open(doc),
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
    if (!mounted) return;
    setState(() {
      _fonts = fonts;
      _templates = templates;
    });
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _addFont() async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null) return;
      final name = picked['name'] as String? ?? 'Font';
      if (!RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(name)) {
        _snack('Choose a TTF or OTF font file');
        return;
      }
      await widget.store
          .addCustomFont(name, picked['bytes'] as Uint8List);
      await _load();
      _snack('Font added — choose it in Design');
    } catch (e) {
      _snack('Font import failed: $e');
    }
  }

  Widget _section(String title, List<Widget> children) {
    return Padding(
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
    );
  }

  @override
  Widget build(BuildContext context) {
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
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                      value: ThemeMode.system, label: Text('System')),
                  ButtonSegment(
                      value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(
                      value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {_mode},
                onSelectionChanged: (s) {
                  setState(() => _mode = s.first);
                  widget.onAppearance(s.first);
                },
              ),
            ),
          ]),
          _section(strings.language, [
            Padding(
              padding: const EdgeInsets.all(16),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'en', label: Text('English')),
                  ButtonSegment(value: 'ml', label: Text('മലയാളം')),
                ],
                selected: {_lang},
                onSelectionChanged: (s) {
                  setState(() => _lang = s.first);
                  widget.onLang(s.first);
                },
              ),
            ),
          ]),
          _section('Custom fonts', [
            if (_fonts.isEmpty)
              const ListTile(
                  title: Text('No custom fonts yet'),
                  subtitle: Text('Import a TTF/OTF to use in Design')),
            for (final font in _fonts)
              ListTile(
                title: Text(font['name'] as String? ?? 'Font',
                    style: TextStyle(
                        fontFamily: font['key'] as String?,
                        fontSize: 18)),
                subtitle: const Text('Available in Design'),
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
              title: const Text('Add custom font'),
              onTap: _addFont,
            ),
          ]),
          _section('Templates', [
            if (_templates.isEmpty)
              const ListTile(
                  title: Text('No saved templates'),
                  subtitle:
                      Text('Save one from Design in any document')),
            for (final template in _templates)
              ListTile(
                title: Text(template['name'] as String? ?? 'Template'),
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
          _section('About', [
            ListTile(
              leading: const FolioLogo(size: 30),
              title: const Text('Folio — PDF Studio'),
              subtitle: Text(
                  'Version 1.1.0 · ${widget.docCount} documents · Offline\n'
                  'Fonts: Lora, DM Sans, Noto Malayalam (SIL OFL 1.1)'),
            ),
            ListTile(
              title: const Text('Open-source licenses'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Folio',
                  applicationVersion: '1.1.0'),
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
  String _saveState = 'Saved'; // localised on first change
  bool _preview = false;
  int _inspectorIndex = 0;
  int _page = 0;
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

  String get _fileBase {
    final base = doc.title.trim().isEmpty ? 'Untitled' : doc.title.trim();
    return base.replaceAll(RegExp(r'[^\w\- ]+'), '').trim();
  }

  bool _exporting = false;

  /// Exact-look bytes with honest fallback: if page rendering fails,
  /// use the searchable exporter and say so, never fail silently.
  Future<(Uint8List, bool)> _pdfBytes() async {
    try {
      return (await buildExactPdf(doc), true);
    } catch (_) {
      return (await buildPdf(doc), false);
    }
  }

  Future<void> _export(String kind) async {
    if (_exporting) return;
    _exporting = true;
    var progressOpen = false;
    void closeProgress() {
      if (progressOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      progressOpen = false;
    }

    try {
      if (kind == 'pdf' || kind == 'pdfSearchable' || kind == 'print') {
        progressOpen = true;
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => const AlertDialog(
            content: Row(children: [
              CircularProgressIndicator(),
              SizedBox(width: 18),
              Expanded(child: Text('Preparing PDF…')),
            ]),
          ),
        );
        // Let the dialog paint before the heavy render starts.
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      if (kind == 'print') {
        final (bytes, exact) = await _pdfBytes();
        closeProgress();
        final ok = await FolioFiles.printPdf(_fileBase, bytes);
        if (!ok) {
          _snack('Print could not start on this device');
        } else if (!exact) {
          _snack('Printed with searchable layout; Malayalam may not shape');
        }
        return;
      }
      final Uint8List bytes;
      final String name;
      final String mime;
      var exact = true;
      if (kind == 'pdf') {
        (bytes, exact) = await _pdfBytes();
        name = '$_fileBase.pdf';
        mime = 'application/pdf';
      } else if (kind == 'pdfSearchable') {
        bytes = await buildPdf(doc);
        name = '$_fileBase.pdf';
        mime = 'application/pdf';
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
      if (!exact) {
        _snack('Exact render failed; using searchable PDF instead');
      }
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
              title: Text('Save $name'),
              onTap: () => Navigator.pop(context, 'save'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.share_outlined),
              title: Text('Share $name'),
              onTap: () => Navigator.pop(context, 'share'),
            ),
          ],
        ),
      );
      if (action == 'save') {
        final ok = await FolioFiles.saveFile(name, mime, bytes);
        if (ok && mounted) _snack('Saved $name');
      } else if (action == 'share') {
        final ok = await FolioFiles.shareFile(name, mime, bytes);
        if (!ok && mounted) _snack('Share could not start');
      }
    } catch (e) {
      closeProgress();
      if (mounted) _snack('Export failed: $e');
    } finally {
      _exporting = false;
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  int get _totalPages => paginate(doc).length + (doc.cover ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    if (_page >= _totalPages) _page = _totalPages - 1;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _title,
          onChanged: (_) => _changed(),
          decoration: const InputDecoration(
              border: InputBorder.none, hintText: 'Untitled'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          Center(
              child: Text(_saveState,
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF636366)))),
          IconButton(
              onPressed: _undo.isEmpty ? null : _doUndo,
              icon: const Icon(Icons.undo),
              tooltip: 'Undo'),
          IconButton(
              onPressed: _redo.isEmpty ? null : _doRedo,
              icon: const Icon(Icons.redo),
              tooltip: 'Redo'),
          PopupMenuButton<String>(
            tooltip: 'Export',
            onSelected: _export,
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'pdf',
                  child: Text('Export PDF (exact look, Malayalam-safe)')),
              PopupMenuItem(
                  value: 'pdfSearchable',
                  child: Text(
                      'Export PDF (searchable text; Malayalam may not shape)')),
              PopupMenuItem(value: 'print', child: Text('Print')),
              PopupMenuItem(value: 'txt', child: Text('Export TXT')),
              PopupMenuItem(
                  value: 'backup', child: Text('Export .folio.json backup')),
            ],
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
          hintText: doc.syntax
              ? 'Write here…  # Heading   > Quote   --- Page break'
              : 'Write here…',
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
          IconButton(
              onPressed:
                  _page > 0 ? () => setState(() => _page--) : null,
              icon: const Icon(Icons.chevron_left)),
          Text('${_page + 1} / $_totalPages'),
          IconButton(
              onPressed: _page < _totalPages - 1
                  ? () => setState(() => _page++)
                  : null,
              icon: const Icon(Icons.chevron_right)),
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
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeOutCubic,
                  child: CustomPaint(
                    key: ValueKey(
                        '$_page-${doc.updatedAt}-${doc.photoX}-${doc.photoY}'),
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
      );
    });
  }

  void _openInspector(int index) {
    HapticFeedback.selectionClick();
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
            initialChildSize: 0.62,
            minChildSize: 0.35,
            maxChildSize: 0.92,
            builder: (context, controller) => GlassSheet(
              heading: const [
                'Text',
                'Design',
                'Page',
                'Cover',
                'Details'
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
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: () => _insert('# Heading\n'),
                child: const Text('# Heading')),
            OutlinedButton(
                onPressed: () => _insert('> Quote\n'),
                child: const Text('> Quote')),
            OutlinedButton(
                onPressed: () => _insert('- Item\n'),
                child: const Text('- List')),
            OutlinedButton(
                onPressed: () => _insert('---\n'),
                child: const Text('--- Break')),
            OutlinedButton(
                onPressed: () => _insert('**bold**'),
                child: const Text('Bold')),
            OutlinedButton(
                onPressed: () => _insert('*italic*'),
                child: const Text('Italic')),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Format Markdown shortcuts'),
            value: doc.syntax,
            onChanged: (v) => update(() => doc.syntax = v),
          ),
          Text(
              '${wordCount(doc.body)} words · ${doc.body.length} characters'),
          const SizedBox(height: 8),
          const Text(
              'Edit the text in Write mode. # headings, > quotes, - lists, --- page breaks, **bold**, *italic* and [links](https://…) are recognised when Markdown shortcuts are on.'),
        ];
      case 1:
        final ratio = contrastRatio(doc.ink, doc.bg);
        return [
          const Text('Themes',
              style: TextStyle(fontWeight: FontWeight.w700)),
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
                InkWell(
                  onTap: () => update(() => doc.applyTheme(i)),
                  child: Container(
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
                        Text(folioThemes[i].name,
                            style: TextStyle(
                                color: docColor(folioThemes[i].ink))),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          _dropdown(
              'Body font',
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
                  'custom:${f['key']}': f['name'] as String? ?? 'Custom',
              }),
          _dropdown(
              'Title & headings',
              doc.heading,
              [
                'Match body',
                'Lora',
                'DM',
                for (final f in _customFonts) 'custom:${f['key']}',
              ],
              (v) => update(() => doc.heading = v),
              labels: {
                'Match body': 'Match body',
                'Lora': 'Lora',
                'DM': 'DM Sans',
                for (final f in _customFonts)
                  'custom:${f['key']}': f['name'] as String? ?? 'Custom',
              }),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await FolioFiles.pickFile();
              if (picked == null) return;
              final name = picked['name'] as String? ?? 'Font';
              if (!RegExp(r'\.(ttf|otf)$', caseSensitive: false)
                  .hasMatch(name)) {
                _snack('Choose a TTF or OTF font file');
                return;
              }
              try {
                final key = await widget.store.addCustomFont(
                    name, picked['bytes'] as Uint8List);
                await _loadDesignAssets();
                update(() => doc.font = 'custom:$key');
              } catch (e) {
                _snack('Font import failed: $e');
              }
            },
            icon: const Icon(Icons.font_download_outlined),
            label: const Text('Add custom font (TTF/OTF)'),
          ),
          const SizedBox(height: 14),
          const Text('Templates',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final preset in const [
              ('Poetry', 0, 13.0, 1.9),
              ('Essay', 3, 12.0, 1.6),
              ('Night notes', 1, 12.5, 1.7),
              ('Garden journal', 2, 12.0, 1.65),
            ])
              ActionChip(
                label: Text(preset.$1),
                onPressed: () => update(() {
                  doc.applyTheme(preset.$2);
                  doc.size = preset.$3;
                  doc.leading = preset.$4;
                }),
              ),
            for (final template in _templates)
              ActionChip(
                label: Text(template['name'] as String? ?? 'Template'),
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
          ]),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final controller = TextEditingController();
              final name = await showDialog<String>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Save design as template'),
                  content: TextField(
                      controller: controller,
                      autofocus: true,
                      decoration:
                          const InputDecoration(hintText: 'Template name')),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(strings.cancel)),
                    FilledButton(
                        onPressed: () =>
                            Navigator.pop(context, controller.text.trim()),
                        child: const Text('Save')),
                  ],
                ),
              );
              if (name != null && name.isNotEmpty) {
                await widget.store.saveTemplate(name, doc);
                await _loadDesignAssets();
                update(() {});
                _snack('Template saved');
              }
            },
            icon: const Icon(Icons.bookmark_add_outlined),
            label: const Text('Save current design as template'),
          ),
          _dropdown('Malayalam fallback', doc.ml, const ['Serif', 'Sans'],
              (v) => update(() => doc.ml = v)),
          _slider('Text size', doc.size, 8, 32, 'pt',
              (v) => update(() => doc.size = v)),
          _slider('Line spacing', doc.leading, 1.2, 2.4, '',
              (v) => update(() => doc.leading = v)),
          _slider('Paragraph spacing', doc.gap, 0, 28, 'pt',
              (v) => update(() => doc.gap = v)),
          _slider('Heading scale', doc.scale, 1.1, 3, '',
              (v) => update(() => doc.scale = v)),
          _dropdown('Alignment', doc.align,
              const ['Left', 'Center', 'Right'],
              (v) => update(() => doc.align = v)),
          const SizedBox(height: 8),
          const Text('Colors',
              style: TextStyle(fontWeight: FontWeight.w700)),
          _colorField('Paper', doc.bg, (v) => update(() => doc.bg = v)),
          _colorField('Ink', doc.ink, (v) => update(() => doc.ink = v)),
          _colorField(
              'Accent', doc.accent, (v) => update(() => doc.accent = v)),
          Text(
              'Text contrast ${ratio.toStringAsFixed(1)}:1 — ${ratio >= 4.5 ? 'Good' : 'Try 4.5:1 or higher'}'),
        ];
      case 2:
        final dims = pageSizes[doc.format]!;
        return [
          _dropdown('Paper size', doc.format, pageSizes.keys.toList(),
              (v) => update(() => doc.format = v)),
          Text('${dims[0].round()} × ${dims[1].round()} pt'),
          _dropdown('Orientation', doc.orientation,
              const ['Portrait', 'Landscape'],
              (v) => update(() => doc.orientation = v)),
          _slider('Page margins', doc.margin, 32, 90, 'pt',
              (v) => update(() => doc.margin = v)),
        ];
      case 3:
        // Cover editor lives inside this project's Cover section:
        // upload + placement/scale/X/Y/crop, live in Preview.
        final isPhoto = doc.art == 'PhotoFull' || doc.art == 'PhotoLower';
        return [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include cover'),
            value: doc.cover,
            onChanged: (v) => update(() => doc.cover = v),
          ),
          if (!doc.cover)
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 4),
              child: Text('Enable cover to add a photo',
                  style: TextStyle(color: Color(0xFF636366))),
            ),
          _dropdown(
              'Artwork',
              doc.art,
              const ['Mountains', 'Plain', 'PhotoFull', 'PhotoLower'],
              (v) => update(() => doc.art = v),
              enabled: doc.cover,
              labels: const {
                'Mountains': 'Mountains',
                'Plain': 'Plain',
                'PhotoFull': 'Photo — full background',
                'PhotoLower': 'Photo — lower half',
              }),
          const SizedBox(height: 6),
          const Text('Custom cover image',
              style: TextStyle(fontWeight: FontWeight.w700)),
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
                    _snack('Image is very large (over 12 MB)');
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
                    ? 'Replace cover image'
                    : 'Upload cover image'),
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
                child: const Text('Remove'),
              ),
            ],
          ]),
          if (isPhoto && doc.hasPhoto) ...[
            const SizedBox(height: 6),
            const Text(
                'Drag the cover in Preview to reposition, or use the sliders.'),
            _slider('Photo scale', doc.photoScale, 0.5, 3, '×',
                (v) => update(() => doc.photoScale = v), enabled: doc.cover),
            _slider('Photo X position', doc.photoX, -1, 1, '',
                (v) => update(() => doc.photoX = v), enabled: doc.cover),
            _slider('Photo Y position', doc.photoY, -1, 1, '',
                (v) => update(() => doc.photoY = v), enabled: doc.cover),
            _slider('Crop left', doc.photoCropL, 0, 0.45, '',
                (v) => update(() => doc.photoCropL = v), enabled: doc.cover),
            _slider('Crop right', doc.photoCropR, 0, 0.45, '',
                (v) => update(() => doc.photoCropR = v), enabled: doc.cover),
            _slider('Crop top', doc.photoCropT, 0, 0.45, '',
                (v) => update(() => doc.photoCropT = v), enabled: doc.cover),
            _slider('Crop bottom', doc.photoCropB, 0, 0.45, '',
                (v) => update(() => doc.photoCropB = v), enabled: doc.cover),
            _slider('Dark overlay', doc.photoOverlay, 0, 0.8, '',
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
              child: const Text('Reset photo editing'),
            ),
          ],
          _textField('Title', doc.title, (v) {
            _title.text = v;
            update(() => doc.title = v);
          }),
          _textField('Subtitle', doc.sub, (v) => update(() => doc.sub = v)),
          _textField(
              'Author', doc.author, (v) => update(() => doc.author = v)),
          _slider('Title size', doc.titleSize, 24, 110, 'pt',
              (v) => update(() => doc.titleSize = v)),
          _dropdown('Position', doc.position,
              const ['Left', 'Center', 'Right'],
              (v) => update(() => doc.position = v)),
        ];
      default:
        return [
          const Text('Header & footer',
              style: TextStyle(fontWeight: FontWeight.w700)),
          _textField('Running header', doc.header,
              (v) => update(() => doc.header = v)),
          _textField(
              'Footer', doc.footer, (v) => update(() => doc.footer = v)),
          const Text('Use {title}, {author}, {page} and {pages}.'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Page numbers'),
            value: doc.numbers,
            onChanged: (v) => update(() => doc.numbers = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Divider lines'),
            value: doc.rule,
            onChanged: (v) => update(() => doc.rule = v),
          ),
          _slider('First page number', doc.start.toDouble(), 1, 100, '',
              (v) => update(() => doc.start = v.round())),
          _slider('Header/footer size', doc.footSize, 7, 14, 'pt',
              (v) => update(() => doc.footSize = v)),
          const Divider(),
          Text(
              '${wordCount(doc.body)} words · ${doc.body.length} characters · $_totalPages pages'),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _export('backup'),
            icon: const Icon(Icons.backup_outlined),
            label: const Text('Back up current project (.folio.json)'),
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
                        font['name'] as String? ?? 'Imported font',
                        base64Decode(font['data'] as String));
                  } catch (_) {}
                }
                await widget.store.save(restored);
                if (mounted) {
                  Navigator.of(context).pop();
                  _snack('Restored “${restored.title}” to Library');
                }
              } catch (e) {
                if (mounted) _snack('Restore failed: $e');
              }
            },
            icon: const Icon(Icons.restore),
            label: const Text('Restore Folio project'),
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
    final display = value == value.roundToDouble()
        ? '${value.round()}$unit'
        : '${value.toStringAsFixed(2)}$unit';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(child: Text(label)),
        Text(display),
        SizedBox(
          width: 170,
          child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: enabled ? onChanged : null),
        ),
      ]),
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
                InkWell(
                  onTap: () => onChanged(hex),
                  child: Container(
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
                decoration: const InputDecoration(
                    labelText: 'Custom HEX', hintText: '#RRGGBB'),
                onFieldSubmitted: (v) {
                  if (parseHexColor(v) != null) {
                    onChanged(v.startsWith('#') ? v : '#$v');
                  } else {
                    _snack('Enter a colour like #ED5325');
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
