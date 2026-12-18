import 'dart:convert';

class FolioTheme {
  final String name;
  final String bg;
  final String ink;
  final String accent;
  final String font;
  const FolioTheme(this.name, this.bg, this.ink, this.accent, this.font);
}

/// Exact palettes from reference/Folio.html.
const folioThemes = <FolioTheme>[
  FolioTheme('Editorial', '#f9f4e9', '#22231f', '#df5024', 'Lora'),
  FolioTheme('Midnight', '#1c293a', '#f6f2e6', '#ebad64', 'Lora'),
  FolioTheme('Botanical', '#e4eddf', '#203c34', '#548466', 'DM'),
  FolioTheme('Modern', '#f2effc', '#28243a', '#8052cf', 'DM'),
];

/// Page sizes in PostScript points, from the reference.
const pageSizes = <String, List<double>>{
  'A4': [595, 842],
  'A5': [420, 595],
  'Letter': [612, 792],
  'Legal': [612, 1008],
  'Book': [432, 648],
  'Phone': [360, 640],
};

const sampleBody = '''# The art of slowing down

There is a little time between the last light in the windows across the valley and the first call of a bird. I used to sleep through it. Now I put the kettle on and wait.

On the table, a pencil rolls the length of an open book. The house is old enough to lean a little towards the river.

> What we notice changes with the time we give it.

## A morning ritual

I started with ten minutes. No music, no list, just a chair facing east and a small notebook for things that caught my attention.

- The shadow of the railing on the wall
- A pair of mynas trading places
- The smell of rain on warm stone
---
# മലമുകളിലെ പുലരി

മഞ്ഞു മൂടിയ മലനിരകൾക്കിടയിൽ സൂര്യൻ പതുക്കെ ഉയർന്നു. ദൂരെ ഒരു ചെറിയ വീടിന്റെ ജനാലയിൽ വെളിച്ചം തെളിഞ്ഞു.

കാറ്റിൽ ഇലകൾ അനങ്ങുന്ന ശബ്ദം കേൾക്കാം. ഞാൻ ഒരു കപ്പ് ചായയുമായി വരാന്തയിൽ ഇരുന്നു.

> നിശ്ശബ്ദതയ്ക്കും ഒരു സംഗീതമുണ്ട്.

## A note from the hills

By the time I finished my tea, the mist had lifted. The road was visible again, winding between the trees.''';

class FolioDoc {
  String id;
  int updatedAt;
  String title;
  String author;
  String sub;
  String body;
  int theme;
  String bg;
  String ink;
  String accent;
  String font; // Lora | DM
  String heading; // Match body | Lora | DM
  String ml; // Serif | Sans
  double size;
  double leading;
  double gap;
  String align; // Left | Center | Right
  double scale;
  double margin;
  String format;
  String orientation; // Portrait | Landscape
  bool cover;
  String art; // Mountains | Plain | PhotoFull | PhotoLower
  String photo; // data URL (data:image/...;base64,...) or ''
  double photoScale;
  double photoX; // -1..1 focal offset
  double photoY;
  double photoCropL; // 0..0.45 fractions trimmed from each edge
  double photoCropT;
  double photoCropR;
  double photoCropB;
  double photoOverlay; // 0..0.8 darkness over photo for legibility
  bool favourite;
  String folder;
  bool trashed;
  double titleSize;
  String position; // Left | Center | Right
  String header;
  String footer;
  bool numbers;
  int start;
  bool rule;
  bool syntax;
  double footSize;

  FolioDoc({
    required this.id,
    this.updatedAt = 0,
    this.title = 'Untitled',
    this.author = '',
    this.sub = '',
    this.body = '',
    this.theme = 0,
    this.bg = '#f9f4e9',
    this.ink = '#22231f',
    this.accent = '#df5024',
    this.font = 'Lora',
    this.heading = 'Match body',
    this.ml = 'Serif',
    this.size = 12,
    this.leading = 1.6,
    this.gap = 8,
    this.align = 'Left',
    this.scale = 2,
    this.margin = 54,
    this.format = 'A4',
    this.orientation = 'Portrait',
    this.cover = true,
    this.art = 'Mountains',
    this.photo = '',
    this.photoScale = 1,
    this.photoX = 0,
    this.photoY = 0,
    this.photoCropL = 0,
    this.photoCropT = 0,
    this.photoCropR = 0,
    this.photoCropB = 0,
    this.photoOverlay = 0.25,
    this.favourite = false,
    this.folder = '',
    this.trashed = false,
    this.titleSize = 72,
    this.position = 'Left',
    this.header = '{title}',
    this.footer = '{author}',
    this.numbers = true,
    this.start = 1,
    this.rule = true,
    this.syntax = true,
    this.footSize = 9,
  });

