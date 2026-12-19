import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'about.dart';
import 'file_import.dart';
import 'glass.dart';
import 'onboarding.dart';
import 'models.dart';
import 'page_render.dart';
import 'pdf_editor.dart';
import 'pdf_export.dart';
import 'settings.dart';
import 'store.dart';
import 'text_utils.dart';
import 'tour.dart';
import 'ui_strings.dart';
import 'writing.dart';
import 'writing_ui.dart';

const folioOrange = Color(0xFFED5325);

/// Current accent colour (Settings → Accent colour). The logo keeps
/// its brand orange; interactive accents follow this.
Color get folioAccent => FolioPrefs.current.accentColor;

void main() => runApp(const FolioApp());

class FolioApp extends StatefulWidget {
  const FolioApp({super.key});
  @override
  State<FolioApp> createState() => _FolioAppState();
}

class _FolioAppState extends State<FolioApp> {
  ThemeMode _mode = ThemeMode.system;
  String _lang = 'en';
  bool _splashDone = false;
  // Blur transition overlay (language / theme change): centred
  // lines over a blurred page; the change applies mid-blur.
  List<String>? _overlayLines;
  bool _overlayVisible = false;
  bool _overlayBusy = false;
  bool _onboarded = true;
  DocStore? _store;
  // First-launch chain: onboarding -> tour -> caught up -> theme.
  String _stage = 'app'; // onboarding | tour | caughtUp | theme | app
  bool _replaying = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final store = await DocStore.open();
    await store.loadCustomFonts();
    final meta = await store.readMeta();
    if (!mounted) return;
    setState(() {
      _store = store;
      _mode = switch (meta['appearance']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      _lang = meta['language'] == 'ml' ? 'ml' : 'en';
      _onboarded = meta['onboarded'] == true;
      FolioPrefs.current = FolioSettings.fromMap(
          meta['settings'] is Map
              ? Map<String, dynamic>.from(meta['settings'] as Map)
              : null);
      _stage = _onboarded ? 'app' : 'onboarding';
    });
  }

  bool get _reducedMotion =>
      FolioPrefs.current.reduceMotion ||
      WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
          .disableAnimations;

  /// Runs [apply] mid-blur under a centred overlay, like the
  /// language change. ~800 ms total; instant with reduced motion.
  Future<void> _blurTransition(
      List<String> lines, Future<void> Function() apply) async {
    if (_overlayBusy) {
      await apply();
      return;
    }
    if (_reducedMotion) {
      await apply();
      return;
    }
    _overlayBusy = true;
    setState(() {
      _overlayLines = lines;
      _overlayVisible = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (!mounted) return;
    await apply();
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    setState(() => _overlayVisible = false);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (mounted) {
      setState(() {
        _overlayLines = null;
      });
    }
    _overlayBusy = false;
  }

  Future<void> _setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    final strings = FolioStrings(_lang);
    final label = switch (mode) {
      ThemeMode.light => strings.lightMode,
      ThemeMode.dark => strings.darkMode,
      ThemeMode.system => strings.systemMode,
    };
    await _blurTransition([label, strings.appearanceUpdated], () async {
      if (mounted) setState(() => _mode = mode);
      final store = _store;
      if (store != null) {
        final meta = await store.readMeta();
        meta['appearance'] = mode.name;
        await store.writeMeta(meta);
      }
    });
  }

  void _finishOnboarding() {
    // First launch continues to the spotlight tour; a replay from
    // Settings returns straight to the app.
    setState(() => _stage = _replaying ? 'app' : 'tour');
    _replaying = false;
  }

  void _finishTour() {
    setState(() => _stage = _replaying ? 'app' : 'caughtUp');
    _replaying = false;
  }

  Future<void> _finishFirstLaunch() async {
    setState(() {
      _onboarded = true;
      _stage = 'app';
    });
    final store = _store;
    if (store != null) {
      final meta = await store.readMeta();
      meta['onboarded'] = true;
      await store.writeMeta(meta);
    }
  }

  void _replayOnboarding() => setState(() {
        _replaying = true;
        _stage = 'onboarding';
      });

  void _replayTour() => setState(() {
        _replaying = true;
        _stage = 'tour';
      });

  Future<void> _applySettings(FolioSettings settings) async {
    setState(() => FolioPrefs.current = settings);
    final store = _store;
    if (store != null) {
      final meta = await store.readMeta();
      meta['settings'] = settings.toMap();
      await store.writeMeta(meta);
    }
  }

  Future<void> _setLang(String lang) async {
    if (lang == _lang) return;
    // Blur overlay: 'Changing language' in the language being left
    // and the language being entered, centred on two lines.
    await _blurTransition(
      [
        FolioStrings(_lang).changingLanguage,
        FolioStrings(lang).changingLanguage,
      ],
      () async {
        if (mounted) setState(() => _lang = lang);
        final store = _store;
        if (store != null) {
          final meta = await store.readMeta();
          meta['language'] = lang;
          await store.writeMeta(meta);
        }
      },
    );
  }

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final prefs = FolioPrefs.current;
    final scheme = ColorScheme.fromSeed(
      seedColor: folioAccent,
      brightness: brightness,
      surface: prefs.highContrast
          ? (dark ? Colors.black : Colors.white)
          : dark
              ? const Color(0xFF1C1C1E)
              : Colors.white,
      onSurface: prefs.highContrast
          ? (dark ? Colors.white : Colors.black)
          : null,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      visualDensity: prefs.largeTouchTargets
          ? VisualDensity.comfortable
          : VisualDensity.standard,
      materialTapTargetSize: prefs.largeTouchTargets
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
      scaffoldBackgroundColor: prefs.highContrast
          ? (dark ? Colors.black : Colors.white)
          : dark
              ? Colors.black
              : const Color(0xFFF5F5F7),
      fontFamily: 'DM',
      fontFamilyFallback: const ['Mala'],
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? Colors.black : const Color(0xFFF5F5F7),
        foregroundColor: dark ? Colors.white : const Color(0xFF1C1C1E),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: dark ? const Color(0xFF1C1C1E) : Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(
            color: dark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.04),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(99)),
        side: BorderSide.none,
        backgroundColor:
            dark ? const Color(0xFF1C1C1E) : const Color(0xFFECECF0),
        selectedColor: dark
            ? Colors.white.withValues(alpha: 0.16)
            : const Color(0xFFDEDDE3),
        labelStyle: TextStyle(
            color: dark ? Colors.white : const Color(0xFF1C1C1E),
            fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99))),
          side: const WidgetStatePropertyAll(BorderSide.none),
          backgroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? (dark
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFDEDDE3))
                  : (dark
                      ? const Color(0xFF1C1C1E)
                      : const Color(0xFFECECF0))),
          foregroundColor: WidgetStatePropertyAll(
              dark ? Colors.white : const Color(0xFF1C1C1E)),
          padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? const Color(0xFF1C1C1E) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: folioAccent,
        thumbColor: folioAccent,
        inactiveTrackColor: dark
            ? Colors.white.withValues(alpha: 0.18)
            : Colors.black.withValues(alpha: 0.10),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        minVerticalPadding: 10,
        minTileHeight: prefs.largeTouchTargets ? 64 : 52,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize:
              Size.square(prefs.largeTouchTargets ? 52 : 44),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Folio — PDF Studio',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _mode,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final reduced = folioReducedMotion(context);
        final systemScale = MediaQuery.textScalerOf(context).scale(1);
        return Stack(
          children: [
            // Colour transitions glide instead of snapping when the
            // theme flips mid-blur.
            AnimatedTheme(
              data: Theme.of(context),
              duration: Duration(milliseconds: reduced ? 0 : 450),
              curve: Curves.easeOutCubic,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(
                      systemScale * FolioPrefs.current.textScale),
                ),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            if (_overlayLines != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _overlayVisible ? 1 : 0,
                    duration:
                        Duration(milliseconds: reduced ? 0 : 260),
                    curve: Curves.easeOutCubic,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter:
                            ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        child: Container(
                          color: dark
                              ? Colors.black.withValues(alpha: 0.35)
                              : Colors.white.withValues(alpha: 0.35),
                          alignment: Alignment.center,
                          child: AnimatedScale(
                            scale: _overlayVisible ? 1 : 0.96,
                            duration: Duration(
                                milliseconds: reduced ? 0 : 320),
                            curve: Curves.easeOutCubic,
                            // Two small Apple-style lines only, no
                            // icon, no underline.
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final (i, line)
                                    in _overlayLines!.indexed) ...[
                                  if (i > 0) const SizedBox(height: 4),
                                  Text(
                                    line,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 17,
                                      height: 1.3,
                                      letterSpacing: -0.2,
                                      decoration: TextDecoration.none,
                                      fontWeight: i == 0
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: (dark
                                              ? Colors.white
                                              : Colors.black)
                                          .withValues(
                                              alpha: i == 0 ? 1 : 0.65),
                                      fontFamilyFallback: const ['Mala'],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      home: !_splashDone
          ? SplashScreen(onDone: () => setState(() => _splashDone = true))
          : _store == null
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()))
              : switch (_stage) {
                  'onboarding' => OnboardingScreen(
                      lang: _lang, onDone: _finishOnboarding),
                  'caughtUp' => CaughtUpScreen(
                      strings: FolioStrings(_lang),
                      onDone: () => setState(() => _stage = 'theme')),
                  'theme' => ThemeChoiceScreen(
                      strings: FolioStrings(_lang),
                      mode: _mode,
                      onChanged: (mode) =>
                          setState(() => _mode = mode),
                      onDone: () async {
                        final meta = await _store!.readMeta();
                        meta['appearance'] = _mode.name;
                        await _store!.writeMeta(meta);
                        _finishFirstLaunch();
                      }),
                  _ => LibraryScreen(
                      store: _store!,
                      onAppearance: _setMode,
                      mode: _mode,
                      lang: _lang,
                      onLang: _setLang,
                      onSettingsChanged: _applySettings,
                      onReplayTour: _replayTour,
                      onReplayOnboarding: _replayOnboarding,
                      tourActive: _stage == 'tour',
                      onTourDone: _finishTour),
                },
    );
  }
}

/// Single icon splash: brief, elegant, tap to skip.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.onDone});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700))
      ..forward();
    _timer = Timer(const Duration(milliseconds: 950), _finish);
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final curved =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    return Scaffold(
      backgroundColor: dark ? Colors.black : const Color(0xFFF9F4E9),
      body: GestureDetector(
        onTap: _finish,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.86, end: 1).animate(curved),
              child: const FolioLogo(size: 112),
            ),
          ),
        ),
      ),
    );
  }
}

