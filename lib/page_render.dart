import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide InlineSpan;

import 'models.dart';
import 'text_utils.dart';

Color docColor(String hex) => Color(parseHexColor(hex) ?? 0xFF22231F);

/// Decode the cover photo data URL, or null.
Future<ui.Image?> decodePhoto(FolioDoc doc) async {
  if (!doc.hasPhoto) return null;
  try {
    final comma = doc.photo.indexOf(',');
    final bytes = base64Decode(doc.photo.substring(comma + 1));
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  } catch (_) {
    return null;
  }
}

String photoDataUrl(String name, Uint8List bytes) {
  final lower = name.toLowerCase();
  final mime = lower.endsWith('.png')
      ? 'image/png'
      : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
  return 'data:$mime;base64,${base64Encode(bytes)}';
}


/// Shared page geometry: where body text may live. The footer zone
/// (rule + footer text + margin) is reserved, so no line can ever
/// sit on or below the footer divider.
({double top, double bottom}) pageContentBounds(FolioDoc doc) {
  final textWidth = doc.pageWidth - doc.margin * 2;
  var top = doc.margin;
  final header = substituteTemplate(doc.header, doc, doc.start, doc.start);
  if (header.isNotEmpty) {
    top += _measureText(doc, header, textWidth, doc.footSize);
    if (doc.rule) top += 13;
  }
  final hasFooter = doc.footer.isNotEmpty || doc.numbers || doc.rule;
  var bottom = doc.pageHeight - doc.margin;
  if (hasFooter) {
    final footerY = doc.pageHeight - doc.margin - doc.footSize * doc.leading;
    bottom = (doc.rule ? footerY - 8 : footerY) - 10;
  }
  return (top: top, bottom: bottom);
}

TextStyle _docStyle(FolioDoc doc, double size,
    {bool heading = false, bool bold = false, bool italic = false}) {
  return TextStyle(
    fontFamily: heading ? doc.headingFontFamily : doc.bodyFontFamily,
    fontFamilyFallback: [doc.malayalamFamily],
    fontSize: size,
    height: doc.leading,
    fontWeight: bold || heading ? FontWeight.w700 : FontWeight.w400,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
  );
}

TextDecoration? _decoration(InlineSpan span) {
  final parts = <TextDecoration>[
    if (span.underline || span.link != null) TextDecoration.underline,
    if (span.strike) TextDecoration.lineThrough,
  ];
  if (parts.isEmpty) return null;
  return TextDecoration.combine(parts);
}

/// Real rendered height (points) of [text] at [width], measured with
/// the document fonts and Malayalam fallback — same engine as paint.
double _measureText(FolioDoc doc, String text, double width, double size,
    {bool heading = false}) {
  final painter = TextPainter(
    text: TextSpan(children: [
      for (final span in parseInline(text, doc.syntax))
        TextSpan(
          text: span.text,
          style: _docStyle(doc, size * span.sizeScale,
                  heading: heading, bold: span.bold, italic: span.italic)
              .copyWith(decoration: _decoration(span)),
        ),
    ]),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);
  final height = painter.height;
  painter.dispose();
  return height;
}

double _blockTextWidth(FolioDoc doc, Block block) {
  final textWidth = doc.pageWidth - doc.margin * 2;
  return switch (block.kind) {
    BlockKind.quote => textWidth - 14,
    BlockKind.bullet => textWidth - 18,
    BlockKind.numbered => textWidth - 24,
    _ => textWidth,
  };
}

/// Height a (possibly split) chunk occupies, including its spacing.
/// Gap is charged only after the final chunk of a block.
double _chunkHeight(FolioDoc doc, Block block,
    {required bool isFirst, required bool isLast}) {
  if (block.kind == BlockKind.divider) return 13 + doc.gap;
  if (block.kind == BlockKind.sectionBreak) return 30;
  if (block.kind == BlockKind.chapterBreak) return 44;
  final heading = block.kind == BlockKind.heading1 ||
      block.kind == BlockKind.heading2 ||
      block.kind == BlockKind.heading3;
  var height = _measureText(doc, block.text, _blockTextWidth(doc, block),
      blockFontSize(doc, block),
      heading: heading);
  if (block.kind == BlockKind.quote) {
    height += (isFirst ? 6 : 0) + (isLast ? doc.gap + 6 : 0);
  } else if (heading) {
    height += (isFirst ? doc.gap + 8 : 0) + (isLast ? doc.gap + 4 : 0);
  } else {
    height += isLast ? doc.gap : 0;
  }
  return height;
}