  factory FolioDoc.sample(String id) => FolioDoc(
        id: id,
        title: 'The Quiet Hours',
        author: 'Evelyn Hart',
        sub: 'NOTES ON STILLNESS',
        body: sampleBody,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );

  factory FolioDoc.blank(String id) => FolioDoc(
        id: id,
        title: 'Untitled',
        cover: false,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );

  double get pageWidth {
    final s = pageSizes[format] ?? pageSizes['A4']!;
    return orientation == 'Landscape' ? s[1] : s[0];
  }

  double get pageHeight {
    final s = pageSizes[format] ?? pageSizes['A4']!;
    return orientation == 'Landscape' ? s[0] : s[1];
  }

  String get bodyFontFamily =>
      font.startsWith('custom:') ? font.substring(7) : font;
  bool get hasPhoto => photo.startsWith('data:image');
  String get headingFontFamily =>
      heading == 'Match body'
          ? bodyFontFamily
          : heading.startsWith('custom:')
              ? heading.substring(7)
              : heading;
  String get malayalamFamily => ml == 'Sans' ? 'Mala' : 'Mali';

  void applyTheme(int index) {
    theme = index;
    final t = folioThemes[index];
    bg = t.bg;
    ink = t.ink;
    accent = t.accent;
    font = t.font;
  }

  /// Document map in the reference .folio.json `doc` shape (no id).
  Map<String, dynamic> toDocMap() => {
        'title': title,
        'author': author,
        'sub': sub,
        'body': body,
        'theme': theme,
        'bg': bg,
        'ink': ink,
        'accent': accent,
        'font': font,
        'heading': heading,
        'ml': ml,
        'size': size,
        'leading': leading,
        'gap': gap,
        'align': align,
        'scale': scale,
        'margin': margin,
        'format': format,
        'orientation': orientation,
        'cover': cover,
        'art': art,
        'photo': photo,
        'photoScale': photoScale,
        'photoX': photoX,
        'photoY': photoY,
        'photoCropL': photoCropL,
        'photoCropT': photoCropT,
        'photoCropR': photoCropR,
        'photoCropB': photoCropB,
        'photoOverlay': photoOverlay,
        'favourite': favourite,
        'folder': folder,
        'trashed': trashed,
        'titleSize': titleSize,
        'position': position,
        'header': header,
        'footer': footer,
        'numbers': numbers,
        'start': start,
        'rule': rule,
        'syntax': syntax,
        'footSize': footSize,
      };

  Map<String, dynamic> toJson() =>
      {'id': id, 'updatedAt': updatedAt, ...toDocMap()};

