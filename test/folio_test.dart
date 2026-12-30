import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folio/file_import.dart';
import 'package:folio/main.dart';
import 'package:folio/models.dart';
import 'package:folio/page_render.dart';
import 'package:folio/about.dart';
import 'package:folio/pdf_editor.dart';
import 'package:folio/settings.dart';
import 'package:folio/tour.dart';
import 'package:folio/writing.dart';
import 'package:folio/text_utils.dart';
import 'package:folio/tools.dart';
import 'package:folio/ui_strings.dart';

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
  group('1.3 strings', () {
    test('EN/ML key parity and no empty Malayalam', () {
      expect(FolioStrings.malayalam.keys.toSet(),
          FolioStrings.english.keys.toSet());
      for (final e in FolioStrings.malayalam.entries) {
        expect(e.value.trim(), isNotEmpty, reason: e.key);
      }
      const ml = FolioStrings('ml');
      expect(ml.exportPrintablePdf, contains('PDF'));
      expect(ml.renderingPage(2, 9), contains('2'));
      expect(ml.renderingPage(2, 9), contains('9'));
      expect(ml.aboutDeveloper, isNotEmpty);
    });
  });


  group('1.3.5 pagination and filenames', () {
    test('safeFileBase keeps Malayalam, strips illegal chars', () {
      expect(safeFileBase('അമ്മപ്പൂർ ഒരു മായാ പ്രപഞ്ചം'),
          'അമ്മപ്പൂർ ഒരു മായാ പ്രപഞ്ചം');
      expect(safeFileBase(''), 'Untitled');
      expect(safeFileBase('  '), 'Untitled');
      expect(safeFileBase('a/b:c*d?e'), 'a b c d e');
      expect(safeFileBase('...'), 'Untitled');
    });

    testWidgets('long Malayalam text paginates above footer zone',
        (tester) async {
      final doc = FolioDoc.blank('long')
        ..cover = false
        ..body = List.filled(
                220,
                'മഞ്ഞു മൂടിയ മലനിരകൾക്കിടയിൽ സൂര്യൻ പതുക്കെ ഉയർന്നു. '
                'ദൂരെ ഒരു ചെറിയ വീടിന്റെ ജനാലയിൽ വെളിച്ചം തെളിഞ്ഞു.')
            .join(' ');
      final pages = paginateMeasured(doc);
      expect(pages.length, greaterThan(3));
      final bounds = pageContentBounds(doc);
      expect(bounds.bottom, lessThan(doc.pageHeight - doc.margin));
      // Every page's blocks fit the reserved content zone, and no
      // words are lost or duplicated by line splitting.
      final rejoined = pages
          .expand((page) => page)
          .map((b) => b.text)
          .join(' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
      expect(rejoined, wordCount(doc.body));
      // Continuation chunks exist for the split paragraph.
      expect(
          pages.expand((page) => page).any((b) => b.continued), isTrue);
    });

    test('changing language strings exist in both languages', () {
      expect(const FolioStrings('en').changingLanguage,
          'Changing language');
      expect(const FolioStrings('ml').changingLanguage, 'ഭാഷ മാറ്റുന്നു');
      expect(const FolioStrings('ml').qualityName(300), isNotEmpty);
    });
  });


  group('1.4 writing engine', () {
    test('find case and whole word', () {
      expect(findMatches('Cat cat scatter', 'cat').length, 3);
      expect(findMatches('Cat cat scatter', 'cat', caseSensitive: true).length, 2);
      expect(findMatches('Cat cat scatter', 'cat', wholeWord: true).length, 2);
      expect(findMatches('മലയാളം ഭാഷ മലയാളം', 'മലയാളം').length, 2);
      expect(findMatches('abc', '').length, 0);
    });

    test('replace one, all, all except', () {
      const text = 'a a a';
      final matches = findMatches(text, 'a');
      expect(applyFindOp(text, matches, FindOp.replace, 'b', only: 1).text,
          'a b a');
      final all = applyFindOp(text, matches, FindOp.replace, 'b');
      expect(all.text, 'b b b');
      expect(all.applied, 3);
      final except =
          applyFindOp(text, matches, FindOp.replace, 'b', skip: {0, 2});
      expect(except.text, 'a b a');
      expect(except.applied, 1);
      expect(except.skipped, 2);
    });

    test('remove and add before/after', () {
      const text = 'one two one';
      final matches = findMatches(text, 'one');
      expect(applyFindOp(text, matches, FindOp.remove, '').text, ' two ');
      expect(applyFindOp(text, matches, FindOp.addBefore, 'X').text,
          'Xone two Xone');
      expect(applyFindOp(text, matches, FindOp.addAfter, 'X', skip: {1}).text,
          'oneX two one');
    });

    test('wrap and unwrap selection', () {
      final wrapped = wrapSelection('hello world', 6, 11, '**', '**');
      expect(wrapped.text, 'hello **world**');
      expect(wrapped.start, 8);
      final unwrapped =
          wrapSelection(wrapped.text, wrapped.start, wrapped.end, '**', '**');
      expect(unwrapped.text, 'hello world');
      final inserted = wrapSelection('hi ', 3, 3, '++', '++',
          placeholder: 'word');
      expect(inserted.text, 'hi ++word++');
    });

    test('line prefix toggle and alternatives', () {
      expect(toggleLinePrefix('Title', 0, '# ').text, '# Title');
      expect(toggleLinePrefix('# Title', 2, '# ').text, 'Title');
      expect(
          toggleLinePrefix('# Title', 2, '## ',
                  alternatives: const ['# ', '### '])
              .text,
          '## Title');
      expect(toggleLinePrefix('3. item', 0, '1. ').text, 'item');
      expect(
          toggleLinePrefix('@center Hi', 8, '@right ',
                  alternatives: const ['@left ', '@center '])
              .text,
          '@right Hi');
    });

    test('chapters rename, reorder, new page', () {
      const body = '# One\n\nFirst.\n\n# Two\n\nSecond.';
      final chapters = chaptersOf(body);
      expect(chapters.map((c) => c.title), ['One', 'Two']);
      expect(renameChapter(body, chapters[1], 'Dos'), contains('# Dos'));
      final moved = moveChapter(body, 1, -1);
      expect(chaptersOf(moved).map((c) => c.title), ['Two', 'One']);
      expect(moveChapter(body, 0, -1), body);
      final paged = setChapterNewPage(body, chapters[1], true);
      expect(paged, contains('---\n# Two'));
      expect(chaptersOf(paged)[1].newPageBefore, isTrue);
      final unpaged =
          setChapterNewPage(paged, chaptersOf(paged)[1], false);
      expect(unpaged.contains('---'), isFalse);
    });

    test('outline includes headings and chapter breaks', () {
      final outline =
          outlineEntries('# A\n\n## B\n\n***\n\n# C\n\n### D');
      expect(outline.map((e) => e.title), ['A', 'B', 'C', 'C', 'D']);
      expect(outline.map((e) => e.level), [1, 2, 0, 1, 3]);
    });

    test('chunk move, duplicate, delete, split, merge', () {
      const text = 'First para.\n\nSecond para.\n\nThird para.';
      expect(moveChunk(text, 0, 1).text,
          'Second para.\n\nFirst para.\n\nThird para.');
      expect(duplicateChunk(text, 0).text,
          'First para.\n\nFirst para.\n\nSecond para.\n\nThird para.');
      expect(deleteChunk(text, 14).text, 'First para.\n\nThird para.');
      expect(splitChunk('Hello world', 5).text, 'Hello\n\nworld');
      expect(mergeChunkWithNext(text, 0).text,
          'First para.\nSecond para.\n\nThird para.');
    });
  });

  group('1.4 markup', () {
    test('new block kinds and alignment', () {
      final blocks = parseBlocks(
          '### Small\n\n1. First\n\n2) Second\n\n===\n\n***\n\n@center Middle',
          true);
      expect(blocks[0].kind, BlockKind.heading3);
      expect(blocks[1].kind, BlockKind.numbered);
      expect(blocks[1].number, 1);
      expect(blocks[2].number, 2);
      expect(blocks[3].kind, BlockKind.sectionBreak);
      expect(blocks[4].kind, BlockKind.chapterBreak);
      expect(blocks[5].align, 'Center');
      expect(blocks[5].text, 'Middle');
    });

    test('section and chapter breaks start new pages', () {
      final doc = FolioDoc.blank('b')
        ..cover = false
        ..body = 'One\n===\nTwo\n***\nThree';
      expect(paginate(doc).length, 3);
    });

    test('inline underline strike highlight colour size nest', () {
      final spans = parseInline(
          'a ++u++ ~~s~~ ==h== {color:#0B6BCB|**blue**} {size:1.5|big}',
          true);
      expect(spans.map((s) => s.text).join(), 'a u s h blue big');
      expect(spans.any((s) => s.underline), isTrue);
      expect(spans.any((s) => s.strike), isTrue);
      expect(spans.any((s) => s.highlight), isTrue);
      final blue = spans.firstWhere((s) => s.text == 'blue');
      expect(blue.bold, isTrue);
      expect(blue.color, '#0B6BCB');
      expect(spans.firstWhere((s) => s.text == 'big').sizeScale, 1.5);
      expect(plainInline('++u++ ~~s~~', true), 'u s');
      expect(parseInline('++raw++', false).single.text, '++raw++');
    });

    test('old documents still parse the same', () {
      final blocks = parseBlocks(sampleBody, true);
      expect(blocks.first.kind, BlockKind.heading1);
      expect(blocks.any((b) => b.kind == BlockKind.pageBreak), isTrue);
      expect(plainInline('**bold** *it*', true), 'bold it');
    });
  });

  group('1.4 settings and strings', () {
    test('settings round-trip and clamps', () {
      final settings = FolioSettings(
        accentHex: '#0B6BCB',
        appFontScale: 1.15,
        autosave: false,
        defaultExport: 'txt',
        largerText: true,
        haptics: false,
      );
      final back = FolioSettings.fromMap(settings.toMap());
      expect(back.accentHex, '#0B6BCB');
      expect(back.autosave, isFalse);
      expect(back.defaultExport, 'txt');
      expect(back.haptics, isFalse);
      expect(back.textScale, closeTo(1.15 * 1.18, 0.001));
      final bad = FolioSettings.fromMap(
          {'accentHex': 'nope', 'defaultExport': 'exe', 'appFontScale': 9});
      expect(bad.accentHex, '#ED5325');
      expect(bad.defaultExport, 'pdf');
      expect(bad.appFontScale, 1.4);
    });

    test('new strings exist in Malayalam', () {
      const ml = FolioStrings('ml');
      expect(ml.findReplace, isNotEmpty);
      expect(ml.chapters, isNotEmpty);
      expect(ml.caughtUpTitle, isNotEmpty);
      expect(ml.white, isNotEmpty);
      expect(ml.tourTitle(0), isNotEmpty);
      expect(ml.doneSkipped(3, 1), contains('3'));
      expect(const FolioStrings('en').caughtUpTitle,
          "You're all caught up");
    });

    testWidgets('about page shows logo and developer', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: AboutScreen(lang: 'en', docCount: 2),
      ));
      expect(find.byType(FolioLogo), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Aby Bijo'), 120);
      expect(find.text('Aby Bijo'), findsOneWidget);
    });

    testWidgets('caught up and theme choice render', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: CaughtUpScreen(
            strings: const FolioStrings('en'), onDone: () {}),
      ));
      expect(find.text("You're all caught up"), findsOneWidget);
      await tester.pumpWidget(MaterialApp(
        home: ThemeChoiceScreen(
          strings: const FolioStrings('en'),
          mode: ThemeMode.system,
          onChanged: (_) {},
          onDone: () {},
        ),
      ));
      expect(find.text('White'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
    });
  });

  group('1.3 file import', () {
    test('text, markdown, json folio body', () {
      expect(extractImportedText('a.txt', utf8.encode(' hello ')).text,
          'hello');
      final folio = FolioDoc.blank('j')..body = 'Body text';
      expect(
          extractImportedText('x.folio.json', utf8.encode(folio.backupJson()))
              .text,
          'Body text');
      expect(importKindFor('old.doc', Uint8List(0)),
          ImportKind.docUnsupported);
      expect(importKindFor('x.exe', Uint8List.fromList([0, 1])),
          ImportKind.unsupported);
    });

    test('docx xml strip', () {
      const xml = '<w:document><w:body>'
          '<w:p><w:r><w:t>Hello &amp; welcome</w:t></w:r></w:p>'
          '<w:p><w:r><w:t>Second</w:t></w:r><w:tab/>'
          '<w:r><w:t>line</w:t></w:r></w:p>'
          '</w:body></w:document>';
      expect(docxXmlToText(xml), 'Hello & welcome\nSecond\tline');
    });

    test('docx stored and deflated zip entries', () {
      const xml = '<w:p><w:t>Stored text</w:t></w:p>';
      expect(extractDocxText(_zip({'word/document.xml': utf8.encode(xml)})),
          'Stored text');
      expect(
          extractDocxText(
              _zip({'word/document.xml': utf8.encode(xml)}, deflate: true)),
          'Stored text');
      expect(() => extractDocxText(Uint8List.fromList([1, 2, 3])),
          throwsFormatException);
    });

    test('pdf Tj/TJ extraction, plain and flate', () {
      const content = 'BT /F1 12 Tf (Hello PDF) Tj '
          '[(Malayalam) -200 (text)] TJ ET';
      final plain = _pdfWithStream(utf8.encode(content));
      expect(extractPdfText(plain), contains('Hello PDF'));
      expect(extractPdfText(plain), contains('Malayalam text'));
      final flated =
          _pdfWithStream(ZLibEncoder().convert(utf8.encode(content)));
      expect(extractPdfText(flated), contains('Hello PDF'));
      expect(extractPdfText(Uint8List.fromList(utf8.encode('%PDF junk'))),
          isEmpty);
    });
  });
}

