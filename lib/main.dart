import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'models.dart';
import 'pdf_export.dart';
import 'store.dart';
import 'text_utils.dart';

const folioOrange = Color(0xFFED5325);

void main() => runApp(const FolioApp());

class FolioApp extends StatefulWidget {
  const FolioApp({super.key});
  @override
  State<FolioApp> createState() => _FolioAppState();
}

class _FolioAppState extends State<FolioApp> {
  ThemeMode _mode = ThemeMode.system;
  DocStore? _store;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final store = await DocStore.open();
    final meta = await store.readMeta();
    if (!mounted) return;
    setState(() {
      _store = store;
      _mode = switch (meta['appearance']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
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
      home: _store == null
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : LibraryScreen(store: _store!, onAppearance: _setMode, mode: _mode),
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

Color docColor(String hex) => Color(parseHexColor(hex) ?? 0xFF22231F);

class LibraryScreen extends StatefulWidget {
  final DocStore store;
  final ValueChanged<ThemeMode> onAppearance;
  final ThemeMode mode;
  const LibraryScreen(
      {super.key,
      required this.store,
      required this.onAppearance,
      required this.mode});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<FolioDoc> _docs = [];
  String _query = '';
  bool _loading = true;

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
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EditorScreen(store: widget.store, doc: doc),
    ));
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete “${doc.title}”?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await widget.store.delete(doc);
      _load();
    }
  }

  void _settings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Settings',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            const Text('Appearance'),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('System')),
                ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
              ],
              selected: {widget.mode},
              onSelectionChanged: (s) => widget.onAppearance(s.first),
            ),
            const SizedBox(height: 18),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const FolioLogo(size: 28),
              title: const Text('Folio — PDF Studio'),
              subtitle: const Text(
                  'Version 1.0.0 · Offline document studio\nFonts: Lora, DM Sans, Noto Malayalam (SIL OFL 1.1)'),
            ),
            TextButton(
              onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'Folio',
                  applicationVersion: '1.0.0'),
              child: const Text('Open-source licenses'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _docs
        .where((d) =>
            d.title.toLowerCase().contains(_query.toLowerCase()) ||
            d.author.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          FolioLogo(size: 28),
          SizedBox(width: 10),
          Text('Folio', style: TextStyle(fontWeight: FontWeight.w800)),
          SizedBox(width: 8),
          Text('PDF Studio',
              style: TextStyle(fontSize: 13, color: Color(0xFF636366))),
        ]),
        actions: [
          IconButton(
              onPressed: _import,
              icon: const Icon(Icons.file_upload_outlined),
              tooltip: 'Import'),
          IconButton(
              onPressed: _settings,
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings'),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newDoc,
        backgroundColor: folioOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SearchBar(
                    hintText: 'Search documents',
                    leading: const Icon(Icons.search),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                              'No documents yet.\nTap New or Import to begin.',
                              textAlign: TextAlign.center))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final doc = filtered[i];
                            final date = DateTime.fromMillisecondsSinceEpoch(
                                doc.updatedAt);
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: Container(
                                  width: 44,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: docColor(doc.bg),
                                    borderRadius: BorderRadius.circular(6),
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
                                    '${doc.author.isEmpty ? 'No author' : doc.author} · ${date.day}/${date.month}/${date.year} · ${wordCount(doc.body)} words'),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'duplicate') _duplicate(doc);
                                    if (v == 'delete') _delete(doc);
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                        value: 'duplicate',
                                        child: Text('Duplicate')),
                                    PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Delete')),
                                  ],
                                ),
                                onTap: () => _open(doc),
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

class EditorScreen extends StatefulWidget {
  final DocStore store;
  final FolioDoc doc;
  const EditorScreen({super.key, required this.store, required this.doc});
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _title;
  late final TextEditingController _body;
  Timer? _saveTimer;
  String _saveState = 'Saved';
  bool _preview = false;
  int _page = 0;
  double _zoom = 1;
  final List<String> _undo = [];
  final List<String> _redo = [];
  String _lastBody = '';

