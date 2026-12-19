import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'models.dart';
import 'page_render.dart';
import 'text_utils.dart';

PdfColor _color(String hex) {
  final argb = parseHexColor(hex) ?? 0xFF22231F;
  return PdfColor.fromInt(argb);
}

class _Fonts {
  final pw.Font body;
  final pw.Font bodyBold;
  final pw.Font heading;
  final pw.Font malayalam;
  final pw.Font malayalamBold;
  const _Fonts(
      this.body, this.bodyBold, this.heading, this.malayalam, this.malayalamBold);
}

Future<pw.Font> _loadFont(String asset) async {
  final data = await rootBundle.load(asset);
  return pw.Font.ttf(data);
}

Future<_Fonts> _loadFonts(FolioDoc doc) async {
  final bodyAsset = doc.font == 'DM'
      ? 'assets/fonts/DMSans-Regular.ttf'
      : 'assets/fonts/Lora-Regular.ttf';
  final bodyBoldAsset = doc.font == 'DM'
      ? 'assets/fonts/DMSans-Bold.ttf'
      : 'assets/fonts/Lora-Bold.ttf';
  final headingFamily = doc.headingFontFamily;
  final headingAsset = headingFamily == 'DM'
      ? 'assets/fonts/DMSans-Bold.ttf'
      : 'assets/fonts/Lora-Bold.ttf';
  final mlAsset = doc.ml == 'Sans'
      ? 'assets/fonts/NotoSansMalayalam-Regular.ttf'
      : 'assets/fonts/NotoSerifMalayalam-Regular.ttf';
  final mlBoldAsset = doc.ml == 'Sans'
      ? 'assets/fonts/NotoSansMalayalam-Bold.ttf'
      : 'assets/fonts/NotoSerifMalayalam-Bold.ttf';
  return _Fonts(
    await _loadFont(bodyAsset),
    await _loadFont(bodyBoldAsset),
    await _loadFont(headingAsset),
    await _loadFont(mlAsset),
    await _loadFont(mlBoldAsset),
  );
}

/// Split text into Malayalam / non-Malayalam runs so each run uses a font
/// that actually contains its glyphs (the pdf package does no fallback).
List<pw.TextSpan> _spans(String text, pw.TextStyle base, _Fonts fonts,
    {bool bold = false}) {
  final spans = <pw.TextSpan>[];
  final buffer = StringBuffer();
  bool? bufferIsMl;
  void flush() {
    if (buffer.isEmpty) return;
    final isMl = bufferIsMl ?? false;
    spans.add(pw.TextSpan(
      text: buffer.toString(),
      style: base.copyWith(
        font: isMl
            ? (bold ? fonts.malayalamBold : fonts.malayalam)
            : base.font,
      ),
    ));
    buffer.clear();
  }

  for (final rune in text.runes) {
    final isMl = rune >= 0x0D00 && rune <= 0x0D7F;
    if (bufferIsMl != null && isMl != bufferIsMl) flush();
    bufferIsMl = isMl;
    buffer.writeCharCode(rune);
  }
  flush();
  if (spans.isEmpty) spans.add(pw.TextSpan(text: '', style: base));
  return spans;
}

pw.TextAlign _align(String align) {
  switch (align) {
    case 'Center':
      return pw.TextAlign.center;
    case 'Right':
      return pw.TextAlign.right;
    default:
      return pw.TextAlign.left;
  }
}

List<pw.TextSpan> _richSpans(
    FolioDoc doc, String text, pw.TextStyle base, _Fonts fonts,
    {bool bold = false}) {
  final out = <pw.TextSpan>[];
  for (final span in parseInline(text, doc.syntax)) {
    out.addAll(_spans(
      span.text,
      base.copyWith(
        font: (bold || span.bold) ? fonts.bodyBold : base.font,
        fontSize: (base.fontSize ?? doc.size) * span.sizeScale,
        fontStyle: span.italic ? pw.FontStyle.italic : pw.FontStyle.normal,
        color: span.color != null
            ? _color(span.color!)
            : span.link != null
                ? _color(doc.accent)
                : base.color,
        // The pdf package takes one decoration; underline wins over
        // strikethrough when both are set (exact-look PDF shows both).
        decoration: (span.underline || span.link != null)
            ? pw.TextDecoration.underline
            : span.strike
                ? pw.TextDecoration.lineThrough
                : null,
        background: span.highlight
            ? pw.BoxDecoration(color: const PdfColor.fromInt(0xFFFFF59D))
            : null,
      ),
      fonts,
      bold: bold || span.bold,
    ));
  }
  return out;
}

