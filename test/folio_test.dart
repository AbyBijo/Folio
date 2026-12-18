import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folio/main.dart';
import 'package:folio/models.dart';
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
}
