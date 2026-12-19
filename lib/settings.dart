import 'package:flutter/material.dart';

/// Persisted app settings (1.4.0). Stored as one map in the store
/// meta file under `settings`; every field here is wired to real
/// behaviour — no decorative toggles.
class FolioSettings {
  // Appearance
  String accentHex;
  double appFontScale; // 0.9 | 1 | 1.15 | 1.3
  bool reduceBlur;
  // Writing
  String defaultTemplate; // '' = none, else a saved template name
  bool autosave;
  double autosaveSeconds; // 0.5 | 2 | 5
  bool focusDefault;
  bool typewriterDefault;
  bool markdownDefault;
  // Export
  String defaultExport; // pdf | pdfSearchable | print | txt | backup
  String defaultFormat; // pageSizes key for new documents
  double defaultMargin; // pt, for new documents
  String filenamePattern; // {title} / {date} tokens
  // Accessibility
  bool largerText;
  bool highContrast;
  bool reduceMotion;
  bool reduceTransparency;
  bool largeTouchTargets;
  bool haptics;

  FolioSettings({
    this.accentHex = '#ED5325',
    this.appFontScale = 1,
    this.reduceBlur = false,
    this.defaultTemplate = '',
    this.autosave = true,
    this.autosaveSeconds = 0.5,
    this.focusDefault = false,
    this.typewriterDefault = false,
    this.markdownDefault = true,
    this.defaultExport = 'pdf',
    this.defaultFormat = 'A4',
    this.defaultMargin = 54,
    this.filenamePattern = '{title}',
    this.largerText = false,
    this.highContrast = false,
    this.reduceMotion = false,
    this.reduceTransparency = false,
    this.largeTouchTargets = false,
    this.haptics = true,
  });

  Color get accentColor {
    final hex = accentHex.replaceAll('#', '');
    final value = int.tryParse(hex, radix: 16);
    return value == null ? const Color(0xFFED5325) : Color(0xFF000000 | value);
  }

  /// Combined UI text scale from the font-size choice and the
  /// accessibility larger-text switch.
  double get textScale => appFontScale * (largerText ? 1.18 : 1);

  Map<String, dynamic> toMap() => {
        'accentHex': accentHex,
        'appFontScale': appFontScale,
        'reduceBlur': reduceBlur,
        'defaultTemplate': defaultTemplate,
        'autosave': autosave,
        'autosaveSeconds': autosaveSeconds,
        'focusDefault': focusDefault,
        'typewriterDefault': typewriterDefault,
        'markdownDefault': markdownDefault,
        'defaultExport': defaultExport,
        'defaultFormat': defaultFormat,
        'defaultMargin': defaultMargin,
        'filenamePattern': filenamePattern,
        'largerText': largerText,
        'highContrast': highContrast,
        'reduceMotion': reduceMotion,
        'reduceTransparency': reduceTransparency,
        'largeTouchTargets': largeTouchTargets,
        'haptics': haptics,
      };

  factory FolioSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) return FolioSettings();
    String s(String k, String d) => m[k] is String ? m[k] as String : d;
    bool b(String k, bool d) => m[k] is bool ? m[k] as bool : d;
    double n(String k, double d) =>
        m[k] is num ? (m[k] as num).toDouble() : d;
    final out = FolioSettings(
      accentHex: s('accentHex', '#ED5325'),
      appFontScale: n('appFontScale', 1).clamp(0.85, 1.4),
      reduceBlur: b('reduceBlur', false),
      defaultTemplate: s('defaultTemplate', ''),
      autosave: b('autosave', true),
      autosaveSeconds: n('autosaveSeconds', 0.5).clamp(0.3, 10),
      focusDefault: b('focusDefault', false),
      typewriterDefault: b('typewriterDefault', false),
      markdownDefault: b('markdownDefault', true),
      defaultExport: s('defaultExport', 'pdf'),
      defaultFormat: s('defaultFormat', 'A4'),
      defaultMargin: n('defaultMargin', 54).clamp(32, 90),
      filenamePattern: s('filenamePattern', '{title}'),
      largerText: b('largerText', false),
      highContrast: b('highContrast', false),
      reduceMotion: b('reduceMotion', false),
      reduceTransparency: b('reduceTransparency', false),
      largeTouchTargets: b('largeTouchTargets', false),
      haptics: b('haptics', true),
    );
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(out.accentHex)) {
      out.accentHex = '#ED5325';
    }
    if (!['pdf', 'pdfSearchable', 'print', 'txt', 'backup']
        .contains(out.defaultExport)) {
      out.defaultExport = 'pdf';
    }
    if (out.filenamePattern.trim().isEmpty) {
      out.filenamePattern = '{title}';
    }
    return out;
  }

  FolioSettings copy() => FolioSettings.fromMap(toMap());
}

/// Accent choices offered in Settings (Folio orange first).
const folioAccentChoices = <String>[
  '#ED5325',
  '#8052CF',
  '#1D7A5F',
  '#0B6BCB',
  '#C2185B',
  '#8A6D00',
  '#37474F',
];

/// Process-wide current settings, loaded at startup and replaced
/// whenever Settings changes a value. Lets glass surfaces, haptics
/// and motion helpers honour accessibility choices without threading
/// the object through every widget.
class FolioPrefs {
  static FolioSettings current = FolioSettings();
}
