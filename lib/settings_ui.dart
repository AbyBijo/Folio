import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'about.dart';
import 'glass.dart';
import 'main.dart' show FolioLogo;
import 'models.dart';
import 'settings.dart';
import 'store.dart';
import 'text_utils.dart';
import 'tools.dart';
import 'ui_strings.dart';

/// Settings, rebuilt for 1.5.0: a calm menu of groups, each group
/// its own page, Settings search, live summaries, plain
/// descriptions, changed-from-default dots and resets. The old
/// Utility group is dissolved: storage/backup items live in
/// Storage & Backup; replay tour/onboarding live in About only.
class SettingsScreen extends StatefulWidget {
  final DocStore store;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onAppearance;
  final String lang;
  final ValueChanged<String> onLang;
  final int docCount;
  final ValueChanged<FolioSettings> onSettingsChanged;
  final VoidCallback onReplayTour;
  final VoidCallback onReplayOnboarding;
  final bool embedded;
  const SettingsScreen({
    super.key,
    required this.store,
    required this.mode,
    required this.onAppearance,
    required this.lang,
    required this.onLang,
    required this.docCount,
    required this.onSettingsChanged,
    required this.onReplayTour,
    required this.onReplayOnboarding,
    this.embedded = false,
  });
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late ThemeMode _mode;
  late String _lang;
  List<Map<String, dynamic>> _fonts = [];
  List<Map<String, dynamic>> _templates = [];
  int _exportDpi = 200;
  int _storageBytes = 0;
  int _projectCount = 0;
  int _trashCount = 0;
  int _lastBackupAt = 0;
  String _query = '';
  FolioSettings _settings = FolioPrefs.current.copy();