int? _paginateCacheKey;
List<List<Block>>? _paginateCache;

/// Measured pagination: blocks are laid out with TextPainter and long
/// blocks split by lines, so every line fits fully above the footer
/// divider. Used by preview, printable PDF and searchable PDF alike.
/// Cached — repainting a page never re-measures the document.
List<List<Block>> paginateMeasured(FolioDoc doc) {
  // Hash, not a joined string: joining copies the whole body on
  // every rebuild, which is exactly what a 33-page book cannot afford.
  final key = Object.hashAll([
    doc.body, doc.syntax, doc.size, doc.leading, doc.gap, doc.scale,
    doc.margin, doc.format, doc.orientation, doc.font, doc.heading,
    doc.ml, doc.align, doc.header, doc.footer, doc.rule, doc.numbers,
    doc.footSize, doc.title, doc.author, doc.start,
  ]);
  if (key == _paginateCacheKey && _paginateCache != null) {
    return _paginateCache!;
  }
  final bounds = pageContentBounds(doc);
  final capacity = bounds.bottom - bounds.top;
  final pages = <List<Block>>[];
  var current = <Block>[];
  var used = 0.0;

  void newPage() {
    pages.add(current);
    current = <Block>[];
    used = 0;
  }

  for (final block in parseBlocks(doc.body, doc.syntax)) {
    if (isBreakKind(block.kind)) {
      newPage();
      if (block.kind != BlockKind.pageBreak) {
        // Section/chapter breaks open the new page with an ornament.
        current.add(block);
        used += _chunkHeight(doc, block, isFirst: true, isLast: true);
      }
      continue;
    }
    var remaining = block.text;
    var isFirst = true;
    while (true) {
      final whole = block.copyWith(text: remaining, continued: !isFirst);
      final wholeHeight =
          _chunkHeight(doc, whole, isFirst: isFirst, isLast: true);
      if (used + wholeHeight <= capacity || remaining.trim().isEmpty) {
        current.add(whole);
        used += wholeHeight;
        break;
      }
      // Split by words: largest prefix whose lines fit the space left.
      final available = capacity - used;
      final words =
          remaining.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      var lo = 0;
      var hi = words.length;
      while (lo < hi) {
        final mid = (lo + hi + 1) ~/ 2;
        final chunk = block.copyWith(
            text: words.sublist(0, mid).join(' '), continued: !isFirst);
        if (_chunkHeight(doc, chunk, isFirst: isFirst, isLast: false) <=
            available) {
          lo = mid;
        } else {
          hi = mid - 1;
        }
      }
      if (lo == 0) {
        if (current.isNotEmpty) {
          newPage();
          continue;
        }
        // A single line taller than a whole page: place it anyway
        // (unavoidable with extreme font settings), never loop.
        current.add(whole);
        used += wholeHeight;
        break;
      }
      final chunk = block.copyWith(
          text: words.sublist(0, lo).join(' '), continued: !isFirst);
      current.add(chunk);
      remaining = words.sublist(lo).join(' ');
      isFirst = false;
      newPage();
    }
  }
  pages.add(current);
  _paginateCacheKey = key;
  _paginateCache = pages;
  return pages;
}

/// Paints one document page exactly as previewed and exported.
/// Coordinates are document points; [scale] maps points to canvas pixels.
/// Flutter's text engine shapes Malayalam correctly here — this is the
/// fix for the crossed-boxes PDF bug: export renders these pages.
class FolioPagePainter extends CustomPainter {
  final FolioDoc doc;
  final int page; // 0-based, cover included
  final int totalPages;
  final double scale;
  final ui.Image? photo;

  const FolioPagePainter({
    required this.doc,
    required this.page,
    required this.totalPages,
    required this.scale,
    this.photo,
  });

