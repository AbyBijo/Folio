import 'dart:convert';
import 'dart:io';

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

  static Future<bool> saveFile(
      String name, String mime, Uint8List bytes) async {
    final ok = await _channel.invokeMethod<bool>('saveFile', {
      'name': name,
      'mime': mime,
      'bytes': bytes,
    });
    return ok ?? false;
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

  String newId() =>
      '${DateTime.now().millisecondsSinceEpoch}-${DateTime.now().microsecond}';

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
}