/// Minimal ZIP writer for DOCX tests (stored or raw-deflate).
Uint8List _zip(Map<String, List<int>> entries, {bool deflate = false}) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  void u16(BytesBuilder b, int v) =>
      b.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(BytesBuilder b, int v) => b.add(
      [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);
  for (final entry in entries.entries) {
    final name = utf8.encode(entry.key);
    final data = deflate
        ? ZLibEncoder(raw: true).convert(entry.value)
        : entry.value;
    final method = deflate ? 8 : 0;
    final offset = out.length;
    u32(out, 0x04034b50);
    u16(out, 20); u16(out, 0); u16(out, method);
    u16(out, 0); u16(out, 0);
    u32(out, 0); // crc (not verified by reader)
    u32(out, data.length); u32(out, entry.value.length);
    u16(out, name.length); u16(out, 0);
    out.add(name); out.add(data);

    u32(central, 0x02014b50);
    u16(central, 20); u16(central, 20); u16(central, 0);
    u16(central, method); u16(central, 0); u16(central, 0);
    u32(central, 0);
    u32(central, data.length); u32(central, entry.value.length);
    u16(central, name.length);
    u16(central, 0); u16(central, 0); u16(central, 0); u16(central, 0);
    u32(central, 0); u32(central, offset);
    central.add(name);
  }
  final centralStart = out.length;
  out.add(central.toBytes());
  u32(out, 0x06054b50);
  u16(out, 0); u16(out, 0);
  u16(out, entries.length); u16(out, entries.length);
  u32(out, central.length); u32(out, centralStart);
  u16(out, 0);
  return out.toBytes();
}

