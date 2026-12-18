import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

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
            style: _style(size,
                    heading: heading,
                    bold: bold || span.bold,
                    italic: span.italic)
                .copyWith(
              height: lineHeight ?? doc.leading,
              color: span.link != null
                  ? docColor(doc.accent)
                  : docColor(doc.ink),
              decoration:
                  span.link != null ? TextDecoration.underline : null,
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
    final pages = paginate(doc);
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
    final bottomLimit = h - doc.margin - 30;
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

  double _paintBlock(
      Canvas canvas, Block block, double left, double y, double textWidth) {
    final heading =
        block.kind == BlockKind.heading1 || block.kind == BlockKind.heading2;
    final size = blockFontSize(doc, block);
    switch (block.kind) {
      case BlockKind.quote:
        final height = _paintText(
            canvas, block.text, Offset(left + 14, y + 6), textWidth - 14,
            size: size);
        canvas.drawRect(
            Rect.fromLTWH(left * scale, (y + 6) * scale, 2.5 * scale,
                height * scale),
            Paint()..color = docColor(doc.accent));
        return y + 6 + height + doc.gap + 6;
      case BlockKind.bullet:
        _paintText(canvas, '•', Offset(left, y), 18,
            size: size, align: TextAlign.left);
        final height = _paintText(
            canvas, block.text, Offset(left + 18, y), textWidth - 18,
            size: size);
        return y + height + doc.gap;
      case BlockKind.heading1:
      case BlockKind.heading2:
        final height = _paintText(
            canvas, block.text, Offset(left, y + doc.gap + 8), textWidth,
            size: size, heading: heading);
        return y + doc.gap + 8 + height + doc.gap + 4;
      default:
        final height =
            _paintText(canvas, block.text, Offset(left, y), textWidth,
                size: size);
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