pw.Widget _blockWidget(FolioDoc doc, Block block, _Fonts fonts) {
  final ink = _color(doc.ink);
  final accent = _color(doc.accent);
  final size = blockFontSize(doc, block);
  final isHeading = block.kind == BlockKind.heading1 ||
      block.kind == BlockKind.heading2 ||
      block.kind == BlockKind.heading3;
  final style = pw.TextStyle(
    font: isHeading ? fonts.heading : fonts.body,
    fontSize: size,
    color: ink,
    lineSpacing: size * (doc.leading - 1),
  );
  final text = pw.RichText(
    text: pw.TextSpan(
        children: _richSpans(doc, block.text, style, fonts, bold: isHeading)),
    textAlign: _align(block.align ?? doc.align),
  );
  switch (block.kind) {
    case BlockKind.sectionBreak:
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 4, bottom: 12),
        child: pw.Text('·  ·  ·',
            textAlign: pw.TextAlign.center,
            style: style.copyWith(color: accent)),
      );
    case BlockKind.chapterBreak:
      return pw.Center(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(top: 14, bottom: 27),
          width: 48,
          height: 3,
          color: accent,
        ),
      );
    case BlockKind.divider:
      return pw.Container(
        margin: pw.EdgeInsets.only(top: 6, bottom: 7 + doc.gap),
        height: 0.7,
        color: accent,
      );
    case BlockKind.quote:
      return pw.Container(
        margin: pw.EdgeInsets.only(
            bottom: block.continued ? 0 : doc.gap + 6,
            top: block.continued ? 0 : 6),
        padding: const pw.EdgeInsets.only(left: 14),
        decoration: pw.BoxDecoration(
          border: pw.Border(left: pw.BorderSide(color: accent, width: 2.5)),
        ),
        child: text,
      );
    case BlockKind.bullet:
      return pw.Padding(
        padding: pw.EdgeInsets.only(bottom: doc.gap),
        child: block.continued
            ? pw.Padding(padding: const pw.EdgeInsets.only(left: 18), child: text)
            : pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(width: 18, child: pw.Text('•', style: style.copyWith(color: accent))),
                  pw.Expanded(child: text),
                ],
              ),
      );
    case BlockKind.numbered:
      return pw.Padding(
        padding: pw.EdgeInsets.only(bottom: doc.gap),
        child: block.continued
            ? pw.Padding(padding: const pw.EdgeInsets.only(left: 24), child: text)
            : pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 24,
                    child: pw.Text('${block.number ?? 1}.',
                        style: style.copyWith(color: accent)),
                  ),
                  pw.Expanded(child: text),
                ],
              ),
      );
    case BlockKind.heading1:
    case BlockKind.heading2:
    case BlockKind.heading3:
      return pw.Padding(
        padding: pw.EdgeInsets.only(
            top: block.continued ? 0 : doc.gap + 8, bottom: doc.gap + 4),
        child: text,
      );
    default:
      return pw.Padding(
        padding: pw.EdgeInsets.only(bottom: doc.gap),
        child: text,
      );
  }
}