Uint8List _pdfWithStream(List<int> stream) {
  final head = utf8.encode('%PDF-1.4\n1 0 obj\n<< /Length ${stream.length} >>\nstream\n');
  final tail = utf8.encode('\nendstream\nendobj\n%%EOF');
  return Uint8List.fromList([...head, ...stream, ...tail]);

  group('tools 1.5.0', () {
    test('page spec parsing', () {
      expect(parsePageSpec('1, 3, 5-7', 10), [0, 2, 4, 5, 6]);
      expect(parsePageSpec('0', 10), isNull);
      expect(parsePageSpec('11', 10), isNull);
      expect(parsePageSpec('7-5', 10), isNull);
      expect(parsePageSpec('', 10), isNull);
      expect(parsePageSpec('a', 10), isNull);
    });
    test('page ranges parsing', () {
      expect(parsePageRanges('1-3, 4-6', 10), [
        [0, 1, 2],
        [3, 4, 5]
      ]);
      expect(parsePageRanges('1-30', 10), isNull);
    });
    test('tool catalogue categories', () {
      expect(folioTools.length, 9);
      for (final t in folioTools) {
        expect(folioToolCategories, contains(t.category));
      }
    });
    test('settings tools defaults round-trip', () {
      final back = FolioSettings.fromMap(FolioSettings().toMap());
      expect(back.frequentThreshold, 3);
      expect(back.toolQuality, 'balanced');
      expect(back.eggsFound, isEmpty);
    });
  });
}
