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

enum BlockKind {
  heading1,
  heading2,
  heading3,
  quote,
  bullet,
  numbered,
  divider,
  pageBreak,
  sectionBreak,
  chapterBreak,
  para
}

/// Break kinds that start a new page in Preview and both PDFs.
bool isBreakKind(BlockKind kind) =>
    kind == BlockKind.pageBreak ||
    kind == BlockKind.sectionBreak ||
    kind == BlockKind.chapterBreak;

class Block {
  final BlockKind kind;
  final String text;

  /// True for line-split continuation chunks of a long block that
  /// flowed onto the next page (no repeated bullet glyph).
  final bool continued;

  /// Per-block alignment override ('Left'|'Center'|'Right'), from an
  /// `@center ` style line prefix; null uses the document alignment.
  final String? align;

  /// List number for numbered blocks.
  final int? number;
  const Block(this.kind, this.text,
      {this.continued = false, this.align, this.number});

  Block copyWith({String? text, bool? continued}) => Block(kind, text ?? this.text,
      continued: continued ?? this.continued, align: align, number: number);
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
  final alignPrefix = RegExp(r'^@(left|center|right)\s+');
  final numbered = RegExp(r'^(\d+)[.)]\s+(.*)$');
  for (final raw in body.split(RegExp(r'\r\n?|\n'))) {
    var line = raw.trimRight();
    if (line.trim().isEmpty) continue;
    String? align;
    if (syntax) {
      final m = alignPrefix.firstMatch(line);
      if (m != null) {
        align = switch (m.group(1)) {
          'center' => 'Center',
          'right' => 'Right',
          _ => 'Left',
        };
        line = line.substring(m.end);
      }
    }
    final trimmed = line.trim();
    if (syntax && trimmed == '---') {
      blocks.add(Block(BlockKind.pageBreak, '', align: align));
    } else if (syntax && trimmed == '===') {
      blocks.add(Block(BlockKind.sectionBreak, '', align: align));
    } else if (syntax && trimmed == '***') {
      blocks.add(Block(BlockKind.chapterBreak, '', align: align));
    } else if (syntax && trimmed == '___') {
      blocks.add(Block(BlockKind.divider, '', align: align));
    } else if (syntax && line.startsWith('### ')) {
      blocks.add(Block(BlockKind.heading3, line.substring(4).trim(),
          align: align));
    } else if (syntax && line.startsWith('## ')) {
      blocks.add(Block(BlockKind.heading2, line.substring(3).trim(),
          align: align));
    } else if (syntax && line.startsWith('# ')) {
      blocks.add(Block(BlockKind.heading1, line.substring(2).trim(),
          align: align));
    } else if (syntax && line.startsWith('> ')) {
      blocks.add(
          Block(BlockKind.quote, line.substring(2).trim(), align: align));
    } else if (syntax && line.startsWith('- ')) {
      blocks.add(
          Block(BlockKind.bullet, line.substring(2).trim(), align: align));
    } else if (syntax && numbered.hasMatch(line)) {
      final m = numbered.firstMatch(line)!;
      blocks.add(Block(BlockKind.numbered, m.group(2)!.trim(),
          align: align, number: int.tryParse(m.group(1)!)));
    } else {
      blocks.add(Block(BlockKind.para, line.trim(), align: align));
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
    case BlockKind.heading3:
      return doc.size * (1 + (doc.scale - 1) * 0.3);
    default:
      return doc.size;
  }
}

/// Estimated height in points of [block] at the document's text width.
/// Approximation shared by preview pagination; PDF uses real layout.
double estimateBlockHeight(FolioDoc doc, Block block) {
  if (isBreakKind(block.kind)) return 0;
  if (block.kind == BlockKind.divider) return 13 + doc.gap;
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
    if (isBreakKind(block.kind)) {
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
  final bool underline;
  final bool strike;
  final bool highlight;
  final String? link;

  /// Inline text colour as #RRGGBB, from {color:#RRGGBB|text}.
  final String? color;

  /// Inline size multiplier, from {size:1.25|text}.
  final double sizeScale;
  const InlineSpan(this.text,
      {this.bold = false,
      this.italic = false,
      this.underline = false,
      this.strike = false,
      this.highlight = false,
      this.link,
      this.color,
      this.sizeScale = 1});

  InlineSpan withText(String value) => InlineSpan(value,
      bold: bold,
      italic: italic,
      underline: underline,
      strike: strike,
      highlight: highlight,
      link: link,
      color: color,
      sizeScale: sizeScale);

  InlineSpan merge({
    bool bold = false,
    bool italic = false,
    bool underline = false,
    bool strike = false,
    bool highlight = false,
    String? link,
    String? color,
    double? sizeScale,
  }) =>
      InlineSpan(text,
          bold: this.bold || bold,
          italic: this.italic || italic,
          underline: this.underline || underline,
          strike: this.strike || strike,
          highlight: this.highlight || highlight,
          link: link ?? this.link,
          color: color ?? this.color,
          sizeScale: sizeScale == null
              ? this.sizeScale
              : this.sizeScale * sizeScale);
}

/// Parse inline markup: **bold**, *italic*, ***both***,
/// ++underline++, ~~strikethrough~~, ==highlight==,
/// [label](url), {color:#RRGGBB|text} and {size:1.25|text}.
/// Markers nest (bold inside colour, italic inside bold, ...).
/// Unmatched markers stay literal. When [syntax] is off, one plain span.
List<InlineSpan> parseInline(String text, bool syntax) {
  if (!syntax || text.isEmpty) return [InlineSpan(text)];
  final spans = _parseInlineInner(text, const InlineSpan(''));
  return spans.isEmpty ? [InlineSpan(text)] : spans;
}

final _inlinePattern = RegExp(
    r'\*\*\*(.+?)\*\*\*'
    r'|\*\*(.+?)\*\*'
    r'|\+\+(.+?)\+\+'
    r'|~~(.+?)~~'
    r'|==(.+?)=='
    r'|\*([^*]+?)\*'
    r'|\[([^\]]+)\]\((https?://[^)\s]+)\)'
    r'|\{color:(#[0-9a-fA-F]{6})\|(.+?)\}'
    r'|\{size:([0-9]*\.?[0-9]+)\|(.+?)\}');

List<InlineSpan> _parseInlineInner(String text, InlineSpan base) {
  final spans = <InlineSpan>[];
  var index = 0;
  for (final match in _inlinePattern.allMatches(text)) {
    if (match.start > index) {
      spans.add(base.withText(text.substring(index, match.start)));
    }
    if (match.group(1) != null) {
      spans.addAll(_parseInlineInner(
          match.group(1)!, base.merge(bold: true, italic: true)));
    } else if (match.group(2) != null) {
      spans.addAll(
          _parseInlineInner(match.group(2)!, base.merge(bold: true)));
    } else if (match.group(3) != null) {
      spans.addAll(
          _parseInlineInner(match.group(3)!, base.merge(underline: true)));
    } else if (match.group(4) != null) {
      spans.addAll(
          _parseInlineInner(match.group(4)!, base.merge(strike: true)));
    } else if (match.group(5) != null) {
      spans.addAll(
          _parseInlineInner(match.group(5)!, base.merge(highlight: true)));
    } else if (match.group(6) != null) {
      spans.addAll(
          _parseInlineInner(match.group(6)!, base.merge(italic: true)));
    } else if (match.group(7) != null) {
      spans.add(base.merge(link: match.group(8)).withText(match.group(7)!));
    } else if (match.group(9) != null) {
      spans.addAll(_parseInlineInner(
          match.group(10)!, base.merge(color: match.group(9))));
    } else if (match.group(11) != null) {
      final scale = (double.tryParse(match.group(11)!) ?? 1).clamp(0.5, 3.0);
      spans.addAll(_parseInlineInner(
          match.group(12)!, base.merge(sizeScale: scale)));
    }
    index = match.end;
  }
  if (index < text.length) {
    spans.add(base.withText(text.substring(index)));
  }
  return spans;
}

/// Plain text with inline markers removed (for estimates/search).
String plainInline(String text, bool syntax) =>
    parseInline(text, syntax).map((s) => s.text).join();