/// Folded orange F from the reference header SVG.
class FolioLogo extends StatelessWidget {
  final double size;
  const FolioLogo({super.key, this.size = 30});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = folioOrange;
    final s = size.width / 36;
    Path poly(List<List<double>> pts) {
      final path = Path()..moveTo(pts[0][0] * s, pts[0][1] * s);
      for (final p in pts.skip(1)) {
        path.lineTo(p[0] * s, p[1] * s);
      }
      return path..close();
    }

    canvas.drawPath(
        poly([
          [3, 8], [27, 1], [27, 7], [9, 12], [9, 31], [3, 33]
        ]),
        paint);
    canvas.drawPath(
        poly([
          [11, 14], [33, 8], [33, 15], [18, 19], [18, 22], [30, 19],
          [30, 25], [18, 28], [18, 34], [11, 36]
        ]),
        paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LibraryScreen extends StatefulWidget {
  final DocStore store;
  final ValueChanged<ThemeMode> onAppearance;
  final ThemeMode mode;
  final String lang;
  final ValueChanged<String> onLang;
  final ValueChanged<FolioSettings> onSettingsChanged;
  final VoidCallback onReplayTour;
  final VoidCallback onReplayOnboarding;
  final bool tourActive;
  final VoidCallback onTourDone;
  const LibraryScreen(
      {super.key,
      required this.store,
      required this.onAppearance,
      required this.mode,
      this.lang = 'en',
      required this.onLang,
      required this.onSettingsChanged,
      required this.onReplayTour,
      required this.onReplayOnboarding,
      this.tourActive = false,
      required this.onTourDone});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<FolioDoc> _docs = [];
  String _query = '';
  bool _loading = true;
  String _filter = 'all'; // all | favourites | trash | folder:<name>
  final Set<String> _leaving = {}; // cards sliding out (trash/restore)
  // Spotlight tour targets on the real options.
  final _newKey = GlobalKey();
  final _importKey = GlobalKey();
  final _pdfKey = GlobalKey();
  final _settingsKey = GlobalKey();
  final _searchKey = GlobalKey();
  FolioStrings get strings => FolioStrings(widget.lang);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final docs = await widget.store.loadAll();
    final shared = await FolioFiles.sharedText();
    if (shared != null && shared.trim().isNotEmpty) {
      final doc = FolioDoc.blank(widget.store.newId())
        ..title = shared.trim().split('\n').first.replaceAll('#', '').trim()
        ..body = shared;
      if (doc.title.isEmpty) doc.title = strings.sharedText;
      await widget.store.save(doc);
      docs.insert(0, doc);
    }
    if (!mounted) return;
    setState(() {
      _docs = docs;
      _loading = false;
    });
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _success(String message) {
    if (mounted) showSuccessSnack(context, message);
  }

  /// Slide/fade a card out, then run [action] (trash, restore,
  /// delete-forever) so removal feels physical, not abrupt.
  Future<void> _animateOut(
      FolioDoc doc, Future<void> Function() action) async {
    if (folioReducedMotion(context)) {
      await action();
      return;
    }
    setState(() => _leaving.add(doc.id));
    await Future<void>.delayed(const Duration(milliseconds: 240));
    await action();
    if (mounted) setState(() => _leaving.remove(doc.id));
  }

  Future<void> _open(FolioDoc doc) async {
    await Navigator.of(context).push(folioRoute(
        EditorScreen(store: widget.store, doc: doc, lang: widget.lang)));
    _load();
  }

  Future<void> _newDoc() async {
    final prefs = FolioPrefs.current;
    final doc = FolioDoc.blank(widget.store.newId())
      ..format = pageSizes.containsKey(prefs.defaultFormat)
          ? prefs.defaultFormat
          : 'A4'
      ..margin = prefs.defaultMargin
      ..syntax = prefs.markdownDefault;
    // Default template: apply its design to the new document.
    if (prefs.defaultTemplate.isNotEmpty) {
      for (final template in await widget.store.templates()) {
        if (template['name'] == prefs.defaultTemplate &&
            template['doc'] is Map) {
          final design = FolioDoc.fromDocMap(
              doc.id, Map<String, dynamic>.from(template['doc'] as Map));
          doc
            ..theme = design.theme
            ..bg = design.bg
            ..ink = design.ink
            ..accent = design.accent
            ..font = design.font
            ..heading = design.heading
            ..ml = design.ml
            ..size = design.size
            ..leading = design.leading
            ..gap = design.gap
            ..align = design.align
            ..scale = design.scale
            ..margin = design.margin
            ..format = design.format
            ..orientation = design.orientation
            ..cover = design.cover
            ..art = design.art;
          break;
        }
      }
    }
    await widget.store.save(doc);
    _open(doc);
  }

  Future<void> _import() async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null) return;
      final name = picked['name'] as String? ?? strings.imported;
      final bytes = picked['bytes'] as Uint8List;
      final FolioDoc doc;
      if (name.toLowerCase().endsWith('.json') &&
          decodeTextBytes(bytes).contains('"folio"')) {
        final text = decodeTextBytes(bytes);
        doc = FolioDoc.fromBackup(text, widget.store.newId());
        for (final font in FolioDoc.backupFonts(text)) {
          try {
            await widget.store.addCustomFont(
                font['name'] as String? ?? strings.importedFont,
                base64Decode(font['data'] as String));
          } catch (_) {}
        }
      } else {
        final extracted = extractImportedText(name, bytes);
        if (extracted.kind == ImportKind.docUnsupported) {
          _snack(strings.docUnsupported);
          return;
        }
        if (extracted.kind == ImportKind.unsupported) {
          _snack(strings.fileTypeUnsupported);
          return;
        }
        if (extracted.text.isEmpty) {
          _snack(strings.fileEmpty);
          return;
        }
        doc = FolioDoc.blank(widget.store.newId())
          ..title = name.replaceAll(RegExp(r'\.[^.]+$'), '')
          ..body = extracted.text
          ..syntax = name.toLowerCase().endsWith('.md');
        if (doc.title.isEmpty) doc.title = strings.imported;
      }
      await widget.store.save(doc);
      _open(doc);
    } catch (e) {
      _snack(strings.importFailed(e));
    }
  }

  Future<void> _duplicate(FolioDoc doc) async {
    final copy = doc.duplicate(widget.store.newId());
    copy.title = '${doc.title} ${strings.copySuffix}';
    await widget.store.save(copy);
    _load();
  }

  Future<void> _emptyTrash() async {
    final trashed = _docs.where((d) => d.trashed).toList();
    if (trashed.isEmpty) return;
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
    _success(strings.trashEmptied);
    _load();
  }

  Future<void> _delete(FolioDoc doc) async {
    if (!doc.trashed) {
      await _animateOut(doc, () async {
        doc.trashed = true;
        await widget.store.save(doc);
      });
      _snack(strings.movedToTrash);
      _load();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.deleteForeverTitle(doc.title)),
        content: Text(strings.cannotUndo),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.delete)),
        ],
      ),
    );
    if (ok == true) {
      await _animateOut(doc, () => widget.store.delete(doc));
      _load();
    }
  }

  Future<void> _toggleFavourite(FolioDoc doc) async {
    // In place, so the star can pop and the list does not replay
    // its entrance; only leaving the favourites filter reloads.
    setState(() => doc.favourite = !doc.favourite);
    folioHaptic();
    await widget.store.save(doc);
    if (_filter == 'favourites' && !doc.favourite) _load();
  }

  Future<void> _moveToFolder(FolioDoc doc) async {
    final controller = TextEditingController(text: doc.folder);
    final folder = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.folder),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: strings.folderHint),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: Text(strings.save)),
        ],
      ),
    );
    if (folder != null) {
      doc.folder = folder;
      await widget.store.save(doc);
      _load();
    }
  }

  void _settings() {
    Navigator.of(context).push(folioRoute(SettingsScreen(
      store: widget.store,
      mode: widget.mode,
      onAppearance: widget.onAppearance,
      lang: widget.lang,
      onLang: widget.onLang,
      docCount: _docs.where((d) => !d.trashed).length,
      onSettingsChanged: widget.onSettingsChanged,
      onReplayTour: widget.onReplayTour,
      onReplayOnboarding: widget.onReplayOnboarding,
    ))).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final folders = <String>{
      for (final d in _docs)
        if (!d.trashed && d.folder.isNotEmpty) d.folder,
    }.toList()
      ..sort();
    final filtered = _docs.where((d) {
      final inFilter = switch (_filter) {
        'favourites' => d.favourite && !d.trashed,
        'trash' => d.trashed,
        _ when _filter.startsWith('folder:') =>
          !d.trashed && d.folder == _filter.substring(7),
        _ => !d.trashed,
      };
      final matches = d.title.toLowerCase().contains(_query.toLowerCase()) ||
          d.author.toLowerCase().contains(_query.toLowerCase());
      return inFilter && matches;
    }).toList();
    return Stack(
      children: [
        Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          FolioLogo(size: 28),
          SizedBox(width: 10),
          Text('Folio', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [
          Pressable(
              key: _pdfKey,
              scale: 0.88,
              child: IconButton(
                  onPressed: () async {
                    try {
                      await openPdfEditor(context, widget.store,
                          lang: widget.lang);
                    } catch (e) {
                      _snack(strings.couldNotOpenPdf(e));
                    }
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  tooltip: strings.openPdf)),
          Pressable(
              key: _importKey,
              scale: 0.88,
              child: IconButton(
                  onPressed: _import,
                  icon: const Icon(Icons.file_upload_outlined),
                  tooltip: strings.import)),
          Pressable(
              key: _settingsKey,
              scale: 0.88,
              child: IconButton(
                  onPressed: _settings,
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: strings.settings)),
        ],
      ),
      floatingActionButton: Pressable(
        key: _newKey,
        scale: 0.94,
        child: FloatingActionButton.extended(
        onPressed: _newDoc,
        backgroundColor: folioAccent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(strings.newDoc),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: SearchBar(
                    key: _searchKey,
                    hintText: strings.search,
                    leading: const Icon(Icons.search),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                SizedBox(
                  height: 42,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final chip in [
                        ('all', strings.all),
                        ('favourites', strings.favourites),
                        for (final f in folders) ('folder:$f', f),
                        ('trash', strings.trash),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Pressable(
                            scale: 0.94,
                            child: ChoiceChip(
                              label: Text(chip.$2),
                              selected: _filter == chip.$1,
                              onSelected: (_) {
                                folioHaptic();
                                setState(() => _filter = chip.$1);
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_filter == 'trash' &&
                    _docs.any((d) => d.trashed))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _emptyTrash,
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: Text(strings.emptyTrashCount(
                            _docs.where((d) => d.trashed).length)),
                      ),
                    ),
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text(strings.emptyLibrary,
                              textAlign: TextAlign.center))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final doc = filtered[i];
                            final date = DateTime.fromMillisecondsSinceEpoch(
                                doc.updatedAt);
                            final leaving = _leaving.contains(doc.id);
                            return Entrance(
                              key: ValueKey('doc-${doc.id}'),
                              index: i,
                              child: AnimatedSlide(
                                offset: leaving
                                    ? const Offset(-0.08, 0)
                                    : Offset.zero,
                                duration:
                                    const Duration(milliseconds: 240),
                                curve: Curves.easeInCubic,
                                child: AnimatedOpacity(
                                  opacity: leaving ? 0 : 1,
                                  duration:
                                      const Duration(milliseconds: 240),
                                  child: Pressable(
                                    scale: 0.985,
                                    child: Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                leading: _DocThumbnail(doc: doc),
                                title: Text(
                                    doc.title.isEmpty ||
                                            doc.title == 'Untitled'
                                        ? strings.untitled
                                        : doc.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                    '${doc.author.isEmpty ? strings.noAuthor : doc.author} · ${date.day}/${date.month}/${date.year} · ${strings.wordsCount(wordCount(doc.body))}${doc.folder.isEmpty ? '' : ' · ${doc.folder}'}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AnimatedSwitcher(
                                      duration: const Duration(
                                          milliseconds: 260),
                                      transitionBuilder: (child, anim) =>
                                          ScaleTransition(
                                              scale: anim, child: child),
                                      child: doc.favourite
                                          ? const PopIn(
                                              key: ValueKey('star'),
                                              child: Icon(Icons.star,
                                                  color: folioAccent,
                                                  size: 18))
                                          : const SizedBox(
                                              key: ValueKey('nostar'),
                                              width: 0),
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (v) async {
                                        if (v == 'duplicate') {
                                          _duplicate(doc);
                                        }
                                        if (v == 'favourite') {
                                          _toggleFavourite(doc);
                                        }
                                        if (v == 'folder') {
                                          _moveToFolder(doc);
                                        }
                                        if (v == 'restore') {
                                          await _animateOut(doc,
                                              () async {
                                            doc.trashed = false;
                                            await widget.store
                                                .save(doc);
                                          });
                                          _load();
                                        }
                                        if (v == 'delete') _delete(doc);
                                      },
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                            value: 'favourite',
                                            child: Text(doc.favourite
                                                ? strings.removeFavourite
                                                : strings.favourite)),
                                        PopupMenuItem(
                                            value: 'folder',
                                            child: Text(strings.moveToFolder)),
                                        PopupMenuItem(
                                            value: 'duplicate',
                                            child: Text(strings.duplicate)),
                                        if (doc.trashed)
                                          PopupMenuItem(
                                              value: 'restore',
                                              child: Text(strings.restore)),
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: Text(doc.trashed
                                                ? strings.deleteForever
                                                : strings.moveToTrash)),
                                      ],
                                    ),
                                  ],
                                ),
                                onTap: () => _open(doc),
                              ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
        ),
        if (widget.tourActive)
          TourOverlay(
            strings: strings,
            onDone: widget.onTourDone,
            targets: [
              TourTarget(_newKey, strings.tourTitle(0), strings.tourBody(0)),
              TourTarget(
                  _importKey, strings.tourTitle(1), strings.tourBody(1)),
              TourTarget(_pdfKey, strings.tourTitle(2), strings.tourBody(2)),
              TourTarget(
                  _settingsKey, strings.tourTitle(3), strings.tourBody(3)),
              TourTarget(
                  _searchKey, strings.tourTitle(4), strings.tourBody(4)),
            ],
          ),
      ],
    );
  }
}



/// Library thumbnail: the document's actual first page (cover when
/// enabled, else page 1), painted scaled — no bitmap work. 'Aa'
/// only for a completely empty document.
class _DocThumbnail extends StatefulWidget {
  final FolioDoc doc;
  const _DocThumbnail({required this.doc});
  @override
  State<_DocThumbnail> createState() => _DocThumbnailState();
}

class _DocThumbnailState extends State<_DocThumbnail> {
  ui.Image? _photo;

  @override
  void initState() {
    super.initState();
    if (widget.doc.hasPhoto) {
      decodePhoto(widget.doc).then((image) {
        if (!mounted) {
          image?.dispose();
          return;
        }
        setState(() => _photo = image);
      });
    }
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.doc;
    final empty = doc.body.trim().isEmpty &&
        (doc.title.trim().isEmpty || doc.title.trim() == 'Untitled') &&
        doc.author.trim().isEmpty &&
        doc.sub.trim().isEmpty;
    return Container(
      width: 48,
      height: 60,
      decoration: BoxDecoration(
        color: docColor(doc.bg),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      clipBehavior: Clip.antiAlias,
      child: FadeIn(
          child: empty
          ? Center(
              child: Text('Aa',
                  style: TextStyle(
                      color: docColor(doc.ink),
                      fontFamily: doc.bodyFontFamily,
                      fontSize: 18)),
            )
          : IgnorePointer(
              child: LayoutBuilder(builder: (context, constraints) {
                final scaleX = constraints.maxWidth / doc.pageWidth;
                final scaleY = constraints.maxHeight / doc.pageHeight;
                final scale = scaleX < scaleY ? scaleX : scaleY;
                return Center(
                  child: CustomPaint(
                    size: Size(doc.pageWidth * scale, doc.pageHeight * scale),
                    painter: FolioPagePainter(
                      doc: doc,
                      page: 0,
                      totalPages:
                          paginateMeasured(doc).length + (doc.cover ? 1 : 0),
                      scale: scale,
                      photo: _photo,
                    ),
                  ),
                );
              }),
            )),
    );
  }
}

/// Settings has its own full page (user requirement, Phase 2).
/// 1.4.0: grouped Appearance / Writing / Export / Accessibility /
/// Utility, every control wired to real behaviour and persisted.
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
  FolioSettings _settings = FolioPrefs.current.copy();

  FolioStrings get strings => FolioStrings(_lang);

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _lang = widget.lang;
    _load();
  }

  Future<void> _load() async {
    final fonts = await widget.store.customFonts();
    final templates = await widget.store.templates();
    final meta = await widget.store.readMeta();
    final storage = await widget.store.storageBytes();
    if (!mounted) return;
    setState(() {
      _fonts = fonts;
      _templates = templates;
      _storageBytes = storage;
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
      if (action == 'save') {
        final saved =
            await FolioFiles.saveFile(name, 'application/json', bytes);
        if (!mounted) return;
        if (saved == null) {
          _snack(strings.saveCancelled);
        } else {
          showSuccessSnack(context, strings.savedFileNamed(saved));
        }
      } else if (action == 'share') {
        final ok =
            await FolioFiles.shareFile(name, 'application/json', bytes);
        if (!ok && mounted) _snack(strings.shareFailed);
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
      // Restored settings apply immediately.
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

  /// Animated capsule selector: the selected pill slides under the
  /// labels (appearance / language), with press-scale + haptic.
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
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 240),
                        style: TextStyle(
                          fontFamilyFallback: const ['Mala'],
                          color: dark ? Colors.white : Colors.black,
                          fontWeight: option.$1 == selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        child: Text(option.$2,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  int _sectionIndex = 0;

  Widget _section(String title, List<Widget> children) {
    return Entrance(
        index: _sectionIndex++,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(title.toUpperCase(),
                    style: const TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.2,
                        color: Color(0xFF636366),
                        fontWeight: FontWeight.w700)),
              ),
              Glass(
                radius: 26,
                child: Column(children: children),
              ),
            ],
          ),
        ));
  }

  Widget _switch(String title, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      title: Text(title),
      value: value,
      onChanged: (v) {
        folioHaptic();
        onChanged(v);
      },
    );
  }

  Widget _chips<T>(
      String title, List<(T, String)> options, T selected,
      ValueChanged<T> onChanged) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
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

  @override
  Widget build(BuildContext context) {
    _sectionIndex = 0;
    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(strings.settings,
              style:
                  const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          _section(strings.appearance, [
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
                  Text(strings.accentColour),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    children: [
                      for (final hex in folioAccentChoices)
                        Pressable(
                          scale: 0.88,
                          onTap: () =>
                              _update((s) => s.accentHex = hex),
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
                                    ? folioAccent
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
              (v) => _update((s) => s.appFontScale = v),
            ),
            _switch(strings.reduceBlur, _settings.reduceBlur,
                (v) => _update((s) => s.reduceBlur = v)),
          ]),
          _section(strings.writing, [
            _chips<String>(
              strings.defaultTemplate,
              [
                ('', strings.none),
                for (final t in _templates)
                  (t['name'] as String? ?? '', t['name'] as String? ?? ''),
              ],
              _settings.defaultTemplate,
              (v) => _update((s) => s.defaultTemplate = v),
            ),
            _switch(strings.autosave, _settings.autosave,
                (v) => _update((s) => s.autosave = v)),
            _chips<double>(
              strings.autosaveInterval,
              const [(0.5, '0.5s'), (2.0, '2s'), (5.0, '5s')],
              _settings.autosaveSeconds,
              (v) => _update((s) => s.autosaveSeconds = v),
            ),
            _switch(strings.focusDefault, _settings.focusDefault,
                (v) => _update((s) => s.focusDefault = v)),
            _switch(strings.typewriterDefault, _settings.typewriterDefault,
                (v) => _update((s) => s.typewriterDefault = v)),
            _switch(strings.markdownDefault, _settings.markdownDefault,
                (v) => _update((s) => s.markdownDefault = v)),
          ]),
          _section(strings.export, [
            _chips<int>(
              strings.exportQuality,
              [
                for (final dpi in const [150, 200, 300, 400])
                  (dpi, '${strings.qualityName(dpi)} · $dpi DPI'),
              ],
              _exportDpi,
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
              (v) => _update((s) => s.defaultExport = v),
            ),
            _chips<String>(
              strings.defaultPageSize,
              [
                for (final f in pageSizes.keys)
                  (f, strings.pageFormatName(f)),
              ],
              _settings.defaultFormat,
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
              (v) => _update((s) => s.filenamePattern = v),
            ),
          ]),
          _section(strings.accessibility, [
            _switch(strings.largerText, _settings.largerText,
                (v) => _update((s) => s.largerText = v)),
            _switch(strings.highContrast, _settings.highContrast,
                (v) => _update((s) => s.highContrast = v)),
            _switch(strings.reduceMotion, _settings.reduceMotion,
                (v) => _update((s) => s.reduceMotion = v)),
            _switch(strings.reduceTransparency, _settings.reduceTransparency,
                (v) => _update((s) => s.reduceTransparency = v)),
            _switch(strings.largeTouchTargets, _settings.largeTouchTargets,
                (v) => _update((s) => s.largeTouchTargets = v)),
            _switch(strings.haptics, _settings.haptics,
                (v) => _update((s) => s.haptics = v)),
          ]),
          _section(strings.utility, [
            ListTile(
              leading: const Icon(Icons.storage_outlined),
              title: Text(strings.storage),
              subtitle:
                  Text(strings.storageUsed(_formatBytes(_storageBytes))),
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
            ListTile(
              leading: const Icon(Icons.backup_outlined),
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
            ListTile(
              leading: const Icon(Icons.tour_outlined),
              title: Text(strings.replayTour),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                widget.onReplayTour();
              },
            ),
            ListTile(
              leading: const Icon(Icons.slideshow_outlined),
              title: Text(strings.viewOnboarding),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).pop();
                widget.onReplayOnboarding();
              },
            ),
          ]),
          _section(strings.customFonts, [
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
          _section(strings.templates, [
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
          _section(strings.about, [
            ListTile(
              leading: const FolioLogo(size: 30),
              title: const Text('Folio — PDF Studio'),
              subtitle: Text(strings.versionLabel('1.4.0')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(folioRoute(
                  AboutScreen(lang: _lang, docCount: widget.docCount))),
            ),
          ]),
        ],
      ),
    );
  }
}


class EditorScreen extends StatefulWidget {
  final DocStore store;
  final FolioDoc doc;
  final String lang;
  const EditorScreen(
      {super.key, required this.store, required this.doc, this.lang = 'en'});
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final TextEditingController _title;
  late final HighlightController _body;
  final ScrollController _bodyScroll = ScrollController();
  Timer? _saveTimer;
  String _saveState = ''; // set localised in initState
  bool _preview = false;
  int _inspectorIndex = 0;
  int _page = 0;
  int _pageDirection = 1; // for page-turn slide
  double _zoom = 1;
  final List<String> _undo = [];
  final List<String> _redo = [];
  String _lastBody = '';
  DateTime _lastUndoSnapshot = DateTime.fromMillisecondsSinceEpoch(0);
  bool _focus = FolioPrefs.current.focusDefault;
  bool _typewriter = FolioPrefs.current.typewriterDefault;
  ui.Image? _photoImage;
  List<Map<String, dynamic>> _customFonts = [];
  List<Map<String, dynamic>> _templates = [];
  FolioStrings get strings => FolioStrings(widget.lang);

  FolioDoc get doc => widget.doc;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: doc.title);
    _body = HighlightController(text: doc.body);
    _body.addListener(_typewriterScroll);
    _lastBody = doc.body;
    _saveState = strings.saved;
    if (doc.title == 'Untitled' && strings.ml) {
      _title.text = strings.untitled;
    }
    _loadPhoto();
    _loadDesignAssets();
  }

  Future<void> _loadPhoto() async {
    final image = await decodePhoto(doc);
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() {
      _photoImage?.dispose();
      _photoImage = image;
    });
  }

  Future<void> _loadDesignAssets() async {
    final fonts = await widget.store.customFonts();
    final templates = await widget.store.templates();
    if (!mounted) return;
    setState(() {
      _customFonts = fonts;
      _templates = templates;
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _photoImage?.dispose();
    _title.dispose();
    _body.removeListener(_typewriterScroll);
    _body.dispose();
    _bodyScroll.dispose();
    super.dispose();
  }

  /// Typewriter scrolling: keep the cursor line near the middle of
  /// the writing area (estimated from line count, smooth animated).
  void _typewriterScroll() {
    if (!_typewriter || _preview || !_bodyScroll.hasClients) return;
    final sel = _body.selection;
    if (!sel.isValid) return;
    final before = _body.text.substring(0, sel.start);
    final line = '\n'.allMatches(before).length;
    const lineHeight = 16 * 1.65;
    final viewport = _bodyScroll.position.viewportDimension;
    final target = (line * lineHeight - viewport / 2 + 60)
        .clamp(0.0, _bodyScroll.position.maxScrollExtent);
    if ((target - _bodyScroll.offset).abs() > lineHeight) {
      _bodyScroll.animateTo(target,
          duration: Duration(
              milliseconds: folioReducedMotion(context) ? 0 : 260),
          curve: Curves.easeOutCubic);
    }
  }

  void _jumpToOffset(int offset) {
    setState(() => _preview = false);
    final at = offset.clamp(0, _body.text.length);
    _body.selection = TextSelection.collapsed(offset: at);
    // Scroll so the target line is visible.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_bodyScroll.hasClients) return;
      final before = _body.text.substring(0, at);
      final line = '\n'.allMatches(before).length;
      final target = (line * 16 * 1.65 - 80)
          .clamp(0.0, _bodyScroll.position.maxScrollExtent);
      _bodyScroll.animateTo(target,
          duration: Duration(
              milliseconds: folioReducedMotion(context) ? 0 : 380),
          curve: Curves.easeOutCubic);
    });
  }

  void _changed({bool bodyChanged = false, bool forceUndo = false}) {
    if (bodyChanged && _body.text != _lastBody) {
      // Coalesce typing bursts into one undo step: snapshotting the
      // whole body on every keystroke made big books lag and ate
      // memory. Bulk operations force a snapshot (one undo each).
      final now = DateTime.now();
      if (forceUndo ||
          now.difference(_lastUndoSnapshot).inMilliseconds > 900) {
        _undo.add(_lastBody);
        if (_undo.length > 80) _undo.removeAt(0);
        _lastUndoSnapshot = now;
      }
      _redo.clear();
      _lastBody = _body.text;
    }
    doc.title = _title.text;
    doc.body = _body.text;
    final prefs = FolioPrefs.current;
    if (!prefs.autosave) {
      if (_saveState != strings.unsaved) {
        setState(() => _saveState = strings.unsaved);
      }
      return;
    }
    if (_saveState != strings.saving) {
      setState(() => _saveState = strings.saving);
    }
    _saveTimer?.cancel();
    _saveTimer = Timer(
        Duration(milliseconds: (prefs.autosaveSeconds * 1000).round()),
        _saveNow);
  }

  Future<void> _saveNow() async {
    try {
      doc.title = _title.text;
      doc.body = _body.text;
      await widget.store.save(doc);
      if (mounted) setState(() => _saveState = strings.saved);
    } catch (_) {
      if (mounted) setState(() => _saveState = strings.unsaved);
    }
  }

  void _applyBody(String text, {int? selection}) {
    _body.text = text;
    _body.selection = TextSelection.collapsed(
        offset: (selection ?? text.length).clamp(0, text.length));
    _changed(bodyChanged: true, forceUndo: true);
    if (mounted) setState(() {});
  }

  void _doUndo() {
    if (_undo.isEmpty) return;
    _redo.add(_body.text);
    final text = _undo.removeLast();
    _lastBody = text;
    _body.text = text;
    doc.body = text;
    _changed();
    setState(() {});
  }

  void _doRedo() {
    if (_redo.isEmpty) return;
    _undo.add(_body.text);
    final text = _redo.removeLast();
    _lastBody = text;
    _body.text = text;
    doc.body = text;
    _changed();
    setState(() {});
  }

  void _insert(String snippet) {
    doc.syntax = true;
    final sel = _body.selection;
    final text = _body.text;
    final at = sel.isValid ? sel.start : text.length;
    final prefix = at > 0 && !text.substring(0, at).endsWith('\n') ? '\n' : '';
    _applyBody(text.replaceRange(at, sel.isValid ? sel.end : at,
        '$prefix$snippet'));
  }

  /// Wrap/toggle inline formatting on the current selection.
  void _wrap(String left, String right, String placeholder) {
    doc.syntax = true; // formatting implies Markdown shortcuts on
    final sel = _body.selection;
    final start = sel.isValid ? sel.start : _body.text.length;
    final end = sel.isValid ? sel.end : start;
    final result =
        wrapSelection(_body.text, start, end, left, right,
            placeholder: placeholder);
    _body.text = result.text;
    _body.selection =
        TextSelection(baseOffset: result.start, extentOffset: result.end);
    _changed(bodyChanged: true, forceUndo: true);
    setState(() {});
  }

  /// Toggle a line format (heading/quote/list/alignment).
  void _lineFormat(String prefix, {List<String> alternatives = const []}) {
    doc.syntax = true;
    final sel = _body.selection;
    final at = sel.isValid ? sel.start : _body.text.length;
    final result =
        toggleLinePrefix(_body.text, at, prefix, alternatives: alternatives);
    _applyBody(result.text, selection: result.offset);
  }

  String get _fileBase {
    final now = DateTime.now();
    final date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final pattern = FolioPrefs.current.filenamePattern
        .replaceAll('{title}', doc.title)
        .replaceAll('{date}', date);
    return safeFileBase(pattern);
  }

  bool _exporting = false;

  /// Printable (exact-look) bytes with honest fallback: if page
  /// rendering fails, use the searchable exporter and say so.
  Future<(Uint8List, bool)> _pdfBytes(
      void Function(int done, int total) onProgress) async {
    try {
      final meta = await widget.store.readMeta();
      final dpi = (meta['exportDpi'] as num?)?.toInt() ?? 200;
      return (
        await buildExactPdf(doc, onProgress: onProgress, dpi: dpi),
        true
      );
    } catch (_) {
      return (await buildPdf(doc, onProgress: onProgress), false);
    }
  }

  Future<void> _export(String kind) async {
    if (_exporting) return;
    _exporting = true;
    final progress = ValueNotifier<(int, int)>((0, _totalPages));
    var progressOpen = false;
    void closeProgress() {
      if (progressOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      progressOpen = false;
    }

    try {
      final needsRender =
          kind == 'pdf' || kind == 'pdfSearchable' || kind == 'print';
      if (needsRender) {
        progressOpen = true;
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            content: ValueListenableBuilder<(int, int)>(
              valueListenable: progress,
              builder: (context, value, _) {
                final (done, total) = value;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings.preparingPdf,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                      value: total <= 0 ? null : done / total,
                      color: folioAccent,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    const SizedBox(height: 12),
                    Text(strings.renderingPage(
                        done.clamp(0, total), total)),
                  ],
                );
              },
            ),
          ),
        );
        // Let the dialog paint before the heavy render starts.
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
      void report(int done, int total) => progress.value = (done, total);
      if (kind == 'print') {
        final (bytes, exact) = await _pdfBytes(report);
        closeProgress();
        final ok = await FolioFiles.printPdf(_fileBase, bytes);
        if (!ok) {
          _snack(strings.printFailed);
        } else if (!exact) {
          _snack(strings.printSearchableNote);
        }
        return;
      }
      final Uint8List bytes;
      final String name;
      final String mime;
      var exact = true;
      if (kind == 'pdf') {
        (bytes, exact) = await _pdfBytes(report);
        name = '$_fileBase.pdf';
        mime = 'application/pdf';
      } else if (kind == 'pdfSearchable') {
        bytes = await buildPdf(doc, onProgress: report);
        name = '$_fileBase.pdf';
        mime = 'application/pdf';
      } else if (kind == 'template') {
        // Save the design as a reusable template in the app, and
        // export it as a .folio.json template file (design only).
        await widget.store.saveTemplate(
            doc.title.trim().isEmpty ? strings.template : doc.title, doc);
        await _loadDesignAssets();
        final templateDoc = FolioDoc.fromDocMap(doc.id, doc.toDocMap())
          ..body = ''
          ..trashed = false;
        bytes = Uint8List.fromList(utf8.encode(templateDoc.backupJson()));
        name = '$_fileBase-template.folio.json';
        mime = 'application/json';
      } else if (kind == 'txt') {
        bytes = Uint8List.fromList(utf8.encode(doc.body));
        name = '$_fileBase.txt';
        mime = 'text/plain';
      } else {
        bytes = Uint8List.fromList(utf8.encode(doc.backupJson()));
        name = '$_fileBase.folio.json';
        mime = 'application/json';
      }
      closeProgress();
      if (!mounted) return;
      if (!exact) _snack(strings.exactRenderFallback);
      if (kind == 'template') showSuccessSnack(context, strings.templateSaved);
      final action = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.50)
            : Colors.black.withValues(alpha: 0.16),
        sheetAnimationStyle: folioSheetAnimation,
        builder: (context) => GlassSheet(
          heading: name,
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
      if (action == 'save') {
        // Success only after native write + byte verification.
        final savedName = await FolioFiles.saveFile(name, mime, bytes);
        if (!mounted) return;
        if (savedName == null) {
          _snack(strings.saveCancelled);
        } else {
          showSuccessSnack(context, strings.savedFileNamed(savedName));
        }
      } else if (action == 'share') {
        final ok = await FolioFiles.shareFile(name, mime, bytes);
        if (!ok && mounted) _snack(strings.shareFailed);
      }
    } catch (e) {
      closeProgress();
      if (mounted) _snack(strings.exportFailed(e));
    } finally {
      _exporting = false;
      // Dispose after the dialog exit animation finishes.
      Future<void>.delayed(
          const Duration(milliseconds: 450), progress.dispose);
    }
  }

  /// Text inspector: upload a file and append/replace the body.
  Future<void> _uploadIntoText(
      void Function(void Function()) update) async {
    try {
      final picked = await FolioFiles.pickFile();
      if (picked == null || !mounted) return;
      final name = picked['name'] as String? ?? strings.imported;
      final bytes = picked['bytes'] as Uint8List;
      final extracted = extractImportedText(name, bytes);
      if (!mounted) return;
      if (extracted.kind == ImportKind.docUnsupported) {
        _snack(strings.docUnsupported);
        return;
      }
      if (extracted.kind == ImportKind.unsupported) {
        _snack(strings.fileTypeUnsupported);
        return;
      }
      if (extracted.text.isEmpty) {
        if (extracted.kind == ImportKind.pdf) {
          final open = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(strings.pdfNoTextTitle),
              content: Text(strings.pdfNoTextBody),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(strings.cancel)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(strings.openInEditPdf)),
              ],
            ),
          );
          if (open == true && mounted) {
            final file = File('${widget.store.dir.path}/imported.pdf');
            await file.writeAsBytes(bytes, flush: true);
            if (!mounted) return;
            await Navigator.of(context).push(folioRoute(PdfEditorScreen(
              store: widget.store,
              name: name,
              path: file.path,
              size: bytes.length,
              lang: widget.lang,
            )));
          }
        } else {
          _snack(strings.fileEmpty);
        }
        return;
      }
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.uploadFromFile),
          content:
              Text(strings.uploadChoiceBody(name, extracted.text.length)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.cancel)),
            TextButton(
                onPressed: () => Navigator.pop(context, 'replace'),
                child: Text(strings.replace)),
            FilledButton(
                onPressed: () => Navigator.pop(context, 'append'),
                child: Text(strings.append)),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      if (choice == 'append') {
        final current = _body.text.trimRight();
        _applyBody(current.isEmpty
            ? extracted.text
            : '$current\n\n${extracted.text}');
        _snack(strings.textAdded);
      } else {
        _applyBody(extracted.text);
        _snack(strings.textReplaced);
      }
      update(() {});
      setState(() => _preview = false);
    } catch (e) {
      if (mounted) _snack(strings.importFailed(e));
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  int get _totalPages =>
      paginateMeasured(doc).length + (doc.cover ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    if (_page >= _totalPages) _page = _totalPages - 1;
    final focusActive = _focus && !_preview;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 0,
        // Title with Saving/Saved directly under it (user request),
        // tap the status to save now when autosave is off.
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _title,
              onChanged: (_) => _changed(),
              decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: strings.untitled),
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            GestureDetector(
              onTap: _saveNow,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: anim, child: child),
                  child: _saveState == strings.saved
                      ? PopIn(
                          key: const ValueKey('saved-check'),
                          child: Icon(Icons.check_circle,
                              size: 13, color: folioAccent))
                      : const SizedBox(key: ValueKey('no-check'), width: 13),
                ),
                const SizedBox(width: 4),
                Text(
                    FolioPrefs.current.autosave
                        ? _saveState
                        : '$_saveState · ${strings.saveNow}',
                    style: const TextStyle(
                        fontSize: 11.5, color: Color(0xFF636366))),
              ]),
            ),
          ],
        ),
        actions: [
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _undo.isEmpty ? null : _doUndo,
                  icon: const Icon(Icons.undo),
                  tooltip: strings.undo)),
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _redo.isEmpty ? null : _doRedo,
                  icon: const Icon(Icons.redo),
                  tooltip: strings.redo)),
          // Split Export: tap runs the Settings default export,
          // the chevron opens every export kind.
          Container(
            height: 42,
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
            decoration: BoxDecoration(
                color: folioAccent,
                borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Pressable(
                scale: 0.94,
                onTap: () => _export(FolioPrefs.current.defaultExport),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                  child: Text(strings.export,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: strings.export,
                onSelected: _export,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                iconSize: 20,
                icon: const Icon(Icons.arrow_drop_down,
                    color: Colors.white, size: 20),
                itemBuilder: (_) => [
                  _exportItem('pdf', Icons.picture_as_pdf_outlined,
                      strings.exportPrintablePdf),
                  _exportItem('pdfSearchable', Icons.text_snippet_outlined,
                      strings.exportSearchablePdf),
                  _exportItem(
                      'print', Icons.print_outlined, strings.print),
                  const PopupMenuDivider(),
                  _exportItem('template',
                      Icons.dashboard_customize_outlined,
                      strings.exportTemplate),
                  _exportItem('txt', Icons.description_outlined,
                      strings.exportTxt),
                  _exportItem('backup', Icons.backup_outlined,
                      strings.backUpProject),
                ],
              ),
            ]),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!focusActive)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
              child: _modeCapsule(context),
            ),
          Expanded(child: _preview ? _previewBody() : _writeBody()),
          if (_preview) _pageControls(),
        ],
      ),
      floatingActionButton: focusActive
          ? FloatingActionButton.small(
              onPressed: () => setState(() => _focus = false),
              backgroundColor: folioAccent,
              foregroundColor: Colors.white,
              tooltip: strings.exitFocus,
              child: const Icon(Icons.fullscreen_exit),
            )
          : null,
      bottomNavigationBar: focusActive
          ? null
          : SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Glass(
            radius: 99,
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                for (final (i, item) in [
                  (Icons.text_fields, strings.text),
                  (Icons.palette_outlined, strings.design),
                  (Icons.description_outlined, strings.page),
                  (Icons.image_outlined, strings.cover),
                  (Icons.tune, strings.details),
                ].indexed)
                  Expanded(child: _navItem(context, i, item.$1, item.$2)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _exportItem(
      String value, IconData icon, String label) {
    return PopupMenuItem(
      value: value,
      child: Row(children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ]),
    );
  }

  Widget _modeCapsule(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget segment(bool value, IconData icon, String label) {
      final selected = _preview == value;
      return Expanded(
        child: Pressable(
          onTap: () => setState(() => _preview = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected
                  ? (dark
                      ? Colors.white.withValues(alpha: 0.18)
                      : const Color(0xFFDEDDE3))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 7),
                Text(label,
                    style: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500)),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFECECF0),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(children: [
        segment(false, Icons.edit_outlined, strings.write),
        segment(true, Icons.visibility_outlined, strings.preview),
      ]),
    );
  }

  Widget _navItem(
      BuildContext context, int index, IconData icon, String label) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selected = _inspectorIndex == index;
    return Pressable(
      onTap: () {
        setState(() => _inspectorIndex = index);
        _openInspector(index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? (dark
                  ? Colors.white.withValues(alpha: 0.16)
                  : const Color(0xFFDEDDE3).withValues(alpha: 0.85))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _writeBody() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: TextField(
        controller: _body,
        scrollController: _bodyScroll,
        onChanged: (_) => _changed(bodyChanged: true),
        expands: true,
        maxLines: null,
        textAlignVertical: TextAlignVertical.top,
        style: TextStyle(
          fontFamily: doc.bodyFontFamily,
          fontFamilyFallback: [doc.malayalamFamily],
          fontSize: 16,
          height: 1.65,
        ),
        decoration: InputDecoration(
          hintText:
              doc.syntax ? strings.writeHintSyntax : strings.writeHint,
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(26),
              borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.all(22),
        ),
      ),
    );
  }

  Widget _pageControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _page > 0
                      ? () => setState(() {
                            _pageDirection = -1;
                            _page--;
                          })
                      : null,
                  icon: const Icon(Icons.chevron_left))),
          // Tap the page indicator to jump to any page.
          Pressable(
            scale: 0.92,
            onTap: _jumpToPageDialog,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(99),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                transitionBuilder: (child, anim) =>
                    FadeTransition(opacity: anim, child: child),
                child: Text('${_page + 1} / $_totalPages',
                    key: ValueKey(_page),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          Pressable(
              scale: 0.88,
              child: IconButton(
                  onPressed: _page < _totalPages - 1
                      ? () => setState(() {
                            _pageDirection = 1;
                            _page++;
                          })
                      : null,
                  icon: const Icon(Icons.chevron_right))),
          const SizedBox(width: 12),
          IconButton(
              onPressed: () =>
                  setState(() => _zoom = (_zoom - 0.25).clamp(0.5, 3)),
              icon: const Icon(Icons.remove)),
          TextButton(
            onPressed: () => setState(() => _zoom = 1),
            child: Text('${(_zoom * 100).round()}%'),
          ),
          IconButton(
              onPressed: () =>
                  setState(() => _zoom = (_zoom + 0.25).clamp(0.5, 3)),
              icon: const Icon(Icons.add)),
        ],
      ),
    );
  }

  Future<void> _jumpToPageDialog() async {
    var target = _page + 1;
    final controller = TextEditingController(text: '$target');
    final chosen = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(strings.goToPage),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                autofocus: true,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                    suffixText: '/ $_totalPages', border: InputBorder.none),
                onChanged: (v) {
                  final parsed = int.tryParse(v);
                  if (parsed != null) {
                    setDialog(
                        () => target = parsed.clamp(1, _totalPages));
                  }
                },
                onSubmitted: (_) => Navigator.pop(context, target),
              ),
              if (_totalPages > 1)
                Slider(
                  value: target.toDouble(),
                  min: 1,
                  max: _totalPages.toDouble(),
                  divisions: _totalPages - 1,
                  activeColor: folioAccent,
                  onChanged: (v) => setDialog(() {
                    target = v.round();
                    controller.text = '$target';
                  }),
                ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(context, target),
                child: Text(strings.go)),
          ],
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() {
        _pageDirection = chosen - 1 >= _page ? 1 : -1;
        _page = (chosen - 1).clamp(0, _totalPages - 1);
      });
    }
  }

  Widget _previewBody() {
    return LayoutBuilder(builder: (context, constraints) {
      final scale = (constraints.maxWidth - 32) / doc.pageWidth * _zoom;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              width: doc.pageWidth * scale,
              height: doc.pageHeight * scale,
              decoration: BoxDecoration(
                color: docColor(doc.bg),
                borderRadius: BorderRadius.circular(4),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 18)
                ],
              ),
              child: GestureDetector(
                onPanUpdate: (doc.cover &&
                        _page == 0 &&
                        (doc.art == 'PhotoFull' ||
                            doc.art == 'PhotoLower'))
                    ? (details) {
                        setState(() {
                          doc.photoX = (doc.photoX +
                                  details.delta.dx / (120 * scale))
                              .clamp(-1, 1);
                          doc.photoY = (doc.photoY +
                                  details.delta.dy / (120 * scale))
                              .clamp(-1, 1);
                        });
                        _changed();
                      }
                    : null,
                child: AnimatedSwitcher(
                  duration: Duration(
                      milliseconds:
                          folioReducedMotion(context) ? 0 : 340),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) {
                    final slide = Tween<Offset>(
                      begin: Offset(0.045 * _pageDirection, 0),
                      end: Offset.zero,
                    ).animate(anim);
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(position: slide, child: child),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey('preview-page-$_page'),
                    child: CustomPaint(
                    key: ValueKey(
                        '${doc.updatedAt}-${doc.photoX}-${doc.photoY}'),
                    size: Size(
                        doc.pageWidth * scale, doc.pageHeight * scale),
                    painter: FolioPagePainter(
                      doc: doc,
                      page: _page,
                      totalPages: _totalPages,
                      scale: scale,
                      photo: _photoImage,
                    ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  void _openInspector(int index) {
    folioHaptic();
    if (index == 3) {
      // Cover editing: keep the preview page in view above the sheet.
      setState(() {
        _preview = true;
        if (doc.cover) _page = 0;
      });
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.black.withValues(alpha: 0.50)
          : Colors.black.withValues(alpha: 0.16),
      sheetAnimationStyle: folioSheetAnimation,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          void update(void Function() fn) {
            fn();
            _changed();
            setSheet(() {});
            setState(() {});
          }

          return DraggableScrollableSheet(
            expand: false,
            // Cover opens at half height and stays there while
            // adjusting; only the user's drag expands it.
            initialChildSize: index == 3 ? 0.5 : (index == 0 ? 0.8 : 0.62),
            minChildSize: 0.35,
            maxChildSize: 0.92,
            snap: index == 3,
            snapSizes: index == 3 ? const [0.5, 0.92] : null,
            builder: (context, controller) => GlassSheet(
              heading: [
                strings.text,
                strings.design,
                strings.page,
                strings.cover,
                strings.details
              ][index],
              controller: controller,
              children: [
                for (final (i, field)
                    in _inspectorFields(index, update).indexed)
                  Entrance(index: i, child: field),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _toolLabel(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(title.toUpperCase(),
            style: const TextStyle(
                fontSize: 12,
                letterSpacing: 1.2,
                color: Color(0xFF636366),
                fontWeight: FontWeight.w700)),
      );

  /// Docs/Word-familiar format button, Folio glass style.
  Widget _toolButton(String glyph, String tooltip, VoidCallback onTap,
      {bool bold = false,
      bool italic = false,
      bool underline = false,
      bool strike = false,
      bool highlight = false,
      double fontSize = 16}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Pressable(
        scale: 0.9,
        onTap: onTap,
        child: Container(
          width: 46,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: dark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(glyph,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                fontStyle: italic ? FontStyle.italic : FontStyle.normal,
                decoration: underline
                    ? TextDecoration.underline
                    : strike
                        ? TextDecoration.lineThrough
                        : null,
                backgroundColor: highlight
                    ? const Color(0xFFFFF59D).withValues(alpha: 0.9)
                    : null,
              )),
        ),
      ),
    );
  }

  Widget _alignButton(IconData icon, String tooltip, VoidCallback onTap) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Tooltip(
        message: tooltip,
        child: Pressable(
          scale: 0.9,
          onTap: onTap,
          child: Container(
            width: 46,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _toolChip(IconData icon, String label, VoidCallback onTap) {
    return Pressable(
      scale: 0.94,
      child: ActionChip(
        avatar: Icon(icon, size: 17),
        label: Text(label),
        onPressed: onTap,
      ),
    );
  }

  List<Widget> _inspectorFields(
      int index, void Function(void Function()) update) {
    switch (index) {
      case 0:
        // Writing studio: Insert / Format / Tools, Docs-familiar,
        // Folio style, short labels only — no explanation text.
        final sel = _body.selection;
        final cursor = sel.isValid ? sel.start : _body.text.length;
        return [
          _toolLabel(strings.insert),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _toolButton('H1', strings.heading1,
                () => _lineFormat('# ', alternatives: const ['## ', '### '])),
            _toolButton('H2', strings.heading2,
                () => _lineFormat('## ', alternatives: const ['# ', '### '])),
            _toolButton('H3', strings.heading3,
                () => _lineFormat('### ', alternatives: const ['# ', '## '])),
            _toolButton('"', strings.quote, () => _lineFormat('> ')),
            _toolButton('•', strings.bulletList, () => _lineFormat('- ')),
            _toolButton(
                '1.', strings.numberedList, () => _lineFormat('1. ')),
            _toolButton('—', strings.pageBreak, () => _insert('---\n')),
            _toolButton('§', strings.sectionBreak, () => _insert('===\n')),
            _toolButton('◆', strings.chapterBreak, () => _insert('***\n')),
          ]),
          const SizedBox(height: 14),
          _toolLabel(strings.format),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _toolButton('B', strings.bold,
                () => _wrap('**', '**', strings.bold.toLowerCase()),
                bold: true),
            _toolButton('I', strings.italic,
                () => _wrap('*', '*', strings.italic.toLowerCase()),
                italic: true),
            _toolButton('U', strings.underline,
                () => _wrap('++', '++', strings.underline.toLowerCase()),
                underline: true),
            _toolButton('S', strings.strikethrough,
                () => _wrap('~~', '~~', strings.strikethrough.toLowerCase()),
                strike: true),
            _toolButton('H', strings.highlight,
                () => _wrap('==', '==', strings.highlight.toLowerCase()),
                highlight: true),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 0, runSpacing: 8, children: [
            _alignButton(Icons.format_align_left, strings.left,
                () => _lineFormat('@left ',
                    alternatives: const ['@center ', '@right '])),
            _alignButton(Icons.format_align_center, strings.center,
                () => _lineFormat('@center ',
                    alternatives: const ['@left ', '@right '])),
            _alignButton(Icons.format_align_right, strings.right,
                () => _lineFormat('@right ',
                    alternatives: const ['@left ', '@center '])),
            const SizedBox(width: 6),
            for (final (scale, label) in [
              (0.85, strings.sizeSmall),
              (1.0, strings.sizeNormal),
              (1.25, strings.sizeLarge),
              (1.5, strings.sizeExtraLarge),
            ])
              _toolButton(
                  scale == 1.0 ? 'A' : 'A${scale < 1 ? '−' : '+'}', label,
                  () => _wrap('{size:$scale|', '}', strings.text),
                  fontSize: 13 + scale * 4),
          ]),
          const SizedBox(height: 10),
          Wrap(
            spacing: 0,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(strings.textColour),
            ),
            for (final hex in const [
              '#ED5325',
              '#0B6BCB',
              '#1D7A5F',
              '#8052CF',
              '#C2185B',
              '#8A6D00',
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Pressable(
                  scale: 0.85,
                  onTap: () =>
                      _wrap('{color:$hex|', '}', strings.text),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: docColor(hex),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black26),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _toolLabel(strings.tools),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _toolChip(Icons.search, strings.findReplace, () {
              Navigator.of(context).pop();
              showFindReplaceSheet(
                context,
                strings: strings,
                getText: () => _body.text,
                onApply: (text, {selection}) =>
                    _applyBody(text, selection: selection),
                onHighlight: (matches, current) {
                  _body.matches = matches;
                  _body.currentMatch = current;
                  if (mounted) setState(() {});
                },
                onJump: (start, end) {
                  _body.selection =
                      TextSelection(baseOffset: start, extentOffset: end);
                  _jumpToOffset(start);
                  _body.selection =
                      TextSelection(baseOffset: start, extentOffset: end);
                },
              );
            }),
            _toolChip(Icons.auto_stories_outlined, strings.chapters, () {
              Navigator.of(context).pop();
              showChaptersSheet(
                context,
                strings: strings,
                getText: () => _body.text,
                onApply: (text, {selection}) =>
                    _applyBody(text, selection: selection),
                onJump: _jumpToOffset,
                startOnOutline: false,
              );
            }),
            _toolChip(Icons.list_alt_outlined, strings.outline, () {
              Navigator.of(context).pop();
              showChaptersSheet(
                context,
                strings: strings,
                getText: () => _body.text,
                onApply: (text, {selection}) =>
                    _applyBody(text, selection: selection),
                onJump: _jumpToOffset,
                startOnOutline: true,
              );
            }),
            _toolChip(Icons.upload_file_outlined, strings.uploadFromFile,
                () => _uploadIntoText(update)),
          ]),
          const SizedBox(height: 14),
          _toolLabel(strings.chunks),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _toolChip(Icons.arrow_upward, strings.moveUp, () {
              final r = moveChunk(_body.text, cursor, -1);
              _applyBody(r.text, selection: r.offset);
              update(() {});
            }),
            _toolChip(Icons.arrow_downward, strings.moveDown, () {
              final r = moveChunk(_body.text, cursor, 1);
              _applyBody(r.text, selection: r.offset);
              update(() {});
            }),
            _toolChip(Icons.copy_outlined, strings.duplicateBlock, () {
              final r = duplicateChunk(_body.text, cursor);
              _applyBody(r.text, selection: r.offset);
              update(() {});
            }),
            _toolChip(Icons.delete_outline, strings.deleteBlock, () {
              final r = deleteChunk(_body.text, cursor);
              _applyBody(r.text, selection: r.offset);
              update(() {});
            }),
            _toolChip(Icons.call_split, strings.splitHere, () {
              final r = splitChunk(_body.text, cursor);
              _applyBody(r.text, selection: r.offset);
              update(() {});
            }),
            _toolChip(Icons.merge_type, strings.mergeNext, () {
              final r = mergeChunkWithNext(_body.text, cursor);
              _applyBody(r.text, selection: r.offset);
              update(() {});
            }),
          ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.focusMode),
            value: _focus,
            onChanged: (v) {
              folioHaptic();
              setState(() => _focus = v);
              update(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.typewriter),
            value: _typewriter,
            onChanged: (v) {
              folioHaptic();
              setState(() => _typewriter = v);
              update(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.markdownShortcuts),
            value: doc.syntax,
            onChanged: (v) {
              folioHaptic();
              update(() => doc.syntax = v);
            },
          ),
          Text(strings.wordsChars(wordCount(doc.body), doc.body.length),
              style: const TextStyle(color: Color(0xFF636366))),
        ];
      case 1:
        final ratio = contrastRatio(doc.ink, doc.bg);
        return [
          Text(strings.themes,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.1,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (var i = 0; i < folioThemes.length; i++)
                Pressable(
                  scale: 0.97,
                  onTap: () => update(() => doc.applyTheme(i)),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: docColor(folioThemes[i].bg),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: doc.theme == i
                            ? folioAccent
                            : Colors.black12,
                        width: doc.theme == i ? 2.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Aa',
                            style: TextStyle(
                                fontSize: 26,
                                color: docColor(folioThemes[i].ink),
                                fontFamily: folioThemes[i].font)),
                        Text(strings.themeName(i),
                            style: TextStyle(
                                color: docColor(folioThemes[i].ink))),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          _dropdown(
              strings.bodyFont,
              doc.font,
              [
                'Lora',
                'DM',
                for (final f in _customFonts) 'custom:${f['key']}',
              ],
              (v) => update(() => doc.font = v),
              labels: {
                'Lora': 'Lora',
                'DM': 'DM Sans',
                for (final f in _customFonts)
                  'custom:${f['key']}': f['name'] as String? ?? strings.custom,
              }),
          _dropdown(
              strings.titleHeadings,
              doc.heading,
              [
                'Match body',
                'Lora',
                'DM',
                for (final f in _customFonts) 'custom:${f['key']}',
              ],
              (v) => update(() => doc.heading = v),
              labels: {
                'Match body': strings.matchBody,
                'Lora': 'Lora',
                'DM': 'DM Sans',
                for (final f in _customFonts)
                  'custom:${f['key']}': f['name'] as String? ?? strings.custom,
              }),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await FolioFiles.pickFile();
              if (picked == null) return;
              final name = picked['name'] as String? ?? strings.font;
              if (!RegExp(r'\.(ttf|otf)$', caseSensitive: false)
                  .hasMatch(name)) {
                _snack(strings.chooseFontFile);
                return;
              }
              try {
                final key = await widget.store.addCustomFont(
                    name, picked['bytes'] as Uint8List);
                await _loadDesignAssets();
                update(() => doc.font = 'custom:$key');
              } catch (e) {
                _snack(strings.fontImportFailed(e));
              }
            },
            icon: const Icon(Icons.font_download_outlined),
            label: Text(strings.addCustomFont),
          ),
          const SizedBox(height: 14),
          Text(strings.templates,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (presetIndex, preset) in const [
              (0, 13.0, 1.9),
              (3, 12.0, 1.6),
              (1, 12.5, 1.7),
              (2, 12.0, 1.65),
            ].indexed)
              Pressable(
                scale: 0.94,
                child: ActionChip(
                label: Text(strings.presetName(presetIndex)),
                onPressed: () => update(() {
                  doc.applyTheme(preset.$1);
                  doc.size = preset.$2;
                  doc.leading = preset.$3;
                }),
                ),
              ),
            for (final template in _templates)
              Pressable(
                scale: 0.94,
                child: ActionChip(
                label: Text(template['name'] as String? ?? strings.template),
                onPressed: () {
                  final map = template['doc'];
                  if (map is! Map) return;
                  final design = FolioDoc.fromDocMap(
                      doc.id, Map<String, dynamic>.from(map));
                  update(() {
                    doc.theme = design.theme;
                    doc.bg = design.bg;
                    doc.ink = design.ink;
                    doc.accent = design.accent;
                    doc.font = design.font;
                    doc.heading = design.heading;
                    doc.ml = design.ml;
                    doc.size = design.size;
                    doc.leading = design.leading;
                    doc.gap = design.gap;
                    doc.align = design.align;
                    doc.scale = design.scale;
                    doc.margin = design.margin;
                    doc.format = design.format;
                    doc.orientation = design.orientation;
                  });
                },
                ),
              ),
          ]),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final controller = TextEditingController();
              final name = await showDialog<String>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(strings.saveDesignTemplate),
                  content: TextField(
                      controller: controller,
                      autofocus: true,
                      decoration:
                          InputDecoration(hintText: strings.templateName)),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(strings.cancel)),
                    FilledButton(
                        onPressed: () =>
                            Navigator.pop(context, controller.text.trim()),
                        child: Text(strings.save)),
                  ],
                ),
              );
              if (name != null && name.isNotEmpty) {
                await widget.store.saveTemplate(name, doc);
                await _loadDesignAssets();
                update(() {});
                showSuccessSnack(context, strings.templateSaved);
              }
            },
            icon: const Icon(Icons.bookmark_add_outlined),
            label: Text(strings.saveCurrentDesignTemplate),
          ),
          _dropdown(strings.malayalamFallback, doc.ml,
              const ['Serif', 'Sans'], (v) => update(() => doc.ml = v),
              labels: {'Serif': strings.serif, 'Sans': strings.sans}),
          _slider(strings.textSize, doc.size, 8, 32, 'pt',
              (v) => update(() => doc.size = v)),
          _slider(strings.lineSpacing, doc.leading, 1.2, 2.4, '',
              (v) => update(() => doc.leading = v)),
          _slider(strings.paragraphSpacing, doc.gap, 0, 28, 'pt',
              (v) => update(() => doc.gap = v)),
          _slider(strings.headingScale, doc.scale, 1.1, 3, '',
              (v) => update(() => doc.scale = v)),
          _dropdown(strings.alignment, doc.align,
              const ['Left', 'Center', 'Right'],
              (v) => update(() => doc.align = v),
              labels: {
                'Left': strings.left,
                'Center': strings.center,
                'Right': strings.right
              }),
          const SizedBox(height: 8),
          Text(strings.colors,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          _colorField(strings.paper, doc.bg, (v) => update(() => doc.bg = v)),
          _colorField(strings.ink, doc.ink, (v) => update(() => doc.ink = v)),
          _colorField(
              strings.accent, doc.accent, (v) => update(() => doc.accent = v)),
          Text(ratio >= 4.5
              ? strings.contrastGood(ratio.toStringAsFixed(1))
              : strings.contrastLow(ratio.toStringAsFixed(1))),
        ];
      case 2:
        final dims = pageSizes[doc.format]!;
        return [
          _dropdown(strings.paperSize, doc.format, pageSizes.keys.toList(),
              (v) => update(() => doc.format = v),
              labels: {
                for (final f in pageSizes.keys) f: strings.pageFormatName(f)
              }),
          Text('${dims[0].round()} × ${dims[1].round()} pt'),
          _dropdown(strings.orientation, doc.orientation,
              const ['Portrait', 'Landscape'],
              (v) => update(() => doc.orientation = v),
              labels: {
                'Portrait': strings.portrait,
                'Landscape': strings.landscape
              }),
          _slider(strings.pageMargins, doc.margin, 32, 90, 'pt',
              (v) => update(() => doc.margin = v)),
        ];
      case 3:
        // Cover editor lives inside this project's Cover section:
        // upload + placement/scale/X/Y/crop, live in Preview.
        final isPhoto = doc.art == 'PhotoFull' || doc.art == 'PhotoLower';
        return [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.includeCover),
            value: doc.cover,
            onChanged: (v) {
              folioHaptic();
              update(() => doc.cover = v);
            },
          ),
          if (!doc.cover)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(strings.enableCoverPhoto,
                  style: const TextStyle(color: Color(0xFF636366))),
            ),
          _dropdown(
              strings.artwork,
              doc.art,
              const ['Mountains', 'Plain', 'PhotoFull', 'PhotoLower'],
              (v) => update(() => doc.art = v),
              enabled: doc.cover,
              labels: {
                'Mountains': strings.mountains,
                'Plain': strings.plain,
                'PhotoFull': strings.photoFull,
                'PhotoLower': strings.photoLower,
              }),
          const SizedBox(height: 6),
          Text(strings.customCoverImage,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (doc.hasPhoto && _photoImage != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: RawImage(
                  image: _photoImage, height: 150, fit: BoxFit.cover),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: !doc.cover
                    ? null
                    : () async {
                  final picked = await FolioFiles.pickImage();
                  if (picked == null) return;
                  final name = picked['name'] as String? ?? 'cover.jpg';
                  final bytes = picked['bytes'] as Uint8List;
                  if (bytes.length > 12 * 1024 * 1024) {
                    _snack(strings.imageTooLarge);
                    return;
                  }
                  doc.photo = photoDataUrl(name, bytes);
                  if (!isPhoto) doc.art = 'PhotoFull';
                  await _loadPhoto();
                        update(() {});
                        setState(() => _preview = true);
                      },
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(doc.hasPhoto
                    ? strings.replaceCoverImage
                    : strings.uploadCoverImage),
              ),
            ),
            if (doc.hasPhoto) ...[
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: !doc.cover
                    ? null
                    : () {
                        update(() {
                          doc.photo = '';
                          if (isPhoto) doc.art = 'Mountains';
                        });
                        _loadPhoto();
                      },
                child: Text(strings.remove),
              ),
            ],
          ]),
          if (isPhoto && doc.hasPhoto) ...[
            const SizedBox(height: 6),
            Text(strings.dragCoverHint),
            _slider(strings.photoScale, doc.photoScale, 0.5, 3, '×',
                (v) => update(() => doc.photoScale = v), enabled: doc.cover),
            _slider(strings.photoX, doc.photoX, -1, 1, '',
                (v) => update(() => doc.photoX = v), enabled: doc.cover),
            _slider(strings.photoY, doc.photoY, -1, 1, '',
                (v) => update(() => doc.photoY = v), enabled: doc.cover),
            _slider(strings.cropLeft, doc.photoCropL, 0, 0.45, '',
                (v) => update(() => doc.photoCropL = v), enabled: doc.cover),
            _slider(strings.cropRight, doc.photoCropR, 0, 0.45, '',
                (v) => update(() => doc.photoCropR = v), enabled: doc.cover),
            _slider(strings.cropTop, doc.photoCropT, 0, 0.45, '',
                (v) => update(() => doc.photoCropT = v), enabled: doc.cover),
            _slider(strings.cropBottom, doc.photoCropB, 0, 0.45, '',
                (v) => update(() => doc.photoCropB = v), enabled: doc.cover),
            _slider(strings.darkOverlay, doc.photoOverlay, 0, 0.8, '',
                (v) => update(() => doc.photoOverlay = v), enabled: doc.cover),
            TextButton(
              onPressed: !doc.cover ? null : () => update(() {
                doc.photoScale = 1;
                doc.photoX = 0;
                doc.photoY = 0;
                doc.photoCropL = 0;
                doc.photoCropT = 0;
                doc.photoCropR = 0;
                doc.photoCropB = 0;
                doc.photoOverlay = 0.25;
              }),
              child: Text(strings.resetPhotoEditing),
            ),
          ],
          _textField(strings.title, doc.title, (v) {
            _title.text = v;
            update(() => doc.title = v);
          }),
          _textField(strings.subtitle, doc.sub, (v) => update(() => doc.sub = v)),
          _textField(
              strings.author, doc.author, (v) => update(() => doc.author = v)),
          _slider(strings.titleSize, doc.titleSize, 24, 110, 'pt',
              (v) => update(() => doc.titleSize = v)),
          _dropdown(strings.position, doc.position,
              const ['Left', 'Center', 'Right'],
              (v) => update(() => doc.position = v),
              labels: {
                'Left': strings.left,
                'Center': strings.center,
                'Right': strings.right
              }),
        ];
      default:
        return [
          Text(strings.headerFooter,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          _textField(strings.runningHeader, doc.header,
              (v) => update(() => doc.header = v)),
          _textField(
              strings.footer, doc.footer, (v) => update(() => doc.footer = v)),
          Text(strings.templateTokensHint),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.pageNumbers),
            value: doc.numbers,
            onChanged: (v) {
              folioHaptic();
              update(() => doc.numbers = v);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.dividerLines),
            value: doc.rule,
            onChanged: (v) {
              folioHaptic();
              update(() => doc.rule = v);
            },
          ),
          _slider(strings.firstPageNumber, doc.start.toDouble(), 1, 100, '',
              (v) => update(() => doc.start = v.round())),
          _slider(strings.headerFooterSize, doc.footSize, 7, 14, 'pt',
              (v) => update(() => doc.footSize = v)),
          const Divider(),
          Text(strings.wordsCharsPages(
              wordCount(doc.body), doc.body.length, _totalPages)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _export('backup'),
            icon: const Icon(Icons.backup_outlined),
            label: Text(strings.backUpCurrentProject),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await FolioFiles.pickFile();
              if (picked == null) return;
              try {
                final backupText =
                    decodeTextBytes(picked['bytes'] as Uint8List);
                final restored = FolioDoc.fromBackup(
                    backupText, widget.store.newId());
                for (final font in FolioDoc.backupFonts(backupText)) {
                  try {
                    await widget.store.addCustomFont(
                        font['name'] as String? ?? strings.importedFont,
                        base64Decode(font['data'] as String));
                  } catch (_) {}
                }
                await widget.store.save(restored);
                if (mounted) {
                  Navigator.of(context).pop();
                  _snack(strings.restoredToLibrary(restored.title));
                }
              } catch (e) {
                if (mounted) _snack(strings.restoreFailed(e));
              }
            },
            icon: const Icon(Icons.restore),
            label: Text(strings.restoreFolioProject),
          ),
        ];
    }
  }

  Widget _dropdown(String label, String value, List<String> options,
      ValueChanged<String> onChanged,
      {Map<String, String>? labels, bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DropdownButtonFormField<String>(
        initialValue: options.contains(value) ? value : options.first,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final o in options)
            DropdownMenuItem(value: o, child: Text(labels?[o] ?? o)),
        ],
        onChanged: enabled
            ? (v) {
                if (v != null) onChanged(v);
              }
            : null,
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max,
      String unit, ValueChanged<double> onChanged,
      {bool enabled = true}) {
    return _FolioSlider(
      label: label,
      value: value,
      min: min,
      max: max,
      unit: unit,
      onChanged: onChanged,
      enabled: enabled,
    );
  }

  Widget _textField(
      String label, String value, ValueChanged<String> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextFormField(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        onChanged: onChanged,
      ),
    );
  }

  Widget _colorField(
      String label, String value, ValueChanged<String> onChanged) {
    const swatches = [
      '#f9f4e9', '#ffffff', '#1c293a', '#e4eddf', '#f2effc',
      '#22231f', '#f6f2e6', '#203c34', '#28243a', '#df5024',
      '#ed5325', '#ebad64', '#548466', '#8052cf', '#000000',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: docColor(value),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Colors.black26),
              ),
            ),
            const SizedBox(width: 10),
            Text('$label  $value'),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hex in swatches)
                Pressable(
                  scale: 0.88,
                  onTap: () => onChanged(hex),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: docColor(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: value == hex
                              ? folioAccent
                              : Colors.black26,
                          width: value == hex ? 2.5 : 1),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextFormField(
                key: ValueKey('$label$value'),
                initialValue: value,
                decoration: InputDecoration(
                    labelText: strings.customHex, hintText: '#RRGGBB'),
                onFieldSubmitted: (v) {
                  if (parseHexColor(v) != null) {
                    onChanged(v.startsWith('#') ? v : '#$v');
                  } else {
                    _snack(strings.enterColour);
                  }
                },
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Slider with thumb feedback: value label pops and the thumb grows
/// while dragging; a soft haptic marks grab and release.
class _FolioSlider extends StatefulWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final ValueChanged<double> onChanged;
  final bool enabled;
  const _FolioSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
    this.enabled = true,
  });
  @override
  State<_FolioSlider> createState() => _FolioSliderState();
}

class _FolioSliderState extends State<_FolioSlider> {
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final display = value == value.roundToDouble()
        ? '${value.round()}${widget.unit}'
        : '${value.toStringAsFixed(2)}${widget.unit}';
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(child: Text(widget.label)),
        AnimatedScale(
          scale: _dragging ? 1.18 : 1,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Text(display,
              style: TextStyle(
                  fontWeight:
                      _dragging ? FontWeight.w800 : FontWeight.w500,
                  color: _dragging ? folioAccent : null)),
        ),
        SizedBox(
          width: 170,
          child: SliderTheme(
            data: theme.sliderTheme.copyWith(
              thumbShape: RoundSliderThumbShape(
                  enabledThumbRadius: _dragging ? 14 : 11),
              overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: 22),
            ),
            child: Slider(
              value: value.clamp(widget.min, widget.max),
              min: widget.min,
              max: widget.max,
              onChangeStart: widget.enabled
                  ? (_) {
                      folioHaptic();
                      setState(() => _dragging = true);
                    }
                  : null,
              onChangeEnd: widget.enabled
                  ? (_) => setState(() => _dragging = false)
                  : null,
              onChanged: widget.enabled ? widget.onChanged : null,
            ),
          ),
        ),
      ]),
    );
  }
}