/// Layered mountains, orange sun and birds, drawn as PDF vector paths.
pw.Widget _mountains(FolioDoc doc, double width, double height) {
  final ink = _color(doc.ink);
  final accent = _color(doc.accent);
  return pw.CustomPaint(
    size: PdfPoint(width, height),
    painter: (canvas, size) {
      // Sun.
      canvas
        ..setFillColor(accent)
        ..drawEllipse(size.x * 0.72, size.y * 0.62, size.x * 0.09,
            size.x * 0.09)
        ..fillPath();
      // Three mountain layers (back to front, increasing opacity via
      // mixing toward ink is approximated with solid ink at the front).
      final layers = <List<double>>[
        [0.0, 0.30, 0.22, 0.62, 0.45, 0.38, 0.68, 0.66, 1.0, 0.34],
        [0.0, 0.18, 0.30, 0.52, 0.55, 0.26, 0.80, 0.55, 1.0, 0.22],
        [0.0, 0.05, 0.35, 0.40, 0.62, 0.14, 0.85, 0.42, 1.0, 0.08],
      ];
      final colors = <PdfColor>[
        PdfColor(ink.red, ink.green, ink.blue, 0.25),
        PdfColor(ink.red, ink.green, ink.blue, 0.55),
        ink,
      ];
      for (var i = 0; i < layers.length; i++) {
        final pts = layers[i];
        canvas.setFillColor(colors[i]);
        canvas.moveTo(0, 0);
        for (var j = 0; j < pts.length; j += 2) {
          canvas.lineTo(pts[j] * size.x, pts[j + 1] * size.y);
        }
        canvas
          ..lineTo(size.x, 0)
          ..closePath()
          ..fillPath();
      }
      // Birds: two small arcs approximated by short strokes.
      canvas
        ..setStrokeColor(ink)
        ..setLineWidth(1.6);
      for (final bird in [
        [0.24, 0.82],
        [0.36, 0.88],
        [0.55, 0.80],
      ]) {
        final bx = bird[0] * size.x;
        final by = bird[1] * size.y;
        final w = size.x * 0.035;
        canvas
          ..moveTo(bx - w, by)
          ..lineTo(bx, by + w * 0.55)
          ..lineTo(bx + w, by)
          ..strokePath();
      }
    },
  );
}

pw.Widget _coverPage(FolioDoc doc, _Fonts fonts) {
  final ink = _color(doc.ink);
  final accent = _color(doc.accent);
  final align = _align(doc.position);
  final cross = doc.position == 'Center'
      ? pw.CrossAxisAlignment.center
      : doc.position == 'Right'
          ? pw.CrossAxisAlignment.end
          : pw.CrossAxisAlignment.start;
  final titleStyle = pw.TextStyle(
    font: fonts.heading,
    fontSize: doc.titleSize,
    color: ink,
    lineSpacing: doc.titleSize * 0.21,
  );
  final coverBody = pw.Container(
    padding: pw.EdgeInsets.all(doc.pageWidth * 0.1),
    child: pw.Column(
      crossAxisAlignment: cross,
      children: [
        if (doc.sub.isNotEmpty)
          pw.RichText(
            text: pw.TextSpan(
                children: _spans(
                    doc.sub,
                    pw.TextStyle(
                        font: fonts.bodyBold, fontSize: 13, color: ink),
                    fonts,
                    bold: true)),
            textAlign: align,
          ),
        pw.SizedBox(height: 14),
        pw.Container(width: 48, height: 3, color: accent),
        pw.SizedBox(height: 22),
        pw.RichText(
          text: pw.TextSpan(
              children: _spans(doc.title, titleStyle, fonts, bold: true)),
          textAlign: align,
        ),
        pw.SizedBox(height: 18),
        if (doc.author.isNotEmpty)
          pw.RichText(
            text: pw.TextSpan(
                children: _spans(
                    doc.author,
                    pw.TextStyle(
                        font: fonts.body, fontSize: 19, color: ink),
                    fonts)),
            textAlign: align,
          ),
        pw.Spacer(),
        if (doc.art == 'Mountains')
          _mountains(
              doc, doc.pageWidth * 0.8, doc.pageHeight * 0.34),
      ],
    ),
  );
  // Searchable path: photo is a simple full/lower image (exact crop,
  // scale and overlay are honoured by the default exact-look export).
  pw.Widget? photoWidget;
  if ((doc.art == 'PhotoFull' || doc.art == 'PhotoLower') && doc.hasPhoto) {
    try {
      final bytes = base64Decode(doc.photo.substring(doc.photo.indexOf(',') + 1));
      final image = pw.MemoryImage(bytes);
      photoWidget = doc.art == 'PhotoFull'
          ? pw.Image(image,
              width: doc.pageWidth,
              height: doc.pageHeight,
              fit: pw.BoxFit.cover)
          : pw.Positioned(
              left: 0,
              bottom: 0,
              child: pw.Image(image,
                  width: doc.pageWidth,
                  height: doc.pageHeight * 0.48,
                  fit: pw.BoxFit.cover));
    } catch (_) {
      photoWidget = null;
    }
  }
  return pw.Container(
    color: _color(doc.bg),
    child: pw.Stack(children: [
      if (photoWidget != null) photoWidget,
      coverBody,
    ]),
  );
}