  /// Tolerant mapping: missing/wrong-typed keys fall back to defaults,
  /// matching the reference `base` object.
  factory FolioDoc.fromDocMap(String id, Map<String, dynamic> m,
      {int updatedAt = 0}) {
    String s(String k, String d) => m[k] is String ? m[k] as String : d;
    double n(String k, double d) =>
        m[k] is num ? (m[k] as num).toDouble() : d;
    bool b(String k, bool d) => m[k] is bool ? m[k] as bool : d;
    final doc = FolioDoc(
      id: id,
      updatedAt: updatedAt,
      title: s('title', 'Untitled'),
      author: s('author', ''),
      sub: s('sub', ''),
      body: s('body', ''),
      theme: m['theme'] is num ? (m['theme'] as num).toInt() : 0,
      bg: s('bg', '#f9f4e9'),
      ink: s('ink', '#22231f'),
      accent: s('accent', '#df5024'),
      font: s('font', 'Lora'),
      heading: s('heading', 'Match body'),
      ml: s('ml', 'Serif'),
      size: n('size', 12).clamp(8, 32),
      leading: n('leading', 1.6).clamp(1.2, 2.4),
      gap: n('gap', 8).clamp(0, 28),
      align: s('align', 'Left'),
      scale: n('scale', 2).clamp(1.1, 3),
      margin: n('margin', 54).clamp(32, 90),
      format: pageSizes.containsKey(m['format']) ? m['format'] as String : 'A4',
      orientation: s('orientation', 'Portrait'),
      cover: b('cover', true),
      art: s('art', 'Mountains'),
      photo: s('photo', ''),
      photoScale: n('photoScale', 1).clamp(0.5, 3),
      photoX: n('photoX', 0).clamp(-1, 1),
      photoY: n('photoY', 0).clamp(-1, 1),
      photoCropL: n('photoCropL', 0).clamp(0, 0.45),
      photoCropT: n('photoCropT', 0).clamp(0, 0.45),
      photoCropR: n('photoCropR', 0).clamp(0, 0.45),
      photoCropB: n('photoCropB', 0).clamp(0, 0.45),
      photoOverlay: n('photoOverlay', 0.25).clamp(0, 0.8),
      favourite: b('favourite', false),
      folder: s('folder', ''),
      trashed: b('trashed', false),
      titleSize: n('titleSize', 72).clamp(24, 110),
      position: s('position', 'Left'),
      header: s('header', '{title}'),
      footer: s('footer', '{author}'),
      numbers: b('numbers', true),
      start: m['start'] is num ? (m['start'] as num).toInt().clamp(1, 100) : 1,
      rule: b('rule', true),
      syntax: b('syntax', true),
      footSize: n('footSize', 9).clamp(7, 14),
    );
    if (doc.theme < 0 || doc.theme >= folioThemes.length) doc.theme = 0;
    if (doc.font != 'Lora' &&
        doc.font != 'DM' &&
        !doc.font.startsWith('custom:')) {
      doc.font = 'Lora';
    }
    if (!['Match body', 'Lora', 'DM'].contains(doc.heading) &&
        !doc.heading.startsWith('custom:')) {
      doc.heading = 'Match body';
    }
    if (doc.art == 'Photo') {
      doc.art = doc.hasPhoto ? 'PhotoFull' : 'Mountains';
    }
    if (!['Mountains', 'Plain', 'PhotoFull', 'PhotoLower']
        .contains(doc.art)) {
      doc.art = 'Mountains';
    }
    return doc;
  }

  factory FolioDoc.fromJson(Map<String, dynamic> m) => FolioDoc.fromDocMap(
        m['id'] is String ? m['id'] as String : 'doc',
        m,
        updatedAt: m['updatedAt'] is num ? (m['updatedAt'] as num).toInt() : 0,
      );

  FolioDoc duplicate(String newId) {
    final copy = FolioDoc.fromDocMap(newId, toDocMap(),
        updatedAt: DateTime.now().millisecondsSinceEpoch);
    copy.title = '$title copy';
    copy.trashed = false;
    return copy;
  }

  String backupJson({List<dynamic> fonts = const []}) =>
      jsonEncode({'folio': 1, 'doc': toDocMap(), 'fonts': fonts});

  /// Custom fonts embedded in a backup: [{key, name, data(base64)}].
  static List<Map<String, dynamic>> backupFonts(String text) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map && decoded['fonts'] is List) {
        return [
          for (final f in decoded['fonts'] as List)
            if (f is Map) Map<String, dynamic>.from(f),
        ];
      }
    } catch (_) {}
    return [];
  }

  /// Parse a .folio.json backup. Throws FormatException if invalid.
  static FolioDoc fromBackup(String text, String newId) {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Folio backup');
    }
    if (decoded['folio'] != 1 || decoded['doc'] is! Map) {
      throw const FormatException('Invalid Folio backup');
    }
    final docMap = Map<String, dynamic>.from(decoded['doc'] as Map);
    return FolioDoc.fromDocMap(newId, docMap,
        updatedAt: DateTime.now().millisecondsSinceEpoch);
  }
}