  FolioDoc get doc => widget.doc;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: doc.title);
    _body = TextEditingController(text: doc.body);
    _lastBody = doc.body;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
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
    setState(() => _saveState = 'Saving…');
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 550), () async {
      try {
        await widget.store.save(doc);
        if (mounted) setState(() => _saveState = 'Saved');
      } catch (_) {
        if (mounted) setState(() => _saveState = 'Unsaved');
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

  Future<void> _export(String kind) async {
    try {
      final Uint8List bytes;
      final String name;
      final String mime;
      if (kind == 'pdf') {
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
      final action = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: Text('Save $name'),
              onTap: () => Navigator.pop(context, 'save'),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text('Share $name'),
              onTap: () => Navigator.pop(context, 'share'),
            ),
          ]),
        ),
      );
      if (action == 'save') {
        final ok = await FolioFiles.saveFile(name, mime, bytes);
        if (ok && mounted) _snack('Saved $name');
      } else if (action == 'share') {
        await FolioFiles.shareFile(name, mime, bytes);
      }
    } catch (e) {
      if (mounted) _snack('Export failed: $e');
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
              PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
              PopupMenuItem(value: 'txt', child: Text('Export TXT')),
              PopupMenuItem(
                  value: 'backup', child: Text('Export .folio.json backup')),
            ],
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                  color: folioOrange,
                  borderRadius: BorderRadius.circular(10)),
              child: const Center(
                  child: Text('Export',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700))),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                    value: false,
                    icon: Icon(Icons.edit_outlined),
                    label: Text('Write')),
                ButtonSegment(
                    value: true,
                    icon: Icon(Icons.visibility_outlined),
                    label: Text('Preview')),
              ],
              selected: {_preview},
              onSelectionChanged: (s) =>
                  setState(() => _preview = s.first),
            ),
          ),
          Expanded(child: _preview ? _previewBody() : _writeBody()),
          if (_preview) _pageControls(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) => _openInspector(i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.text_fields), label: 'Text'),
          NavigationDestination(
              icon: Icon(Icons.palette_outlined), label: 'Design'),
          NavigationDestination(
              icon: Icon(Icons.description_outlined), label: 'Page'),
          NavigationDestination(
              icon: Icon(Icons.image_outlined), label: 'Cover'),
          NavigationDestination(
              icon: Icon(Icons.tune), label: 'Details'),
        ],
      ),
    );
  }

  Widget _writeBody() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.all(18),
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
              child: _pageContent(scale),
            ),
          ),
        ),
      );
    });
  }

  TextStyle _docStyle(double scale,
      {double? size, bool heading = false, bool bold = false}) {
    return TextStyle(
      fontFamily: heading ? doc.headingFontFamily : doc.bodyFontFamily,
      fontFamilyFallback: [doc.malayalamFamily],
      fontSize: (size ?? doc.size) * scale,
      height: doc.leading,
      color: docColor(doc.ink),
      fontWeight: bold || heading ? FontWeight.w700 : FontWeight.w400,
    );
  }

  TextAlign get _textAlign => switch (doc.align) {
        'Center' => TextAlign.center,
        'Right' => TextAlign.right,
        _ => TextAlign.left,
      };

  Widget _pageContent(double scale) {
    if (doc.cover && _page == 0) return _coverContent(scale);
    final pages = paginate(doc);
    final index = doc.cover ? _page - 1 : _page;
    final blocks = index >= 0 && index < pages.length
        ? pages[index]
        : const <Block>[];
    final pageNumber = doc.start + index;
    final header =
        substituteTemplate(doc.header, doc, pageNumber, _totalPages);
    final footer =
        substituteTemplate(doc.footer, doc, pageNumber, _totalPages);
    return Padding(
      padding: EdgeInsets.all(doc.margin * scale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header.isNotEmpty)
            Text(header, style: _docStyle(scale, size: doc.footSize)),
          if (doc.rule && header.isNotEmpty)
            Container(
                margin: EdgeInsets.symmetric(vertical: 6 * scale),
                height: 1,
                color: docColor(doc.accent)),
          Expanded(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final block in blocks) _blockWidget(block, scale),
                ],
              ),
            ),
          ),
          if (doc.rule)
            Container(
                margin: EdgeInsets.symmetric(vertical: 6 * scale),
                height: 1,
                color: docColor(doc.accent)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                  child: Text(footer,
                      style: _docStyle(scale, size: doc.footSize))),
              if (doc.numbers)
                Text('$pageNumber',
                    style: _docStyle(scale, size: doc.footSize)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _blockWidget(Block block, double scale) {
    final heading = block.kind == BlockKind.heading1 ||
        block.kind == BlockKind.heading2;
    final text = Text(
      block.text,
      textAlign: _textAlign,
      style: _docStyle(scale,
          size: blockFontSize(doc, block), heading: heading),
    );
    switch (block.kind) {
      case BlockKind.quote:
        return Container(
          margin: EdgeInsets.only(
              bottom: (doc.gap + 6) * scale, top: 6 * scale),
          padding: EdgeInsets.only(left: 14 * scale),
          decoration: BoxDecoration(
            border: Border(
                left: BorderSide(
                    color: docColor(doc.accent), width: 2.5 * scale)),
          ),
          child: text,
        );
      case BlockKind.bullet:
        return Padding(
          padding: EdgeInsets.only(left: 18 * scale, bottom: doc.gap * scale),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ',
                  style: _docStyle(scale)
                      .copyWith(color: docColor(doc.accent))),
              Expanded(child: text),
            ],
          ),
        );
      case BlockKind.heading1:
      case BlockKind.heading2:
        return Padding(
          padding: EdgeInsets.only(
              top: (doc.gap + 8) * scale, bottom: (doc.gap + 4) * scale),
          child: text,
        );
      default:
        return Padding(
          padding: EdgeInsets.only(bottom: doc.gap * scale),
          child: text,
        );
    }
  }

  Widget _coverContent(double scale) {
    final align = switch (doc.position) {
      'Center' => TextAlign.center,
      'Right' => TextAlign.right,
      _ => TextAlign.left,
    };
    final cross = switch (doc.position) {
      'Center' => CrossAxisAlignment.center,
      'Right' => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };
    return Padding(
      padding: EdgeInsets.all(doc.pageWidth * 0.1 * scale),
      child: Column(
        crossAxisAlignment: cross,
        children: [
          if (doc.sub.isNotEmpty)
            Text(doc.sub,
                textAlign: align,
                style: _docStyle(scale, size: 13, bold: true)),
          SizedBox(height: 14 * scale),
          Container(
              width: 48 * scale, height: 3 * scale,
              color: docColor(doc.accent)),
          SizedBox(height: 22 * scale),
          Text(doc.title,
              textAlign: align,
              style: _docStyle(scale, size: doc.titleSize, heading: true)
                  .copyWith(height: 1.21)),
          SizedBox(height: 18 * scale),
          if (doc.author.isNotEmpty)
            Text(doc.author,
                textAlign: align, style: _docStyle(scale, size: 19)),
          const Spacer(),
          if (doc.art == 'Mountains')
            SizedBox(
              width: doc.pageWidth * 0.8 * scale,
              height: doc.pageHeight * 0.34 * scale,
              child: CustomPaint(
                  painter: MountainsPainter(
                      ink: docColor(doc.ink),
                      accent: docColor(doc.accent))),
            ),
        ],
      ),
    );
  }

  void _openInspector(int index) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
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
            builder: (context, controller) => ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                Text(
                  const ['Text', 'Design', 'Page', 'Cover', 'Details'][index],
                  style: const TextStyle(
                      fontSize: 21, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                ..._inspectorFields(index, update),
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
              'Edit the text in Write mode. Headings, quotes, lists and page breaks are recognised when Markdown shortcuts are on.'),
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
          _dropdown('Body font', doc.font, const ['Lora', 'DM'],
              (v) => update(() => doc.font = v),
              labels: const {'Lora': 'Lora', 'DM': 'DM Sans'}),
          _dropdown('Title & headings', doc.heading,
              const ['Match body', 'Lora', 'DM'],
              (v) => update(() => doc.heading = v),
              labels: const {
                'Match body': 'Match body',
                'Lora': 'Lora',
                'DM': 'DM Sans'
              }),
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
        return [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include cover'),
            value: doc.cover,
            onChanged: (v) => update(() => doc.cover = v),
          ),
          _dropdown('Artwork', doc.art, const ['Mountains', 'Plain'],
              (v) => update(() => doc.art = v)),
          _textField('Title', doc.title, (v) {
            _title.text = v;
            update(() => doc.title = v);
          }),
          _textField('Subtitle', doc.sub, (v) => update(() => doc.sub = v)),
          _textField(
              'Author', doc.author, (v) => update(() => doc.author = v)),
          _slider('Title size', doc.titleSize, 24, 110, 'pt',
              (v) => update(() => doc.titleSize = v)),
          const Text('Long titles shrink to fit in the reference; '
              'check Preview after changing size.'),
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
                final restored = FolioDoc.fromBackup(
                    decodeTextBytes(picked['bytes'] as Uint8List),
                    widget.store.newId());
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
      {Map<String, String>? labels}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DropdownButtonFormField<String>(
        initialValue: options.contains(value) ? value : options.first,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final o in options)
            DropdownMenuItem(value: o, child: Text(labels?[o] ?? o)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max,
      String unit, ValueChanged<double> onChanged) {
    final display = value == value.roundToDouble()
        ? '${value.round()}$unit'
        : '${value.toStringAsFixed(2)}$unit';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(label)),
        Text(display),
        SizedBox(
          width: 170,
          child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged),
        ),
      ]),
    );
  }

  Widget _textField(
      String label, String value, ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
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
      padding: const EdgeInsets.symmetric(vertical: 6),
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

/// Layered mountains, orange sun and birds for the cover preview.
class MountainsPainter extends CustomPainter {
  final Color ink;
  final Color accent;
  const MountainsPainter({required this.ink, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width * 0.72, size.height * 0.38),
      size.width * 0.09,
      Paint()..color = accent,
    );
    final layers = <List<List<double>>>[
      [
        [0, 0.70], [0.22, 0.38], [0.45, 0.62], [0.68, 0.34], [1, 0.66]
      ],
      [
        [0, 0.82], [0.30, 0.48], [0.55, 0.74], [0.80, 0.45], [1, 0.78]
      ],
      [
        [0, 0.95], [0.35, 0.60], [0.62, 0.86], [0.85, 0.58], [1, 0.92]
      ],
    ];
    final alphas = [0.25, 0.55, 1.0];
    for (var i = 0; i < layers.length; i++) {
      final path = Path()..moveTo(0, size.height);
      for (final p in layers[i]) {
        path.lineTo(p[0] * size.width, p[1] * size.height);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
          path, Paint()..color = ink.withValues(alpha: alphas[i]));
    }
    final birdPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final bird in [
      [0.24, 0.18],
      [0.36, 0.12],
      [0.55, 0.20],
    ]) {
      final bx = bird[0] * size.width;
      final by = bird[1] * size.height;
      final w = size.width * 0.035;
      final path = Path()
        ..moveTo(bx - w, by)
        ..lineTo(bx, by - w * 0.55)
        ..lineTo(bx + w, by);
      canvas.drawPath(path, birdPaint);
    }
  }

  @override
  bool shouldRepaint(covariant MountainsPainter oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.accent != accent;
}
