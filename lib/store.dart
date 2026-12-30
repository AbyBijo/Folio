import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'models.dart';

/// Thin wrapper over the native `folio/files` channel (SAF pick/save,
/// share sheet, app-private files dir, shared-text intent). Keeping this
/// native avoids extra plugins and their AGP compatibility risk.
class FolioFiles {
  static const _channel = MethodChannel('folio/files');

  static Future<String> docsDir() async {
    final dir = await _channel.invokeMethod<String>('getDocsDir');
    return dir ?? Directory.systemTemp.path;
  }

  /// Returns {'name': String, 'bytes': Uint8List} or null if cancelled.
  static Future<Map<String, dynamic>?> pickFile() async {
    final result =
        await _channel.invokeMapMethod<String, dynamic>('pickFile');
    return result;
  }

  /// SAF create-document save. Returns the saved display name after
  /// the native side has written AND verified every byte, or null if
  /// the user cancelled the picker (nothing is written then).
  static Future<String?> saveFile(
      String name, String mime, Uint8List bytes) async {
    return _channel.invokeMethod<String>('saveFile', {
      'name': name,
      'mime': mime,
      'bytes': bytes,
    });
  }

  /// Open an https link in the browser (About Developer). Native
  /// ACTION_VIEW intent; no new dependency.
  static Future<bool> openUrl(String url) async {
    try {
      final ok =
          await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareFile(
      String name, String mime, Uint8List bytes) async {
    final ok = await _channel.invokeMethod<bool>('shareFile', {
      'name': name,
      'mime': mime,
      'bytes': bytes,
    });
    return ok ?? false;
  }

  static Future<String?> sharedText() =>
      _channel.invokeMethod<String>('getSharedText');

  /// PDF received via Open-with-Folio (VIEW/SEND), consumed once.
  static Future<Map<String, dynamic>?> sharedPdf() =>
      _channel.invokeMapMethod<String, dynamic>('getSharedPdf');

  /// Pick several PDFs; native copies each to cache and returns a
  /// list of {'name','path','size'}.
  static Future<List<Map<String, dynamic>>> pickPdfs() async {
    final r = await _channel.invokeListMethod<dynamic>('pickPdfs');
    return [
      for (final e in r ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
  }

  /// Pick several images; same shape as [pickPdfs].
  static Future<List<Map<String, dynamic>>> pickImages() async {
    final r = await _channel.invokeListMethod<dynamic>('pickImages');
    return [
      for (final e in r ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
  }

  /// Choose the default output folder (persisted SAF tree grant).
  /// Returns its display label, or null when cancelled.
  static Future<String?> pickOutputFolder() =>
      _channel.invokeMethod<String>('pickOutputFolder');

  /// Save into the chosen output folder. Returns the file name.
  static Future<String?> saveToOutputFolder(
          String name, String mime, Uint8List bytes) =>
      _channel.invokeMethod<String>('saveToOutputFolder',
          {'name': name, 'mime': mime, 'bytes': bytes});

  /// Re-encode image bytes as JPEG at [quality] (compress tool).
  static Future<Uint8List> jpegEncode(Uint8List bytes, int quality) async {
    final r = await _channel.invokeMethod<Uint8List>(
        'jpegEncode', {'bytes': bytes, 'quality': quality});
    if (r == null) throw StateError('JPEG encode failed');
    return r;
  }

  /// Pick an image from gallery/files via SAF. Same shape as pickFile.
  static Future<Map<String, dynamic>?> pickImage() =>
      _channel.invokeMapMethod<String, dynamic>('pickImage');

  /// Pick a PDF via SAF; native copies it to cache and returns
  /// {'name','path','size'} so large files never cross as bytes.
  static Future<Map<String, dynamic>?> pickPdf() =>
      _channel.invokeMapMethod<String, dynamic>('pickPdf');

  /// Open a cached PDF with Android PdfRenderer.
  /// Returns {'pageCount': int, 'sizes': [[wPt,hPt],...]}.
  static Future<Map<String, dynamic>> pdfOpen(String path) async {
    final r = await _channel
        .invokeMapMethod<String, dynamic>('pdfOpen', {'path': path});
    if (r == null) throw StateError('Could not open this PDF');
    return r;
  }

  /// Render one page to PNG bytes at [width] pixels wide.
  static Future<Uint8List> pdfRender(int page, int width) async {
    final r = await _channel.invokeMethod<Uint8List>(
        'pdfRender', {'page': page, 'width': width});
    if (r == null) throw StateError('Could not render page ${page + 1}');
    return r;
  }

  static Future<void> pdfClose() async {
    try {
      await _channel.invokeMethod<bool>('pdfClose');
    } catch (_) {}
  }

  /// Print a PDF through Android PrintManager.
  static Future<bool> printPdf(String name, Uint8List bytes) async {
    final ok = await _channel.invokeMethod<bool>('printPdf', {
      'name': name,
      'bytes': bytes,
    });
    return ok ?? false;
  }
}

/// App-private JSON storage: one file per document plus a meta file
/// holding the seeded flag and appearance choice.
class DocStore {
  final Directory dir;
  DocStore(this.dir);

  static Future<DocStore> open() async {
    final base = await FolioFiles.docsDir();
    final dir = Directory('$base/folio_docs');
    if (!await dir.exists()) await dir.create(recursive: true);
    return DocStore(dir);
  }

  File get _metaFile => File('${dir.path}/_meta.json');

  Future<Map<String, dynamic>> readMeta() async {
    try {
      if (await _metaFile.exists()) {
        final decoded = jsonDecode(await _metaFile.readAsString());
        if (decoded is Map<String, dynamic>) return decoded;
      }
    } catch (_) {
      // Corrupt meta falls back to defaults.
    }
    return <String, dynamic>{};
  }

  Future<void> writeMeta(Map<String, dynamic> meta) =>
      _metaFile.writeAsString(jsonEncode(meta));

  int _idCounter = 0;
  String newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

  Future<List<FolioDoc>> loadAll() async {
    final meta = await readMeta();
    final docs = <FolioDoc>[];
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.json') &&
          !entity.path.endsWith('_meta.json')) {
        try {
          final decoded = jsonDecode(await entity.readAsString());
          if (decoded is Map<String, dynamic>) {
            docs.add(FolioDoc.fromJson(decoded));
          }
        } catch (_) {
          // Skip unreadable document files rather than crashing.
        }
      }
    }
    if (docs.isEmpty && meta['seeded'] != true) {
      final sample = FolioDoc.sample(newId());
      await save(sample);
      docs.add(sample);
      meta['seeded'] = true;
      await writeMeta(meta);
    }
    docs.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return docs;
  }

  Future<void> save(FolioDoc doc) async {
    doc.updatedAt = DateTime.now().millisecondsSinceEpoch;
    final tmp = File('${dir.path}/${doc.id}.json.tmp');
    await tmp.writeAsString(jsonEncode(doc.toJson()));
    await tmp.rename('${dir.path}/${doc.id}.json');
  }

  Future<void> delete(FolioDoc doc) async {
    final file = File('${dir.path}/${doc.id}.json');
    if (await file.exists()) await file.delete();
  }

  // ---- Custom fonts -------------------------------------------------
  Directory get _fontsDir => Directory('${dir.path}/fonts');

  Future<List<Map<String, dynamic>>> customFonts() async {
    final meta = await readMeta();
    final list = meta['fonts'];
    if (list is List) {
      return [
        for (final f in list)
          if (f is Map) Map<String, dynamic>.from(f),
      ];
    }
    return [];
  }

  /// Register every stored custom font with the engine (startup).
  Future<void> loadCustomFonts() async {
    for (final font in await customFonts()) {
      final key = font['key'] as String?;
      final file = font['file'] as String?;
      if (key == null || file == null) continue;
      try {
        final bytes = await File('${_fontsDir.path}/$file').readAsBytes();
        final loader = FontLoader(key)
          ..addFont(Future.value(ByteData.view(bytes.buffer)));
        await loader.load();
      } catch (_) {
        // A corrupt font file must not block startup.
      }
    }
  }

  /// Save + register a custom font. Returns its family key.
  Future<String> addCustomFont(String name, Uint8List bytes) async {
    if (!await _fontsDir.exists()) {
      await _fontsDir.create(recursive: true);
    }
    final clean = name.replaceAll(RegExp(r'\.[^.]+$'), '').trim();
    final key = 'FolioCustom-${clean.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')}';
    final fileName = '$key.font';
    await File('${_fontsDir.path}/$fileName').writeAsBytes(bytes);
    final loader = FontLoader(key)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
    final meta = await readMeta();
    final fonts = await customFonts()
      ..removeWhere((f) => f['key'] == key)
      ..add({'key': key, 'name': clean, 'file': fileName});
    meta['fonts'] = fonts;
    await writeMeta(meta);
    return key;
  }

  Future<void> removeCustomFont(String key) async {
    final meta = await readMeta();
    final fonts = await customFonts();
    for (final f in fonts.where((f) => f['key'] == key)) {
      final file = File('${_fontsDir.path}/${f['file']}');
      if (await file.exists()) await file.delete();
    }
    fonts.removeWhere((f) => f['key'] == key);
    meta['fonts'] = fonts;
    await writeMeta(meta);
  }

  /// Base64 payloads for backup export of the given font keys.
  Future<List<Map<String, dynamic>>> fontBackupPayloads(
      Iterable<String> keys) async {
    final wanted = keys.toSet();
    final out = <Map<String, dynamic>>[];
    for (final f in await customFonts()) {
      if (!wanted.contains(f['key'])) continue;
      try {
        final bytes =
            await File('${_fontsDir.path}/${f['file']}').readAsBytes();
        out.add({
          'key': f['key'],
          'name': f['name'],
          'data': base64Encode(bytes),
        });
      } catch (_) {}
    }
    return out;
  }

  // ---- PDF annotations sidecar ---------------------------------------
  Directory get _annotationsDir => Directory('${dir.path}/annotations');

  String annotationKey(String name, int size) =>
      '${name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}-$size';

  Future<Map<String, dynamic>> loadAnnotations(String key) async {
    try {
      final file = File('${_annotationsDir.path}/$key.json');
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) return decoded;
      }
    } catch (_) {}
    return <String, dynamic>{};
  }