  FolioStrings get strings => FolioStrings(_lang);
  FolioSettings get _defaults => FolioSettings();

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _lang = widget.lang;
    _load();
  }

  @override
  void didUpdateWidget(SettingsScreen old) {
    super.didUpdateWidget(old);
    _mode = widget.mode;
    _lang = widget.lang;
  }

  Future<void> _load() async {
    final fonts = await widget.store.customFonts();
    final templates = await widget.store.templates();
    final meta = await widget.store.readMeta();
    final storage = await widget.store.storageBytes();
    final docs = await widget.store.loadAll();
    if (!mounted) return;
    setState(() {
      _fonts = fonts;
      _templates = templates;
      _storageBytes = storage;
      _projectCount = docs.where((d) => !d.trashed).length;
      _trashCount = docs.where((d) => d.trashed).length;
      _lastBackupAt = (meta['lastBackupAt'] as num?)?.toInt() ?? 0;
      final dpi = (meta['exportDpi'] as num?)?.toInt() ?? 200;
      _exportDpi = [150, 200, 300, 400].contains(dpi) ? dpi : 200;
    });
  }

  void _update(void Function(FolioSettings) change) {
    setState(() => change(_settings));
    folioHaptic();
    widget.onSettingsChanged(_settings.copy());
  }

  Future<void> _setExportDpi(int dpi) async {
    setState(() => _exportDpi = dpi);
    final meta = await widget.store.readMeta();
    meta['exportDpi'] = dpi;
    await widget.store.writeMeta(meta);
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // ---- shared building blocks ------------------------------------------

  Widget _dot(bool changed) => changed
      ? Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(left: 8),
          decoration: BoxDecoration(
            color: FolioPrefs.current.accentColor,
            shape: BoxShape.circle,
          ),
        )
      : const SizedBox.shrink();

  Widget _switch(String title, String? description, bool value,
      bool changed, ValueChanged<bool> onChanged) {
    return Semantics(
      label: changed ? '$title · ${strings.changedFromDefault}' : title,
      child: SwitchListTile(
        title: Row(children: [Expanded(child: Text(title)), _dot(changed)]),
        subtitle: description == null ? null : Text(description),
        value: value,
        onChanged: (v) {
          folioHaptic();
          onChanged(v);
        },
      ),
    );
  }

  Widget _chips<T>(String title, List<(T, String)> options, T selected,
      bool changed, ValueChanged<T> onChanged) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Expanded(child: Text(title)), _dot(changed)]),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in options)
                Pressable(
                  scale: 0.94,
                  child: ChoiceChip(
                    label: Text(option.$2),
                    selected: selected == option.$1,
                    onSelected: (_) => onChanged(option.$1),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _capsule<T>({
    required List<(T, String)> options,
    required T selected,
    required ValueChanged<T> onChanged,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final index = options.indexWhere((o) => o.$1 == selected);
    final alignX = options.length <= 1
        ? 0.0
        : -1 + 2 * (index < 0 ? 0 : index) / (options.length - 1);
    return Container(
      height: 48,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFECECF0),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(alignX, 0),
            duration:
                Duration(milliseconds: folioReducedMotion(context) ? 0 : 340),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / options.length,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: dark
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFDEDDE3),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final option in options)
                Expanded(
                  child: Pressable(
                    scale: 0.95,
                    onTap: () {
                      if (option.$1 != selected) onChanged(option.$1);
                    },
                    child: Center(
                      child: Text(option.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamilyFallback: const ['Mala'],
                            fontWeight: option.$1 == selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          )),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _groupCard(List<Widget> children) {
    return Glass(radius: 26, child: Column(children: children));
  }

  Widget _dangerTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.red),
      title: Text(title, style: const TextStyle(color: Colors.red)),
      onTap: onTap,
    );
  }

  Future<void> _confirmReset(String title, VoidCallback apply) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.resetConfirmTitle),
        content: Text(strings.resetConfirmBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.reset)),
        ],
      ),
    );
    if (ok == true) {
      apply();
      widget.onSettingsChanged(_settings.copy());
      if (mounted) setState(() {});
    }
  }

  Widget _resetSectionButton(VoidCallback apply) {
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _confirmReset(strings.resetSection, apply),
          icon: const Icon(Icons.restart_alt_outlined),
          label: Text(strings.resetSection),
        ),
      ),
    );
  }

  // ---- actions ----------------------------------------------------------

  Future<void> _addFont() async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null) return;
      final name = picked['name'] as String? ?? strings.font;
      if (!RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(name)) {
        _snack(strings.chooseFontFile);
        return;
      }
      await widget.store.addCustomFont(name, picked['bytes'] as Uint8List);
      await _load();
      if (mounted) showSuccessSnack(context, strings.fontAdded);
    } catch (e) {
      _snack(strings.fontImportFailed(e));
    }
  }

  Future<void> _backupAll() async {
    try {
      final json = await widget.store.backupAllJson();
      final bytes = Uint8List.fromList(utf8.encode(json));
      const name = 'Folio-library-backup.json';
      if (!mounted) return;
      final action = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.transparent,
        sheetAnimationStyle: folioSheetAnimation,
        builder: (context) => GlassSheet(
          heading: strings.backupAll,
          scrollable: false,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.save_alt),
              title: Text(strings.saveFileNamed(name)),
              onTap: () => Navigator.pop(context, 'save'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.share_outlined),
              title: Text(strings.shareFileNamed(name)),
              onTap: () => Navigator.pop(context, 'share'),
            ),
          ],
        ),
      );
      var done = false;
      if (action == 'save') {
        final saved =
            await FolioFiles.saveFile(name, 'application/json', bytes);
        if (!mounted) return;
        if (saved == null) {
          _snack(strings.saveCancelled);
        } else {
          done = true;
          showSuccessSnack(context, strings.savedFileNamed(saved));
        }
      } else if (action == 'share') {
        final ok =
            await FolioFiles.shareFile(name, 'application/json', bytes);
        if (!ok && mounted) _snack(strings.shareFailed);
        done = ok;
      }
      if (done) {
        final meta = await widget.store.readMeta();
        meta['lastBackupAt'] = DateTime.now().millisecondsSinceEpoch;
        await widget.store.writeMeta(meta);
        _load();
      }
    } catch (e) {
      _snack(strings.exportFailed(e));
    }
  }

  Future<void> _restoreAll() async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null) return;
      final text = decodeTextBytes(picked['bytes'] as Uint8List);
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic> ||
          decoded['folioLibrary'] != 1 ||
          decoded['docs'] is! List) {
        _snack(strings.notLibraryBackup);
        return;
      }
      final count = (decoded['docs'] as List).length;
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.restoreAll),
          content: Text(strings.restoreAllBody(count)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(strings.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(strings.restore)),
          ],
        ),
      );
      if (ok != true) return;
      final restored = await widget.store.restoreAllJson(text);
      if (restored < 0) {
        _snack(strings.notLibraryBackup);
        return;
      }
      final meta = await widget.store.readMeta();
      final settings = FolioSettings.fromMap(meta['settings'] is Map
          ? Map<String, dynamic>.from(meta['settings'] as Map)
          : null);
      setState(() => _settings = settings);
      widget.onSettingsChanged(settings.copy());
      await _load();
      if (mounted) showSuccessSnack(context, strings.restoredAll(restored));
    } catch (e) {
      _snack(strings.restoreFailed(e));
    }
  }

  Future<void> _emptyTrash() async {
    final docs = await widget.store.loadAll();
    final trashed = docs.where((d) => d.trashed).toList();
    if (trashed.isEmpty || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.emptyTrashTitle),
        content: Text(strings.emptyTrashBody(trashed.length)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.emptyTrash)),
        ],
      ),
    );
    if (ok != true) return;
    for (final doc in trashed) {
      await widget.store.delete(doc);
    }
    await _load();
    if (mounted) showSuccessSnack(context, strings.trashEmptied);
  }

  // ---- group pages ------------------------------------------------------

  Widget _page(String title, List<Widget> children) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        physics: const BouncingScrollPhysics(),
        children: children,
      ),
    );
  }

  void _openGroup(String group) {
    Navigator.of(context)
        .push(folioRoute(_GroupPage(
          parent: this,
          group: group,
        )))
        .then((_) => _load());
  }

  Widget groupBody(String group) {
    final d = _defaults;
    switch (group) {
      case 'appearance':
        return _page(strings.appearance, [
          _groupCard([
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: _capsule<ThemeMode>(
                options: [
                  (ThemeMode.system, strings.system),
                  (ThemeMode.light, strings.white),
                  (ThemeMode.dark, strings.dark),
                ],
                selected: _mode,
                onChanged: (mode) {
                  setState(() => _mode = mode);
                  widget.onAppearance(mode);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.language_outlined),
              title: Text(strings.language),
              subtitle: Text(_lang == 'ml' ? 'മലയാളം' : 'English'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _capsule<String>(
                options: const [('en', 'English'), ('ml', 'മലയാളം')],
                selected: _lang,
                onChanged: (lang) {
                  setState(() => _lang = lang);
                  widget.onLang(lang);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(strings.accentColour)),
                    _dot(_settings.accentHex != d.accentHex),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    children: [
                      for (final hex in folioAccentChoices)
                        Pressable(
                          scale: 0.88,
                          onTap: () => _update((s) => s.accentHex = hex),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Color(0xFF000000 |
                                  int.parse(hex.substring(1), radix: 16)),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _settings.accentHex == hex
                                    ? FolioPrefs.current.accentColor
                                    : Colors.black26,
                                width: _settings.accentHex == hex ? 3 : 1,
                              ),
                            ),
                            child: _settings.accentHex == hex
                                ? const Icon(Icons.check,
                                    size: 18, color: Colors.white)
                                : null,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            _chips<double>(
              strings.appTextSize,
              [
                (0.9, strings.sizeSmall),
                (1.0, strings.sizeNormal),
                (1.15, strings.sizeLarge),
                (1.3, strings.sizeExtraLarge),
              ],
              _settings.appFontScale,
              _settings.appFontScale != d.appFontScale,
              (v) => _update((s) => s.appFontScale = v),
            ),
            _switch(strings.reduceBlur, null, _settings.reduceBlur,
                _settings.reduceBlur != d.reduceBlur,
                (v) => _update((s) => s.reduceBlur = v)),
            if (_settings.eggsFound.length >= 3)
              _switch(strings.midnightPaper, strings.secretThemeUnlocked,
                  _settings.midnightPaper, _settings.midnightPaper,
                  (v) => _update((s) => s.midnightPaper = v)),
          ]),
          _resetSectionButton(() {
            _settings.accentHex = d.accentHex;
            _settings.appFontScale = d.appFontScale;
            _settings.reduceBlur = d.reduceBlur;
          }),
        ]);
      case 'writing':
        return _page(strings.writing, [
          _groupCard([
            _chips<String>(
              strings.defaultTemplate,
              [
                ('', strings.none),
                for (final t in _templates)
                  (t['name'] as String? ?? '', t['name'] as String? ?? ''),
              ],
              _settings.defaultTemplate,
              _settings.defaultTemplate != d.defaultTemplate,
              (v) => _update((s) => s.defaultTemplate = v),
            ),
            _switch(strings.autosave, null, _settings.autosave,
                _settings.autosave != d.autosave,
                (v) => _update((s) => s.autosave = v)),
            _chips<double>(
              strings.autosaveInterval,
              const [(0.5, '0.5s'), (2.0, '2s'), (5.0, '5s')],
              _settings.autosaveSeconds,
              _settings.autosaveSeconds != d.autosaveSeconds,
              (v) => _update((s) => s.autosaveSeconds = v),
            ),
            _switch(strings.focusDefault, null, _settings.focusDefault,
                _settings.focusDefault != d.focusDefault,
                (v) => _update((s) => s.focusDefault = v)),
            _switch(
                strings.typewriterDefault,
                null,
                _settings.typewriterDefault,
                _settings.typewriterDefault != d.typewriterDefault,
                (v) => _update((s) => s.typewriterDefault = v)),
            _switch(strings.markdownDefault, null, _settings.markdownDefault,
                _settings.markdownDefault != d.markdownDefault,
                (v) => _update((s) => s.markdownDefault = v)),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              title: Text(strings.customFonts,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (_fonts.isEmpty)
              ListTile(
                  title: Text(strings.noCustomFonts),
                  subtitle: Text(strings.importFontHint)),
            for (final font in _fonts)
              ListTile(
                title: Text(font['name'] as String? ?? strings.font,
                    style: TextStyle(
                        fontFamily: font['key'] as String?, fontSize: 18)),
                subtitle: Text(strings.availableInDesign),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await widget.store
                        .removeCustomFont(font['key'] as String);
                    _load();
                  },
                ),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(strings.addCustomFontShort),
              onTap: _addFont,
            ),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              title: Text(strings.templates,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (_templates.isEmpty)
              ListTile(
                  title: Text(strings.noSavedTemplates),
                  subtitle: Text(strings.saveTemplateHint)),
            for (final template in _templates)
              ListTile(
                title:
                    Text(template['name'] as String? ?? strings.template),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await widget.store
                        .deleteTemplate(template['name'] as String);
                    _load();
                  },
                ),
              ),
          ]),
          _resetSectionButton(() {
            _settings.defaultTemplate = d.defaultTemplate;
            _settings.autosave = d.autosave;
            _settings.autosaveSeconds = d.autosaveSeconds;
            _settings.focusDefault = d.focusDefault;
            _settings.typewriterDefault = d.typewriterDefault;
            _settings.markdownDefault = d.markdownDefault;
          }),
        ]);
      case 'export':
        return _page(strings.export, [
          _groupCard([
            _chips<int>(
              strings.exportQuality,
              [
                for (final dpi in const [150, 200, 300, 400])
                  (dpi, '${strings.qualityName(dpi)} · $dpi DPI'),
              ],
              _exportDpi,
              _exportDpi != 200,
              _setExportDpi,
            ),
            _chips<String>(
              strings.defaultExport,
              [
                ('pdf', strings.printablePdf),
                ('pdfSearchable', strings.searchablePdf),
                ('print', strings.print),
                ('txt', strings.exportTxt),
                ('backup', strings.backUpProject),
              ],
              _settings.defaultExport,
              _settings.defaultExport != d.defaultExport,
              (v) => _update((s) => s.defaultExport = v),
            ),
            _chips<String>(
              strings.defaultPageSize,
              [
                for (final f in pageSizes.keys)
                  (f, strings.pageFormatName(f)),
              ],
              _settings.defaultFormat,
              _settings.defaultFormat != d.defaultFormat,
              (v) => _update((s) => s.defaultFormat = v),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(children: [
                Expanded(child: Text(strings.defaultMargin)),
                Text('${_settings.defaultMargin.round()} pt'),
                SizedBox(
                  width: 160,
                  child: Slider(
                    value: _settings.defaultMargin,
                    min: 32,
                    max: 90,
                    onChanged: (v) =>
                        setState(() => _settings.defaultMargin = v),
                    onChangeEnd: (v) =>
                        _update((s) => s.defaultMargin = v),
                  ),
                ),
              ]),
            ),
            _chips<String>(
              strings.filenamePattern,
              [
                ('{title}', strings.filenameTitle),
                ('{title} - Folio', strings.filenameTitleFolio),
                ('{date} {title}', strings.filenameDateTitle),
              ],
              _settings.filenamePattern,
              _settings.filenamePattern != d.filenamePattern,
              (v) => _update((s) => s.filenamePattern = v),
            ),
          ]),
          _resetSectionButton(() {
            _settings.defaultExport = d.defaultExport;
            _settings.defaultFormat = d.defaultFormat;
            _settings.defaultMargin = d.defaultMargin;
            _settings.filenamePattern = d.filenamePattern;
            _setExportDpi(200);
          }),
        ]);
      case 'tools':
        return _page(strings.toolsSettings, [
          _groupCard([
            _switch(strings.showFrequent, null, _settings.showFrequent,
                _settings.showFrequent != d.showFrequent,
                (v) => _update((s) => s.showFrequent = v)),
            _chips<int>(
              strings.frequentThreshold,
              [
                (2, '2'),
                (3, '3'),
                (5, '5'),
                (0, strings.never),
              ],
              _settings.frequentThreshold,
              _settings.frequentThreshold != d.frequentThreshold,
              (v) => _update((s) => s.frequentThreshold = v),
            ),
            _switch(strings.showQuick, null, _settings.showQuick,
                _settings.showQuick != d.showQuick,
                (v) => _update((s) => s.showQuick = v)),
            _switch(
                strings.showFavouritesSection,
                null,
                _settings.showFavouritesSection,
                _settings.showFavouritesSection !=
                    d.showFavouritesSection,
                (v) => _update((s) => s.showFavouritesSection = v)),
            _chips<bool>(
              strings.tileSize,
              [
                (false, strings.tileComfortable),
                (true, strings.tileCompact),
              ],
              _settings.compactTiles,
              _settings.compactTiles != d.compactTiles,
              (v) => _update((s) => s.compactTiles = v),
            ),
            _switch(strings.toolHaptics, null, _settings.toolHaptics,
                _settings.toolHaptics != d.toolHaptics,
                (v) => _update((s) => s.toolHaptics = v)),
            _chips<String>(
              strings.searchLanguage,
              [
                ('both', strings.searchBoth),
                ('en', 'English'),
                ('ml', 'മലയാളം'),
              ],
              _settings.toolSearchLang,
              _settings.toolSearchLang != d.toolSearchLang,
              (v) => _update((s) => s.toolSearchLang = v),
            ),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(strings.outputFolder),
              subtitle: Text(_settings.outputFolderName.isEmpty
                  ? strings.outputAskEachTime
                  : _settings.outputFolderName),
              trailing: TextButton(
                onPressed: () async {
                  final label = await FolioFiles.pickOutputFolder();
                  if (label != null) {
                    _update((s) => s.outputFolderName = label);
                  }
                },
                child: Text(strings.chooseFolder),
              ),
            ),
            _chips<String>(
              strings.outputNaming,
              [
                ('suffix', strings.namingSuffix),
                ('date', strings.namingDate),
                ('ask', strings.namingAsk),
              ],
              _settings.outputNaming,
              _settings.outputNaming != d.outputNaming,
              (v) => _update((s) => s.outputNaming = v),
            ),
            _chips<String>(
              strings.afterProcessing,
              [
                ('show', strings.afterShow),
                ('save', strings.afterSave),
                ('share', strings.afterShare),
              ],
              _settings.afterProcessing,
              _settings.afterProcessing != d.afterProcessing,
              (v) => _update((s) => s.afterProcessing = v),
            ),
            _switch(strings.keepOriginal, strings.descKeepOriginal,
                _settings.keepOriginalSuffix,
                _settings.keepOriginalSuffix != d.keepOriginalSuffix,
                (v) => _update((s) => s.keepOriginalSuffix = v)),
            _chips<String>(
              strings.toolQualityDefault,
              [
                ('fast', strings.qualityFast),
                ('balanced', strings.qualityBalanced),
                ('best', strings.qualityBest),
              ],
              _settings.toolQuality,
              _settings.toolQuality != d.toolQuality,
              (v) => _update((s) => s.toolQuality = v),
            ),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              leading: const Icon(Icons.push_pin_outlined),
              title: Text(strings.resetPinsOrder),
              onTap: () async {
                final state = await ToolsState.load(widget.store);
                state.pinnedCats.clear();
                await state.save(widget.store);
                if (mounted) showSuccessSnack(context, strings.reset);
              },
            ),
            _dangerTile(Icons.history_outlined, strings.clearUsageHistory,
                () async {
              final state = await ToolsState.load(widget.store);
              state.usage.clear();
              state.lastUsed.clear();
              await state.save(widget.store);
              if (mounted) showSuccessSnack(context, strings.reset);
            }),
            _dangerTile(Icons.folder_off_outlined, strings.clearRecentFiles,
                () async {
              final state = await ToolsState.load(widget.store);
              state.recents.clear();
              await state.save(widget.store);
              if (mounted) showSuccessSnack(context, strings.reset);
            }),
          ]),
          _resetSectionButton(() {
            _settings.showFrequent = d.showFrequent;
            _settings.frequentThreshold = d.frequentThreshold;
            _settings.showQuick = d.showQuick;
            _settings.showFavouritesSection = d.showFavouritesSection;
            _settings.compactTiles = d.compactTiles;
            _settings.outputNaming = d.outputNaming;
            _settings.afterProcessing = d.afterProcessing;
            _settings.keepOriginalSuffix = d.keepOriginalSuffix;
            _settings.toolQuality = d.toolQuality;
            _settings.toolHaptics = d.toolHaptics;
            _settings.toolSearchLang = d.toolSearchLang;
          }),
        ]);
      case 'accessibility':
        return _page(strings.accessibility, [
          _groupCard([
            _switch(strings.largerText, null, _settings.largerText,
                _settings.largerText != d.largerText,
                (v) => _update((s) => s.largerText = v)),
            _switch(strings.reduceMotion, null, _settings.reduceMotion,
                _settings.reduceMotion != d.reduceMotion,
                (v) => _update((s) => s.reduceMotion = v)),
            _switch(strings.highContrast, null, _settings.highContrast,
                _settings.highContrast != d.highContrast,
                (v) => _update((s) => s.highContrast = v)),
            _switch(
                strings.reduceTransparency,
                null,
                _settings.reduceTransparency,
                _settings.reduceTransparency != d.reduceTransparency,
                (v) => _update((s) => s.reduceTransparency = v)),
            _switch(
                strings.largeTouchTargets,
                null,
                _settings.largeTouchTargets,
                _settings.largeTouchTargets != d.largeTouchTargets,
                (v) => _update((s) => s.largeTouchTargets = v)),
            _switch(strings.haptics, null, _settings.haptics,
                _settings.haptics != d.haptics,
                (v) => _update((s) => s.haptics = v)),
          ]),
          _resetSectionButton(() {
            _settings.largerText = d.largerText;
            _settings.reduceMotion = d.reduceMotion;
            _settings.highContrast = d.highContrast;
            _settings.reduceTransparency = d.reduceTransparency;
            _settings.largeTouchTargets = d.largeTouchTargets;
            _settings.haptics = d.haptics;
          }),
        ]);
      case 'storage':
        final backupOld = _settings.backupReminder &&
            (_lastBackupAt == 0 ||
                DateTime.now().millisecondsSinceEpoch - _lastBackupAt >
                    7 * 24 * 60 * 60 * 1000);
        return _page(strings.storageBackup, [
          _groupCard([
            ListTile(
              leading: const Icon(Icons.storage_outlined),
              title: Text(strings.storage),
              subtitle:
                  Text(strings.storageUsed(_formatBytes(_storageBytes))),
            ),
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(strings.projectsCount),
              subtitle: Text('$_projectCount'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(strings.trashSize),
              subtitle: Text('$_trashCount'),
              trailing: _trashCount == 0
                  ? null
                  : TextButton(
                      onPressed: _emptyTrash,
                      child: Text(strings.emptyTrash)),
            ),
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: Text(strings.clearCache),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final freed = await widget.store.clearCache();
                await _load();
                if (mounted) {
                  showSuccessSnack(
                      context, strings.cacheCleared(_formatBytes(freed)));
                }
              },
            ),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: Text(strings.lastBackup),
              subtitle: Text(_lastBackupAt == 0
                  ? strings.neverBackedUp
                  : DateTime.fromMillisecondsSinceEpoch(_lastBackupAt)
                      .toString()
                      .substring(0, 16)),
            ),
            if (backupOld)
              ListTile(
                leading: Icon(Icons.info_outline,
                    color: FolioPrefs.current.accentColor),
                title: Text(strings.backupOldNote),
              ),
            _switch(strings.backupReminder, strings.descBackupReminder,
                _settings.backupReminder,
                _settings.backupReminder != d.backupReminder,
                (v) => _update((s) => s.backupReminder = v)),
            ListTile(
              leading: const Icon(Icons.save_alt_outlined),
              title: Text(strings.backupAll),
              trailing: const Icon(Icons.chevron_right),
              onTap: _backupAll,
            ),
            ListTile(
              leading: const Icon(Icons.restore_outlined),
              title: Text(strings.restoreAll),
              trailing: const Icon(Icons.chevron_right),
              onTap: _restoreAll,
            ),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              leading: const Icon(Icons.ios_share_outlined),
              title: Text(strings.exportAllData),
              subtitle: Text(strings.descExportAll),
              trailing: const Icon(Icons.chevron_right),
              onTap: _backupAll,
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(strings.importAllData),
              trailing: const Icon(Icons.chevron_right),
              onTap: _restoreAll,
            ),
          ]),
        ]);
      default: // about
        return _page(strings.about, [
          _groupCard([
            ListTile(
              leading: const FolioLogo(size: 30),
              title: const Text('Folio — PDF Studio'),
              subtitle: Text(
                  '${strings.versionLabel('1.5.0')} · ${strings.copyrightLine}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(folioRoute(
                  AboutScreen(
                      lang: _lang,
                      docCount: widget.docCount,
                      store: widget.store,
                      onSettingsChanged: widget.onSettingsChanged))),
            ),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              leading: const Icon(Icons.tour_outlined),
              title: Text(strings.replayTour),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                widget.onReplayTour();
              },
            ),
            ListTile(
              leading: const Icon(Icons.slideshow_outlined),
              title: Text(strings.viewOnboarding),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                widget.onReplayOnboarding();
              },
            ),
            ListTile(
              leading: const Icon(Icons.keyboard_outlined),
              title: Text(strings.shortcuts),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(strings.shortcuts),
                  content: Text(strings.shortcutsBody),
                  actions: [
                    FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(strings.save)),
                  ],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.mail_outline),
              title: Text(strings.contactDeveloper),
              subtitle: const Text('abybijo1978@gmail.com'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => FolioFiles.openUrl('https://abybijo.web.app'),
            ),
          ]),
          const SizedBox(height: 22),
          _groupCard([
            ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: Text(strings.licence),
              subtitle: Text(strings.licenceSummary),
            ),
            ListTile(
              title: Text(strings.openSourceLicenses),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Folio',
                  applicationVersion: '1.5.0'),
            ),
          ]),
        ]);
    }
  }

  // ---- menu -------------------------------------------------------------

  List<(String, IconData, String, String, String)> get _groups => [
        (
          'appearance',
          Icons.palette_outlined,
          strings.appearance,
          strings.descAppearance,
          '${_mode == ThemeMode.dark ? strings.dark : _mode == ThemeMode.light ? strings.white : strings.system} · ${_lang == 'ml' ? 'മലയാളം' : 'English'}',
        ),
        (
          'writing',
          Icons.edit_note_outlined,
          strings.writing,
          strings.descWriting,
          _settings.autosave ? strings.autosave : strings.none,
        ),
        (
          'export',
          Icons.ios_share_outlined,
          strings.export,
          strings.descExport,
          '$_exportDpi DPI · ${_settings.defaultFormat}',
        ),
        (
          'tools',
          Icons.handyman_outlined,
          strings.toolsSettings,
          strings.descTools,
          _settings.showFrequent
              ? strings.frequentTools
              : strings.toolsSettings,
        ),
        (
          'accessibility',
          Icons.accessibility_new_outlined,
          strings.accessibility,
          strings.descAccessibility,
          _settings.largerText ? strings.largerText : strings.sizeNormal,
        ),
        (
          'storage',
          Icons.storage_outlined,
          strings.storageBackup,
          strings.descStorage,
          '${strings.projectsCount} $_projectCount · ${_formatBytes(_storageBytes)}',
        ),
        (
          'about',
          Icons.info_outline,
          strings.about,
          strings.descAbout,
          '${strings.versionLabel('1.5.0')} · AGPL-3.0',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final groups = _groups.where((g) {
      if (q.isEmpty) return true;
      return g.$3.toLowerCase().contains(q) ||
          g.$4.toLowerCase().contains(q) ||
          _searchIndex(g.$1).any((t) => t.toLowerCase().contains(q));
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.settings),
        automaticallyImplyLeading: !widget.embedded,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        physics: const BouncingScrollPhysics(),
        children: [
          Text(strings.settings,
              style:
                  const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          SearchBar(
            hintText: strings.settingsSearch,
            leading: const Icon(Icons.search),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 20),
          if (groups.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(strings.noSettingsFound,
                  textAlign: TextAlign.center),
            )
          else
            _groupCard([
              for (final g in groups)
                Semantics(
                  button: true,
                  label: '${g.$3}. ${g.$5}',
                  child: ListTile(
                    minTileHeight: 64,
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: FolioPrefs.current.accentColor
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(g.$2,
                          color: FolioPrefs.current.accentColor, size: 21),
                    ),
                    title: Text(g.$3,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${g.$4}\n${g.$5}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openGroup(g.$1),
                  ),
                ),
            ]),
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _confirmReset(strings.resetAllSettings, () {
                final eggs = _settings.eggsFound;
                _settings = FolioSettings()..eggsFound = eggs;
              }),
              icon: const Icon(Icons.restart_alt_outlined, color: Colors.red),
              label: Text(strings.resetAllSettings,
                  style: const TextStyle(color: Colors.red)),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _searchIndex(String group) => switch (group) {
        'appearance' => [
            strings.language, strings.accentColour, strings.appTextSize,
            strings.reduceBlur, strings.dark, strings.white,
          ],
        'writing' => [
            strings.autosave, strings.defaultTemplate, strings.focusDefault,
            strings.typewriterDefault, strings.markdownDefault,
            strings.customFonts, strings.templates,
          ],
        'export' => [
            strings.exportQuality, strings.defaultExport,
            strings.defaultPageSize, strings.defaultMargin,
            strings.filenamePattern, 'DPI',
          ],
        'tools' => [
            strings.showFrequent, strings.showQuick, strings.tileSize,
            strings.outputFolder, strings.outputNaming,
            strings.afterProcessing, strings.toolQualityDefault,
            strings.clearUsageHistory, strings.clearRecentFiles,
          ],
        'accessibility' => [
            strings.largerText, strings.reduceMotion, strings.highContrast,
            strings.largeTouchTargets, strings.haptics,
          ],
        'storage' => [
            strings.storage, strings.clearCache, strings.backupAll,
            strings.restoreAll, strings.exportAllData, strings.emptyTrash,
          ],
        _ => [
            strings.licence, strings.replayTour, strings.viewOnboarding,
            strings.shortcuts, strings.contactDeveloper, strings.help,
          ],
      };
}

/// Group page host: rebuilds when the parent settings state changes
/// by listening through a simple rebuild on pop/return. The parent
/// state object owns all values, so controls stay live.
class _GroupPage extends StatefulWidget {
  final _SettingsScreenState parent;
  final String group;
  const _GroupPage({required this.parent, required this.group});
  @override
  State<_GroupPage> createState() => _GroupPageState();
}

class _GroupPageState extends State<_GroupPage> {
  @override
  Widget build(BuildContext context) {
    // Rebuild this page whenever a control changes: wrap parent
    // setState by scheduling a local rebuild after each frame in
    // which settings may have changed is wasteful; instead the
    // parent's _update also calls setState on itself, and this
    // page reads the same objects. A lightweight ticker-free
    // approach: rebuild on any tap via Listener.
    return Listener(
      onPointerUp: (_) {
        Future<void>.delayed(const Duration(milliseconds: 60), () {
          if (mounted) setState(() {});
        });
      },
      child: widget.parent.groupBody(widget.group),
    );
  }
}
