import 'dart:convert';
import 'dart:math' as math;

import 'models.dart';

/// Decode imported text: UTF-8 (with/without BOM), UTF-16 LE/BE BOM.
String decodeTextBytes(List<int> bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _decodeUtf16(bytes.sublist(2), littleEndian: false);
  }
  var start = 0;
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    start = 3;
  }
  return utf8.decode(bytes.sublist(start), allowMalformed: false);
}

String _decodeUtf16(List<int> bytes, {required bool littleEndian}) {
  final units = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    units.add(littleEndian
        ? bytes[i] | (bytes[i + 1] << 8)
        : (bytes[i] << 8) | bytes[i + 1]);
  }
  return String.fromCharCodes(units);
}

int wordCount(String body) {
  final trimmed = body.trim();
  if (trimmed.isEmpty) return 0;
  return trimmed.split(RegExp(r'\s+')).length;
}

bool containsMalayalam(String text) =>
    text.runes.any((r) => r >= 0x0D00 && r <= 0x0D7F);

/// Parse #RRGGBB (or RRGGBB) to an ARGB int, or null.
int? parseHexColor(String hex) {
  var h = hex.trim();
  if (h.startsWith('#')) h = h.substring(1);
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(h)) return null;
  return 0xFF000000 | int.parse(h, radix: 16);
}

String hexOf(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

double _luminance(int argb) {
  double channel(int v) {
    final c = v / 255.0;
    return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel((argb >> 16) & 0xFF) +
      0.7152 * channel((argb >> 8) & 0xFF) +
      0.0722 * channel(argb & 0xFF);
}

/// WCAG contrast ratio between two #RRGGBB colors.
double contrastRatio(String a, String b) {
  final ca = parseHexColor(a);
  final cb = parseHexColor(b);
  if (ca == null || cb == null) return 1;
  final la = _luminance(ca);
  final lb = _luminance(cb);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

enum BlockKind { heading1, heading2, quote, bullet, divider, pageBreak, para }

class Block {
  final BlockKind kind;
  final String text;

  /// True for line-split continuation chunks of a long block that
  /// flowed onto the next page (no repeated bullet glyph).
  final bool continued;
  const Block(this.kind, this.text, {this.continued = false});
}

/// Safe export file base name: keeps Unicode letters (Malayalam
/// titles stay intact), removes only path-illegal characters.
String safeFileBase(String title) {
  var base = title.trim();
  base = base.replaceAll(RegExp(r'[/\\:*?"<>|\u0000-\u001F\u007F]'), ' ');
  base = base.replaceAll(RegExp(r'\s+'), ' ').trim();
  base = base.replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
  if (base.length > 120) base = base.substring(0, 120).trim();
  return base.isEmpty ? 'Untitled' : base;
}

/// Split body into blocks using the reference Markdown shortcuts.
/// When [syntax] is false every non-empty line group is a paragraph.
List<Block> parseBlocks(String body, bool syntax) {
  final blocks = <Block>[];
  for (final raw in body.split(RegExp(r'\r\n?|\n'))) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) continue;
    if (syntax && line.trim() == '---') {
      blocks.add(const Block(BlockKind.pageBreak, ''));
    } else if (syntax && line.startsWith('# ')) {
      blocks.add(Block(BlockKind.heading1, line.substring(2).trim()));
    } else if (syntax && line.startsWith('## ')) {
      blocks.add(Block(BlockKind.heading2, line.substring(3).trim()));
    } else if (syntax && line.startsWith('> ')) {
      blocks.add(Block(BlockKind.quote, line.substring(2).trim()));
    } else if (syntax && line.startsWith('- ')) {
      blocks.add(Block(BlockKind.bullet, line.substring(2).trim()));
    } else {
      blocks.add(Block(BlockKind.para, line.trim()));
    }
  }
  if (blocks.isEmpty) blocks.add(const Block(BlockKind.para, ''));
  return blocks;
}

double blockFontSize(FolioDoc doc, Block block) {
  switch (block.kind) {
    case BlockKind.heading1:
      return doc.size * doc.scale;
    case BlockKind.heading2:
      return doc.size * (1 + (doc.scale - 1) * 0.55);
    default:
      return doc.size;
  }
}

/// Estimated height in points of [block] at the document's text width.
/// Approximation shared by preview pagination; PDF uses real layout.
double estimateBlockHeight(FolioDoc doc, Block block) {
  if (block.kind == BlockKind.pageBreak) return 0;
  final textWidth = doc.pageWidth - doc.margin * 2;
  final fontSize = blockFontSize(doc, block);
  final charsPerLine = math.max(8, (textWidth / (fontSize * 0.52)).floor());
  final lines =
      math.max(1, (plainInline(block.text, doc.syntax).length / charsPerLine).ceil());
  return lines * fontSize * doc.leading + doc.gap;
}

/// Paginate body blocks. Returns pages of blocks (cover excluded).
List<List<Block>> paginate(FolioDoc doc) {
  final capacity = doc.pageHeight - doc.margin * 2 - 36;
  final pages = <List<Block>>[];
  var current = <Block>[];
  var used = 0.0;
  for (final block in parseBlocks(doc.body, doc.syntax)) {
    if (block.kind == BlockKind.pageBreak) {
      pages.add(current);
      current = <Block>[];
      used = 0;
      continue;
    }
    final h = estimateBlockHeight(doc, block);
    if (current.isNotEmpty && used + h > capacity) {
      pages.add(current);
      current = <Block>[];
      used = 0;
    }
    current.add(block);
    used += h;
  }
  pages.add(current);
  return pages;
}

String substituteTemplate(
    String template, FolioDoc doc, int page, int pages) {
  return template
      .replaceAll('{title}', doc.title)
      .replaceAll('{author}', doc.author)
      .replaceAll('{page}', '$page')
      .replaceAll('{pages}', '$pages');
}

class InlineSpan {
  final String text;
  final bool bold;
  final bool italic;
  final String? link;
  const InlineSpan(this.text,
      {this.bold = false, this.italic = false, this.link});
}

/// Parse **bold**, *italic* and [label](url) inline markup.
/// Unmatched markers stay literal. When [syntax] is off, one plain span.
List<InlineSpan> parseInline(String text, bool syntax) {
  if (!syntax || text.isEmpty) return [InlineSpan(text)];
  final spans = <InlineSpan>[];
  final pattern = RegExp(
      r'\*\*(.+?)\*\*|\*([^*]+?)\*|\[([^\]]+)\]\((https?://[^)\s]+)\)');
  var index = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > index) {
      spans.add(InlineSpan(text.substring(index, match.start)));
    }
    if (match.group(1) != null) {
      spans.add(InlineSpan(match.group(1)!, bold: true));
    } else if (match.group(2) != null) {
      spans.add(InlineSpan(match.group(2)!, italic: true));
    } else {
      spans.add(InlineSpan(match.group(3)!, link: match.group(4)));
    }
    index = match.end;
  }
  if (index < text.length) spans.add(InlineSpan(text.substring(index)));
  if (spans.isEmpty) spans.add(InlineSpan(text));
  return spans;
}

/// Plain text with inline markers removed (for estimates/search).
String plainInline(String text, bool syntax) =>
    parseInline(text, syntax).map((s) => s.text).join();