  TextStyle _style(double size,
      {bool heading = false, bool bold = false, bool italic = false}) {
    return TextStyle(
      fontFamily: heading ? doc.headingFontFamily : doc.bodyFontFamily,
      fontFamilyFallback: [doc.malayalamFamily],
      fontSize: size * scale,
      height: doc.leading,
      color: docColor(doc.ink),
      fontWeight: bold || heading ? FontWeight.w700 : FontWeight.w400,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    );
  }

  TextAlign get _align => switch (doc.align) {
        'Center' => TextAlign.center,
        'Right' => TextAlign.right,
        _ => TextAlign.left,
      };

  /// Lay out and paint rich text; returns painted height in points.
  double _paintText(
    Canvas canvas,
    String text,
    Offset origin,
    double maxWidth, {
    required double size,
    bool heading = false,
    bool bold = false,
    TextAlign? align,
    double? lineHeight,
  }) {
    final spans = parseInline(text, doc.syntax);
    final painter = TextPainter(
      text: TextSpan(children: [
        for (final span in spans)
          TextSpan(
            text: span.text,
            style: _style(size * span.sizeScale,
                    heading: heading,
                    bold: bold || span.bold,
                    italic: span.italic)
                .copyWith(
              height: lineHeight ?? doc.leading,
              color: span.color != null
                  ? docColor(span.color!)
                  : span.link != null
                      ? docColor(doc.accent)
                      : docColor(doc.ink),
              decoration: _decoration(span),
              backgroundColor: span.highlight
                  ? const Color(0xFFFFF59D).withValues(alpha: 0.85)
                  : null,
            ),
          ),
      ]),
      textAlign: align ?? _align,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth * scale);
    painter.paint(canvas, origin * scale);
    final height = painter.height / scale;
    painter.dispose();
    return height;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = doc.pageWidth;
    final h = doc.pageHeight;
    canvas.drawRect(
        Offset.zero & Size(w * scale, h * scale),
        Paint()..color = docColor(doc.bg));
    if (doc.cover && page == 0) {
      _paintCover(canvas, w, h);
    } else {
      _paintBody(canvas, w, h);
    }
  }