  Future<void> saveAnnotations(
      String key, Map<String, dynamic> data) async {
    if (!await _annotationsDir.exists()) {
      await _annotationsDir.create(recursive: true);
    }
    final tmp = File('${_annotationsDir.path}/$key.json.tmp');
    await tmp.writeAsString(jsonEncode(data));
    await tmp.rename('${_annotationsDir.path}/$key.json');
  }

  // ---- Templates ------------------------------------------------------
  Future<List<Map<String, dynamic>>> templates() async {
    final meta = await readMeta();
    final list = meta['templates'];
    if (list is List) {
      return [
        for (final t in list)
          if (t is Map) Map<String, dynamic>.from(t),
      ];
    }
    return [];
  }

  Future<void> saveTemplate(String name, FolioDoc doc) async {
    final meta = await readMeta();
    final list = await templates()
      ..removeWhere((t) => t['name'] == name)
      ..add({'name': name, 'doc': doc.toDocMap()});
    meta['templates'] = list;
    await writeMeta(meta);
  }

  Future<void> deleteTemplate(String name) async {
    final meta = await readMeta();
    final list = await templates()..removeWhere((t) => t['name'] == name);
    meta['templates'] = list;
    await writeMeta(meta);
  }

  // ---- Storage / cache / whole-library backup (1.4.0) ----------------

