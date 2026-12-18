import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folio/main.dart';
import 'package:folio/models.dart';
import 'package:folio/page_render.dart';
import 'package:folio/pdf_editor.dart';
import 'package:folio/text_utils.dart';

void main() {
  group('model', () {
    test('JSON round-trip preserves fields', () {
      final doc = FolioDoc.sample('a1');
      final back = FolioDoc.fromJson(
          jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>);
      expect(back.title, 'The Quiet Hours');
      expect(back.body, doc.body);
      expect(back.bg, '#f9f4e9');
      expect(back.format, 'A4');
    });

    test('.folio.json backup round-trip', () {
      final doc = FolioDoc.sample('a2');
      final restored = FolioDoc.fromBackup(doc.backupJson(), 'b2');
      expect(restored.id, 'b2');
      expect(restored.author, 'Evelyn Hart');
      expect(restored.body, contains('മലമുകളിലെ'));
    });

    test('invalid backup throws', () {
      expect(() => FolioDoc.fromBackup('{"folio":2}', 'x'),
          throwsFormatException);
    });

    test('missing keys fall back to reference defaults', () {
      final doc = FolioDoc.fromDocMap('x', {'title': 'Only title'});
      expect(doc.size, 12);
      expect(doc.leading, 1.6);
      expect(doc.margin, 54);
      expect(doc.header, '{title}');
    });

    test('themes match reference palettes', () {
      expect(folioThemes[0].name, 'Editorial');
      expect(folioThemes[0].accent, '#df5024');
      expect(folioThemes[1].bg, '#1c293a');
      expect(folioThemes[3].font, 'DM');
    });

    test('page sizes in points', () {
      expect(pageSizes['A4'], [595, 842]);
      expect(pageSizes['Phone'], [360, 640]);
    });
  });

  group('text utils', () {
    test('UTF-16 LE BOM decode', () {
      final text = 'Hi മലയാളം';
      final bytes = <int>[0xFF, 0xFE];
      for (final unit in text.codeUnits) {
        bytes.add(unit & 0xFF);
        bytes.add(unit >> 8);
      }
      expect(decodeTextBytes(bytes), text);
    });

    test('UTF-16 BE BOM decode', () {
      final bytes = <int>[0xFE, 0xFF, 0x00, 0x48, 0x00, 0x69];
      expect(decodeTextBytes(bytes), 'Hi');
    });

    test('UTF-8 BOM decode', () {
      expect(decodeTextBytes([0xEF, 0xBB, 0xBF, ...utf8.encode('abc')]),
          'abc');
    });

    test('word count and Malayalam detection', () {
      expect(wordCount('one two  three'), 3);
      expect(wordCount('  '), 0);
      expect(containsMalayalam('മലയാളം'), isTrue);
      expect(containsMalayalam('English'), isFalse);
    });

    test('markdown blocks and pagination', () {
      final blocks = parseBlocks('# Title\n\n> Quote\n\n- item\n---\nend', true);
      expect(blocks[0].kind, BlockKind.heading1);
      expect(blocks[1].kind, BlockKind.quote);
      expect(blocks[2].kind, BlockKind.bullet);
      expect(blocks[3].kind, BlockKind.pageBreak);
      final doc = FolioDoc.blank('p')..body = 'hello\n---\nworld';
      expect(paginate(doc).length, 2);
    });

    test('contrast ratio black on white is 21', () {
      expect(contrastRatio('#000000', '#ffffff'), closeTo(21, 0.1));
    });

    test('template substitution', () {
      final doc = FolioDoc.sample('t');
      expect(substituteTemplate('{title} {page}/{pages}', doc, 2, 5),
          'The Quiet Hours 2/5');
    });

    test('hex parse', () {
      expect(parseHexColor('#ED5325'), 0xFFED5325);
      expect(parseHexColor('nope'), isNull);
    });
  });

  testWidgets('logo renders', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: FolioLogo(size: 40)),
    ));
    expect(find.byType(FolioLogo), findsOneWidget);
  });

  test('sample contains Malayalam fixture text', () {
    expect(sampleBody, contains('മഞ്ഞു മൂടിയ'));
    expect(Uint8List.fromList(utf8.encode(sampleBody)).length,
        greaterThan(500));
  });

  group('phase 2', () {
    test('cover photo fields round-trip and clamp', () {
      final doc = FolioDoc.blank('c1')
        ..art = 'PhotoLower'
        ..photo = 'data:image/jpeg;base64,AAAA'
        ..photoScale = 9
        ..photoX = 0.5
        ..photoCropL = 0.2
        ..photoOverlay = 0.4
        ..favourite = true
        ..folder = 'Poems';
      final back = FolioDoc.fromJson(
          jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>);
      expect(back.art, 'PhotoLower');
      expect(back.hasPhoto, isTrue);
      expect(back.photoScale, 3); // clamped
      expect(back.photoX, 0.5);
      expect(back.photoCropL, 0.2);
      expect(back.favourite, isTrue);
      expect(back.folder, 'Poems');
      expect(back.trashed, isFalse);
    });

    test('old Photo art migrates', () {
      final withPhoto = FolioDoc.fromDocMap(
          'x', {'art': 'Photo', 'photo': 'data:image/png;base64,AA=='});
      expect(withPhoto.art, 'PhotoFull');
      final noPhoto = FolioDoc.fromDocMap('y', {'art': 'Photo'});
      expect(noPhoto.art, 'Mountains');
    });

    test('inline bold italic link parsing', () {
      final spans =
          parseInline('a **bold** *it* [site](https://example.com) end', true);
      expect(spans.map((s) => s.text).join(), 'a bold it site end');
      expect(spans[1].bold, isTrue);
      expect(spans[3].italic, isTrue);
      expect(spans[5].link, 'https://example.com');
      expect(parseInline('**raw**', false).single.text, '**raw**');
      expect(plainInline('**bold**', true), 'bold');
    });

    test('backup fonts payload round-trip', () {
      final doc = FolioDoc.blank('f1');
      final json = doc.backupJson(fonts: [
        {'key': 'K', 'name': 'My Font', 'data': 'AAAA'}
      ]);
      final fonts = FolioDoc.backupFonts(json);
      expect(fonts.single['name'], 'My Font');
      expect(FolioDoc.backupFonts('not json'), isEmpty);
    });

    test('photo data url mime', () {
      expect(photoDataUrl('a.png', Uint8List.fromList([1])),
          startsWith('data:image/png;base64,'));
      expect(photoDataUrl('a.jpg', Uint8List.fromList([1])),
          startsWith('data:image/jpeg;base64,'));
    });

    test('custom font family resolution', () {
      final doc = FolioDoc.blank('cf')..font = 'custom:FolioCustom-X';
      expect(doc.bodyFontFamily, 'FolioCustom-X');
      final back = FolioDoc.fromJson(
          jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>);
      expect(back.font, 'custom:FolioCustom-X');
    });
  });

  group('phase 3 pdf editor', () {
    test('page move and rotate are pure and bounded', () {
      final pages = [PdfPageRef(0), PdfPageRef(1), PdfPageRef(2)];
      expect(PdfPageOps.move(pages, 0, 2).map((p) => p.source), [1, 2, 0]);
      expect(PdfPageOps.move(pages, 9, 0).map((p) => p.source), [0, 1, 2]);
      expect(PdfPageOps.rotate(270), 0);
      expect(PdfPageOps.rotate(0), 90);
    });

    test('stroke JSON round-trip clamps coordinates', () {
      final stroke = PdfStroke(
          [const Offset(0.1, 0.2), const Offset(1.4, -0.2)],
          0xFFED5325, 0.006, false);
      final back = PdfStroke.fromJson(
          jsonDecode(jsonEncode(stroke.toJson())))!;
      expect(back.points.length, 2);
      expect(back.points[1].dx, 1);
      expect(back.points[1].dy, 0);
      expect(back.highlight, isFalse);
      expect(PdfStroke.fromJson({'p': []}), isNull);
      expect(PdfStroke.fromJson('nope'), isNull);
    });
  });
}