  void _paintPhoto(Canvas canvas, Rect dest) {
    final image = photo;
    if (image == null) return;
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    // Crop fractions trim the source, then cover-fit with scale/offset.
    var src = Rect.fromLTRB(
      iw * doc.photoCropL,
      ih * doc.photoCropT,
      iw * (1 - doc.photoCropR),
      ih * (1 - doc.photoCropB),
    );
    if (src.width <= 0 || src.height <= 0) src = Rect.fromLTWH(0, 0, iw, ih);
    final destRatio = dest.width / dest.height;
    var cropW = src.width;
    var cropH = src.height;
    if (src.width / src.height > destRatio) {
      cropW = src.height * destRatio;
    } else {
      cropH = src.width / destRatio;
    }
    cropW /= doc.photoScale;
    cropH /= doc.photoScale;
    final maxX = src.width - cropW;
    final maxY = src.height - cropH;
    final left = src.left + maxX * (0.5 + doc.photoX * 0.5);
    final top = src.top + maxY * (0.5 + doc.photoY * 0.5);
    final source = Rect.fromLTWH(left, top, cropW, cropH);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(dest.left * scale, dest.top * scale,
        dest.right * scale, dest.bottom * scale));
    canvas.drawImageRect(
      image,
      source,
      Rect.fromLTRB(dest.left * scale, dest.top * scale, dest.right * scale,
          dest.bottom * scale),
      Paint()..filterQuality = FilterQuality.high,
    );
    if (doc.photoOverlay > 0) {
      canvas.drawRect(
        Rect.fromLTRB(dest.left * scale, dest.top * scale,
            dest.right * scale, dest.bottom * scale),
        Paint()..color = Colors.black.withValues(alpha: doc.photoOverlay),
      );
    }
    canvas.restore();
  }

  void _paintCover(Canvas canvas, double w, double h) {
    final isPhoto = doc.art == 'PhotoFull' || doc.art == 'PhotoLower';
    if (isPhoto && photo != null) {
      if (doc.art == 'PhotoFull') {
        _paintPhoto(canvas, Rect.fromLTWH(0, 0, w, h));
      } else {
        _paintPhoto(canvas, Rect.fromLTWH(0, h * 0.52, w, h * 0.48));
      }
    }
    final align = switch (doc.position) {
      'Center' => TextAlign.center,
      'Right' => TextAlign.right,
      _ => TextAlign.left,
    };
    final margin = w * 0.1;
    final textWidth = w - margin * 2;
    var y = h * 0.1;
    if (doc.sub.isNotEmpty) {
      y += _paintText(canvas, doc.sub, Offset(margin, y), textWidth,
              size: 13, bold: true, align: align) +
          14;
    }
    final ruleX = switch (doc.position) {
      'Center' => w / 2 - 24,
      'Right' => w - margin - 48,
      _ => margin,
    };
    canvas.drawRect(
        Rect.fromLTWH(ruleX * scale, y * scale, 48 * scale, 3 * scale),
        Paint()..color = docColor(doc.accent));
    y += 25;
    y += _paintText(canvas, doc.title, Offset(margin, y), textWidth,
            size: doc.titleSize, heading: true, align: align, lineHeight: 1.21) +
        18;
    if (doc.author.isNotEmpty) {
      _paintText(canvas, doc.author, Offset(margin, y), textWidth,
          size: 19, align: align);
    }
    if (doc.art == 'Mountains') {
      paintMountains(
        canvas,
        Rect.fromLTWH(margin * scale, h * 0.58 * scale,
            w * 0.8 * scale, h * 0.34 * scale),
        docColor(doc.ink),
        docColor(doc.accent),
      );
    }
  }

  void _paintBody(Canvas canvas, double w, double h) {
    final pages = paginateMeasured(doc);
    final index = doc.cover ? page - 1 : page;
    final blocks =
        index >= 0 && index < pages.length ? pages[index] : const <Block>[];
    final pageNumber = doc.start + index;
    final header = substituteTemplate(doc.header, doc, pageNumber, totalPages);
    final footer = substituteTemplate(doc.footer, doc, pageNumber, totalPages);
    final left = doc.margin;
    final textWidth = w - doc.margin * 2;
    var y = doc.margin;
    if (header.isNotEmpty) {
      y += _paintText(canvas, header, Offset(left, y), textWidth,
          size: doc.footSize, align: TextAlign.left);
    }
    if (doc.rule && header.isNotEmpty) {
      y += 6;
      canvas.drawRect(
          Rect.fromLTWH(left * scale, y * scale, textWidth * scale, scale),
          Paint()..color = docColor(doc.accent));
      y += 7;
    }
    final bottomLimit = pageContentBounds(doc).bottom;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, w * scale, bottomLimit * scale));
    for (final block in blocks) {
      y = _paintBlock(canvas, block, left, y, textWidth);
      if (y > bottomLimit) break;
    }
    canvas.restore();
    var fy = h - doc.margin - doc.footSize * doc.leading;
    if (doc.rule) {
      canvas.drawRect(
          Rect.fromLTWH(left * scale, (fy - 8) * scale, textWidth * scale,
              scale),
          Paint()..color = docColor(doc.accent));
    }
    _paintText(canvas, footer, Offset(left, fy), textWidth - 40,
        size: doc.footSize, align: TextAlign.left);
    if (doc.numbers) {
      _paintText(canvas, '$pageNumber', Offset(left + textWidth - 40, fy), 40,
          size: doc.footSize, align: TextAlign.right);
    }
  }

  TextAlign _blockAlign(Block block) => switch (block.align) {
        'Center' => TextAlign.center,
        'Right' => TextAlign.right,
        'Left' => TextAlign.left,
        _ => _align,
      };

  double _paintBlock(
      Canvas canvas, Block block, double left, double y, double textWidth) {
    final heading = block.kind == BlockKind.heading1 ||
        block.kind == BlockKind.heading2 ||
        block.kind == BlockKind.heading3;
    final size = blockFontSize(doc, block);
    final align = _blockAlign(block);
    switch (block.kind) {
      case BlockKind.sectionBreak:
        _paintText(canvas, '·  ·  ·', Offset(left, y + 4), textWidth,
            size: size, align: TextAlign.center);
        return y + 30;
      case BlockKind.chapterBreak:
        canvas.drawRect(
            Rect.fromLTWH((left + textWidth / 2 - 24) * scale,
                (y + 14) * scale, 48 * scale, 3 * scale),
            Paint()..color = docColor(doc.accent));
        return y + 44;
      case BlockKind.divider:
        canvas.drawRect(
            Rect.fromLTWH(left * scale, (y + 6) * scale, textWidth * scale,
                scale),
            Paint()..color = docColor(doc.accent).withValues(alpha: 0.6));
        return y + 13 + doc.gap;
      case BlockKind.quote:
        final topPad = block.continued ? 0.0 : 6.0;
        final height = _paintText(
            canvas, block.text, Offset(left + 14, y + topPad), textWidth - 14,
            size: size, align: align);
        canvas.drawRect(
            Rect.fromLTWH(left * scale, (y + topPad) * scale, 2.5 * scale,
                height * scale),
            Paint()..color = docColor(doc.accent));
        return y + topPad + height + (block.continued ? 0 : doc.gap + 6);
      case BlockKind.bullet:
        if (!block.continued) {
          _paintText(canvas, '•', Offset(left, y), 18,
              size: size, align: TextAlign.left);
        }
        final height = _paintText(
            canvas, block.text, Offset(left + 18, y), textWidth - 18,
            size: size, align: align);
        return y + height + doc.gap;
      case BlockKind.numbered:
        if (!block.continued) {
          _paintText(canvas, '${block.number ?? 1}.', Offset(left, y), 24,
              size: size, align: TextAlign.left);
        }
        final height = _paintText(
            canvas, block.text, Offset(left + 24, y), textWidth - 24,
            size: size, align: align);
        return y + height + doc.gap;
      case BlockKind.heading1:
      case BlockKind.heading2:
      case BlockKind.heading3:
        final topPad = block.continued ? 0.0 : doc.gap + 8;
        final height = _paintText(
            canvas, block.text, Offset(left, y + topPad), textWidth,
            size: size, heading: heading, align: align);
        return y + topPad + height + doc.gap + 4;
      default:
        final height = _paintText(canvas, block.text, Offset(left, y),
            textWidth,
            size: size, align: align);
        return y + height + doc.gap;
    }
  }

  @override
  bool shouldRepaint(covariant FolioPagePainter old) =>
      old.doc != doc ||
      old.page != page ||
      old.scale != scale ||
      old.photo != photo ||
      old.totalPages != totalPages;
}

