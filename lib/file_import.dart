import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'text_utils.dart';

/// Text extraction for "Upload from file" (Text inspector) and Library
/// import. No new dependencies:
/// - plain text / Markdown / JSON / CSV / logs / code: UTF-8/UTF-16
///   decode (see [decodeTextBytes]);
/// - DOCX: manual ZIP central-directory parse + raw-deflate inflate
///   via dart:io, then `word/document.xml` tag stripping;
/// - PDF: best-effort extraction of Tj/TJ text from (FlateDecode)
///   content streams. This reads simple text PDFs; scanned or
///   heavily encoded PDFs yield '' and the UI offers Edit PDF instead.
/// - legacy binary .doc: honestly unsupported.
enum ImportKind { text, pdf, docx, docUnsupported, unsupported }

class ImportedText {
  final String text;
  final ImportKind kind;
  const ImportedText(this.text, this.kind);
}

const _textExtensions = {
  'txt', 'md', 'markdown', 'json', 'csv', 'tsv', 'log', 'text',
  'xml', 'html', 'htm', 'yaml', 'yml', 'ini', 'cfg', 'dart', 'py',
  'js', 'ts', 'java', 'kt', 'c', 'h', 'cpp', 'css', 'sh', 'rtf',
};

String _extension(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

ImportKind importKindFor(String name, List<int> bytes) {
  final ext = _extension(name);
  if (ext == 'pdf' ||
      (bytes.length > 4 &&
          bytes[0] == 0x25 && // %PDF
          bytes[1] == 0x50 &&
          bytes[2] == 0x44 &&
          bytes[3] == 0x46)) {
    return ImportKind.pdf;
  }
  if (ext == 'docx') return ImportKind.docx;
  if (ext == 'doc') return ImportKind.docUnsupported;
  if (_textExtensions.contains(ext)) return ImportKind.text;
  if (ext.isEmpty && !bytes.take(512).contains(0)) return ImportKind.text;
  return ImportKind.unsupported;
}

/// Extract readable text from an uploaded file. Returns empty text for
/// a PDF with no extractable text (caller offers Edit PDF). Throws
/// [FormatException] for corrupt DOCX / undecodable text.
ImportedText extractImportedText(String name, Uint8List bytes) {
  final kind = importKindFor(name, bytes);
  switch (kind) {
    case ImportKind.text:
      var text = decodeTextBytes(bytes);
      if (_extension(name) == 'json') {
        text = _folioBackupBody(text) ?? text;
      }
      if (_extension(name) == 'rtf') text = stripRtf(text);
      return ImportedText(text.trim(), kind);
    case ImportKind.docx:
      return ImportedText(extractDocxText(bytes).trim(), kind);
    case ImportKind.pdf:
      return ImportedText(extractPdfText(bytes).trim(), kind);
    case ImportKind.docUnsupported:
    case ImportKind.unsupported:
      return ImportedText('', kind);
  }
}

/// If [text] is a .folio.json backup, its document body; else null.
String? _folioBackupBody(String text) {
  try {
    final decoded = jsonDecode(text);
    if (decoded is Map && decoded['folio'] == 1 && decoded['doc'] is Map) {
      final body = (decoded['doc'] as Map)['body'];
      if (body is String) return body;
    }
  } catch (_) {}
  return null;
}

/// Very small RTF stripper: drops control words/groups, keeps text.
String stripRtf(String rtf) {
  var s = rtf.replaceAll(RegExp(r'\\par[d]?\b'), '\n');
  s = s.replaceAll(RegExp(r'\\tab\b'), '\t');
  s = s.replaceAll(RegExp(r"\{\\\*[^}]*\}"), '');
  s = s.replaceAll(RegExp(r'\\[a-zA-Z]+-?\d* ?'), '');
  s = s.replaceAll(RegExp(r'[{}]'), '');
  return s.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

// ---- DOCX (ZIP + document.xml) ----------------------------------------

/// Read one entry from a ZIP archive using its central directory.
/// Supports stored (0) and deflate (8) entries — what DOCX uses.
Uint8List? zipEntry(Uint8List bytes, String wanted) {
  final data = ByteData.sublistView(bytes);
  // Find End Of Central Directory (signature PK\x05\x06), scanning
  // back over the optional comment (max 64 KiB).
  var eocd = -1;
  final minPos = bytes.length - 22 - 65536 < 0 ? 0 : bytes.length - 22 - 65536;
  for (var i = bytes.length - 22; i >= minPos; i--) {
    if (data.getUint32(i, Endian.little) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) throw const FormatException('Not a valid DOCX (zip) file');
  final count = data.getUint16(eocd + 10, Endian.little);
  var pos = data.getUint32(eocd + 16, Endian.little);
  for (var i = 0; i < count; i++) {
    if (pos + 46 > bytes.length ||
        data.getUint32(pos, Endian.little) != 0x02014b50) {
      break;
    }
    final method = data.getUint16(pos + 10, Endian.little);
    final compressedSize = data.getUint32(pos + 20, Endian.little);
    final nameLen = data.getUint16(pos + 28, Endian.little);
    final extraLen = data.getUint16(pos + 30, Endian.little);
    final commentLen = data.getUint16(pos + 32, Endian.little);
    final localOffset = data.getUint32(pos + 42, Endian.little);
    final name = utf8.decode(
        bytes.sublist(pos + 46, pos + 46 + nameLen),
        allowMalformed: true);
    if (name == wanted) {
      // Local header: fixed 30 bytes + name + extra, then data.
      if (localOffset + 30 > bytes.length ||
          data.getUint32(localOffset, Endian.little) != 0x04034b50) {
        throw const FormatException('Corrupt DOCX entry');
      }
      final localNameLen = data.getUint16(localOffset + 26, Endian.little);
      final localExtraLen = data.getUint16(localOffset + 28, Endian.little);
      final start = localOffset + 30 + localNameLen + localExtraLen;
      final end = start + compressedSize;
      if (end > bytes.length) {
        throw const FormatException('Corrupt DOCX entry');
      }
      final raw = bytes.sublist(start, end);
      if (method == 0) return Uint8List.fromList(raw);
      if (method == 8) {
        return Uint8List.fromList(
            ZLibDecoder(raw: true).convert(raw));
      }
      throw FormatException('Unsupported DOCX compression ($method)');
    }
    pos += 46 + nameLen + extraLen + commentLen;
  }
  return null;
}

/// Plain text from DOCX bytes: paragraphs become lines, tabs kept.
String extractDocxText(Uint8List bytes) {
  final xmlBytes = zipEntry(bytes, 'word/document.xml');
  if (xmlBytes == null) {
    throw const FormatException('Not a valid DOCX file');
  }
  return docxXmlToText(utf8.decode(xmlBytes, allowMalformed: true));
}

String docxXmlToText(String xml) {
  var s = xml;
  s = s.replaceAll(RegExp(r'<w:tab[^>]*/>'), '\t');
  s = s.replaceAll(RegExp(r'<w:br[^>]*/>'), '\n');
  s = s.replaceAll('</w:p>', '\n');
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  s = _unescapeXml(s);
  return s
      .split('\n')
      .map((line) => line.trimRight())
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

String _unescapeXml(String s) {
  return s
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'),
          (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
      .replaceAllMapped(RegExp(r'&#(\d+);'),
          (m) => String.fromCharCode(int.parse(m.group(1)!)))
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}

// ---- PDF text (best effort) -------------------------------------------

/// Best-effort text from PDF content streams: literal/hex strings
/// shown with Tj, TJ, ' and " operators, in (FlateDecode) streams.
/// Returns '' when nothing readable is found (scanned/encoded PDFs).
String extractPdfText(Uint8List bytes) {
  final out = StringBuffer();
  final latin = latin1.decode(bytes, allowInvalid: true);
  var searchFrom = 0;
  while (true) {
    final streamAt = latin.indexOf('stream', searchFrom);
    if (streamAt < 0) break;
    var start = streamAt + 6;
    // Skip the EOL after the `stream` keyword.
    if (start < bytes.length && bytes[start] == 0x0D) start++;
    if (start < bytes.length && bytes[start] == 0x0A) start++;
    final end = latin.indexOf('endstream', start);
    if (end < 0) break;
    searchFrom = end + 9;
    var chunk = bytes.sublist(start, end);
    // Trim trailing EOL that belongs to the keyword, not the data.
    while (chunk.isNotEmpty &&
        (chunk.last == 0x0A || chunk.last == 0x0D)) {
      chunk = chunk.sublist(0, chunk.length - 1);
    }
    final content = _inflateMaybe(chunk);
    if (content == null) continue;
    if (!content.contains('BT')) continue; // not a content stream
    final text = _pdfContentText(content);
    if (text.trim().isNotEmpty) {
      if (out.isNotEmpty) out.write('\n\n');
      out.write(text.trim());
    }
  }
  return out.toString();
}

String? _inflateMaybe(Uint8List chunk) {
  // Uncompressed stream?
  final asText = latin1.decode(chunk, allowInvalid: true);
  if (asText.contains('BT') && asText.contains('Tj')) return asText;
  for (final raw in [false, true]) {
    try {
      final decoded = ZLibDecoder(raw: raw).convert(chunk);
      return latin1.decode(decoded, allowInvalid: true);
    } catch (_) {}
  }
  return null;
}

String _pdfContentText(String content) {
  final out = StringBuffer();
  var i = 0;
  String? pendingString;
  List<Object>? pendingArray;

  void emit(String s) {
    if (s.isEmpty) return;
    out.write(s);
  }

  while (i < content.length) {
    final ch = content[i];
    if (ch == '(') {
      final (value, next) = _pdfLiteralString(content, i);
      pendingString = value;
      pendingArray = null;
      i = next;
    } else if (ch == '<' && i + 1 < content.length && content[i + 1] != '<') {
      final close = content.indexOf('>', i);
      if (close < 0) break;
      pendingString = _pdfHexString(content.substring(i + 1, close));
      pendingArray = null;
      i = close + 1;
    } else if (ch == '[') {
      final (value, next) = _pdfArray(content, i);
      pendingArray = value;
      pendingString = null;
      i = next;
    } else if (_isPdfSpace(ch)) {
      i++;
    } else {
      // Operator / number / name token.
      var j = i;
      while (j < content.length && !_isPdfSpace(content[j]) &&
          !'()<>[]{}/%'.contains(content[j])) {
        j++;
      }
      if (j == i) {
        i++; // stray delimiter (e.g. /Name handled below, % comment)
        if (ch == '%') {
          final nl = content.indexOf('\n', i);
          i = nl < 0 ? content.length : nl + 1;
        } else if (ch == '/') {
          while (i < content.length && !_isPdfSpace(content[i]) &&
              !'()<>[]{}/%'.contains(content[i])) {
            i++;
          }
        }
        continue;
      }
      final token = content.substring(i, j);
      i = j;
      switch (token) {
        case 'Tj':
        case "'":
        case '"':
          if (pendingString != null) emit(pendingString);
          if (token != 'Tj') out.write('\n');
          pendingString = null;
          break;
        case 'TJ':
          if (pendingArray != null) {
            for (final part in pendingArray) {
              if (part is String) {
                emit(part);
              } else if (part is num && part < -120) {
                out.write(' ');
              }
            }
          }
          pendingArray = null;
          break;
        case 'Td':
        case 'TD':
        case 'T*':
        case 'ET':
          out.write('\n');
          break;
      }
    }
  }
  return out
      .toString()
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .join('\n');
}

bool _isPdfSpace(String ch) =>
    ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t' || ch == '\f' ||
    ch == '\x00';

/// Parse a PDF literal string starting at '('; returns decoded text
/// and the index just past ')'.
(String, int) _pdfLiteralString(String s, int start) {
  final bytes = <int>[];
  var depth = 1;
  var i = start + 1;
  while (i < s.length && depth > 0) {
    final ch = s[i];
    if (ch == '\\' && i + 1 < s.length) {
      final next = s[i + 1];
      switch (next) {
        case 'n':
          bytes.add(0x0A);
          i += 2;
          break;
        case 'r':
          bytes.add(0x0D);
          i += 2;
          break;
        case 't':
          bytes.add(0x09);
          i += 2;
          break;
        case '(':
        case ')':
        case '\\':
          bytes.add(next.codeUnitAt(0));
          i += 2;
          break;
        case '\n':
          i += 2; // line continuation
          break;
        case '\r':
          i += 2;
          if (i < s.length && s[i] == '\n') i++;
          break;
        default:
          if (RegExp(r'[0-7]').hasMatch(next)) {
            var octal = '';
            var k = i + 1;
            while (k < s.length &&
                octal.length < 3 &&
                RegExp(r'[0-7]').hasMatch(s[k])) {
              octal += s[k];
              k++;
            }
            bytes.add(int.parse(octal, radix: 8) & 0xFF);
            i = k;
          } else {
            bytes.add(next.codeUnitAt(0));
            i += 2;
          }
      }
    } else if (ch == '(') {
      depth++;
      bytes.add(ch.codeUnitAt(0));
      i++;
    } else if (ch == ')') {
      depth--;
      if (depth > 0) bytes.add(ch.codeUnitAt(0));
      i++;
    } else {
      bytes.add(ch.codeUnitAt(0) & 0xFF);
      i++;
    }
  }
  return (_pdfBytesToText(bytes), i);
}

String _pdfHexString(String hex) {
  final clean = hex.replaceAll(RegExp(r'\s'), '');
  final padded = clean.length.isOdd ? '${clean}0' : clean;
  final bytes = <int>[];
  for (var i = 0; i + 1 < padded.length; i += 2) {
    bytes.add(int.tryParse(padded.substring(i, i + 2), radix: 16) ?? 0);
  }
  return _pdfBytesToText(bytes);
}

/// PDFDocEncoding-ish: UTF-16BE when BOM or mostly zero high bytes,
/// else Latin-1 (close enough for simple text PDFs).
String _pdfBytesToText(List<int> bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16be(bytes.sublist(2));
  }
  if (bytes.length >= 4) {
    var zeros = 0;
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      if (bytes[i] == 0) zeros++;
    }
    if (zeros > bytes.length / 4) return _utf16be(bytes);
  }
  return latin1.decode(bytes, allowInvalid: true);
}

String _utf16be(List<int> bytes) {
  final units = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    units.add((bytes[i] << 8) | bytes[i + 1]);
  }
  return String.fromCharCodes(units);
}

/// Parse a TJ array: strings and kerning numbers.
(List<Object>, int) _pdfArray(String s, int start) {
  final parts = <Object>[];
  var i = start + 1;
  while (i < s.length && s[i] != ']') {
    final ch = s[i];
    if (ch == '(') {
      final (value, next) = _pdfLiteralString(s, i);
      parts.add(value);
      i = next;
    } else if (ch == '<' && i + 1 < s.length && s[i + 1] != '<') {
      final close = s.indexOf('>', i);
      if (close < 0) break;
      parts.add(_pdfHexString(s.substring(i + 1, close)));
      i = close + 1;
    } else if (_isPdfSpace(ch)) {
      i++;
    } else {
      var j = i;
      while (j < s.length && !_isPdfSpace(s[j]) && s[j] != ']') {
        j++;
      }
      final number = num.tryParse(s.substring(i, j));
      if (number != null) parts.add(number);
      i = j == i ? i + 1 : j;
    }
  }
  return (parts, i < s.length ? i + 1 : i);
}