/// Build a searchable PDF with embedded fonts. Malayalam runs use the
/// bundled Noto Malayalam fonts; see docs/parity.md for shaping limits
/// of the pdf package (no complex-script shaping engine).
/// [onProgress] reports (pagesDone, totalPages) as pages are added.
Future<Uint8List> buildPdf(FolioDoc doc,
    {void Function(int done, int total)? onProgress}) async {
  final fonts = await _loadFonts(doc);
  final pdf = pw.Document(
    title: doc.title,
    author: doc.author,
    creator: 'Folio PDF Studio',
  );
  final format = PdfPageFormat(doc.pageWidth, doc.pageHeight);
  final pages = paginateMeasured(doc);
  final totalPages = pages.length + (doc.cover ? 1 : 0);

  var done = 0;
  onProgress?.call(0, totalPages);
  if (doc.cover) {
    pdf.addPage(pw.Page(
      pageFormat: format,
      margin: pw.EdgeInsets.zero,
      build: (context) => _coverPage(doc, fonts),
    ));
    onProgress?.call(++done, totalPages);
    await Future<void>.delayed(Duration.zero);
  }

  for (var i = 0; i < pages.length; i++) {
    final pageNumber = doc.start + i;
    pdf.addPage(pw.Page(
      pageFormat: format,
      margin: pw.EdgeInsets.zero,
      build: (context) {
        final headerText =
            substituteTemplate(doc.header, doc, pageNumber, totalPages);
        final footerText =
            substituteTemplate(doc.footer, doc, pageNumber, totalPages);
        final small = pw.TextStyle(
            font: fonts.body, fontSize: doc.footSize, color: _color(doc.ink));
        return pw.Container(
          color: _color(doc.bg),
          padding: pw.EdgeInsets.all(doc.margin),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (headerText.isNotEmpty)
                pw.RichText(
                  text: pw.TextSpan(
                      children: _spans(headerText, small, fonts)),
                ),
              if (doc.rule && headerText.isNotEmpty)
                pw.Container(
                  margin: const pw.EdgeInsets.symmetric(vertical: 6),
                  height: 0.7,
                  color: _color(doc.accent),
                ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    for (final block in pages[i])
                      _blockWidget(doc, block, fonts),
                  ],
                ),
              ),
              if (doc.rule)
                pw.Container(
                  margin: const pw.EdgeInsets.symmetric(vertical: 6),
                  height: 0.7,
                  color: _color(doc.accent),
                ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.RichText(
                    text: pw.TextSpan(
                        children: _spans(footerText, small, fonts)),
                  ),
                  if (doc.numbers)
                    pw.Text('$pageNumber', style: small),
                ],
              ),
            ],
          ),
        );
      },
    ));
    onProgress?.call(++done, totalPages);
    await Future<void>.delayed(Duration.zero);
  }
  return pdf.save();
}

/// Default export: each page rendered by Flutter's text engine, so
/// Malayalam shaping matches the preview exactly (fixes crossed boxes).
/// Pages are images inside the PDF; use [buildPdf] for searchable text.
/// [onProgress] reports (pagesRendered, totalPages) after each page,
/// so the UI can show "Rendering page X of Y" for large documents.
Future<Uint8List> buildExactPdf(FolioDoc doc,
    {void Function(int done, int total)? onProgress, int dpi = 200}) async {
  // Render scale from export quality; capped so a page bitmap stays
  // within phone memory (pages render one at a time).
  final pixelScale = (dpi / 72).clamp(1.0, 400 / 72);
  final photo = await decodePhoto(doc);
  final pages = paginateMeasured(doc);
  final totalPages = pages.length + (doc.cover ? 1 : 0);
  final pdf = pw.Document(
    title: doc.title,
    author: doc.author,
    creator: 'Folio PDF Studio',
  );
  final format = PdfPageFormat(doc.pageWidth, doc.pageHeight);
  try {
    onProgress?.call(0, totalPages);
    for (var page = 0; page < totalPages; page++) {
      final png = await renderPagePng(doc, page, totalPages, photo,
          pixelScale: pixelScale);
      final image = pw.MemoryImage(png);
      pdf.addPage(pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (context) => pw.Image(image,
            width: doc.pageWidth, height: doc.pageHeight, fit: pw.BoxFit.fill),
      ));
      onProgress?.call(page + 1, totalPages);
      // Yield so the progress dialog keeps animating between pages.
      await Future<void>.delayed(Duration.zero);
    }
    return await pdf.save();
  } finally {
    photo?.dispose();
  }
}