/// Layered mountains, orange sun and birds (shared preview/export).
void paintMountains(Canvas canvas, Rect rect, Color ink, Color accent) {
  canvas.save();
  canvas.translate(rect.left, rect.top);
  final size = rect.size;
  canvas.drawCircle(Offset(size.width * 0.72, size.height * 0.38),
      size.width * 0.09, Paint()..color = accent);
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
    canvas.drawPath(path, Paint()..color = ink.withValues(alpha: alphas[i]));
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
    canvas.drawPath(
        Path()
          ..moveTo(bx - w, by)
          ..lineTo(bx, by - w * 0.55)
          ..lineTo(bx + w, by),
        birdPaint);
  }
  canvas.restore();
}

/// Render one page to PNG bytes at [pixelScale]x document points.
Future<Uint8List> renderPagePng(
    FolioDoc doc, int page, int totalPages, ui.Image? photo,
    {double pixelScale = 2.0}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  FolioPagePainter(
          doc: doc,
          page: page,
          totalPages: totalPages,
          scale: pixelScale,
          photo: photo)
      .paint(canvas, Size(doc.pageWidth * pixelScale, doc.pageHeight * pixelScale));
  final picture = recorder.endRecording();
  final image = await picture.toImage(
      (doc.pageWidth * pixelScale).round(),
      (doc.pageHeight * pixelScale).round());
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw StateError('Page ${page + 1} could not be rendered');
    }
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}