  /// Total bytes used by documents, fonts, annotations and meta.
  Future<int> storageBytes() async {
    var total = 0;
    try {
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          try {
            total += await entity.length();
          } catch (_) {}
        }
      }
    } catch (_) {}
    return total;
  }

  /// Delete true cache only: interrupted-save temp files and the
  /// temporary imported-PDF copy. Documents, fonts and annotations
  /// are user data and are never touched. Returns bytes freed.
  Future<int> clearCache() async {
    var freed = 0;
    try {
      await for (final entity in dir.list()) {
        if (entity is File &&
            (entity.path.endsWith('.tmp') ||
                entity.path.endsWith('/imported.pdf'))) {
          try {
            freed += await entity.length();
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
    return freed;
  }

  /// Whole-library backup JSON: every document, saved templates and
  /// app settings, in one restorable file.
  Future<String> backupAllJson() async {
    final docs = await loadAll();
    final meta = await readMeta();
    return jsonEncode({
      'folioLibrary': 1,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'docs': [for (final d in docs) d.toJson()],
      'templates': await templates(),
      'settings': meta['settings'],
      'appearance': meta['appearance'],
      'language': meta['language'],
      'exportDpi': meta['exportDpi'],
    });
  }

  /// Restore a whole-library backup as new copies (existing
  /// documents are never overwritten). Returns how many documents
  /// were restored, or -1 when the file is not a library backup.
  Future<int> restoreAllJson(String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic> ||
        decoded['folioLibrary'] != 1 ||
        decoded['docs'] is! List) {
      return -1;
    }
    var count = 0;
    for (final entry in decoded['docs'] as List) {
      if (entry is! Map) continue;
      final doc = FolioDoc.fromJson(Map<String, dynamic>.from(entry));
      final copy = FolioDoc.fromDocMap(newId(), doc.toDocMap(),
          updatedAt: DateTime.now().millisecondsSinceEpoch);
      await save(copy);
      count++;
    }
    final meta = await readMeta();
    if (decoded['templates'] is List) {
      final existing = await templates();
      final names = {for (final t in existing) t['name']};
      for (final t in decoded['templates'] as List) {
        if (t is Map && !names.contains(t['name'])) {
          existing.add(Map<String, dynamic>.from(t));
        }
      }
      meta['templates'] = existing;
    }
    if (decoded['settings'] is Map) {
      meta['settings'] =
          Map<String, dynamic>.from(decoded['settings'] as Map);
    }
    if (decoded['exportDpi'] is num) meta['exportDpi'] = decoded['exportDpi'];
    await writeMeta(meta);
    return count;
  }
}
