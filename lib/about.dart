import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'main.dart' show FolioLogo;
import 'settings.dart';
import 'store.dart';
import 'ui_strings.dart';

/// About page: logo centred, about the app, features, version,
/// licence (AGPL-3.0) and About Developer. Easter eggs live here:
/// 7 logo taps, logo long-press word pills, version taps, and the
/// developer avatar coin flip. Finding 3 eggs unlocks the secret
/// Midnight Paper theme in Settings → Appearance.
class AboutScreen extends StatefulWidget {
  final String lang;
  final int docCount;
  final DocStore? store;
  final ValueChanged<FolioSettings>? onSettingsChanged;
  const AboutScreen({
    super.key,
    required this.lang,
    required this.docCount,
    this.store,
    this.onSettingsChanged,
  });
  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  int _logoTaps = 0;
  int _versionTaps = 0;
  bool _pillsOut = false;
  FolioStrings get strings => FolioStrings(widget.lang);

  Future<void> _foundEgg(String egg) async {
    final settings = FolioPrefs.current.copy();
    if (!settings.eggsFound.contains(egg)) {
      settings.eggsFound = [...settings.eggsFound, egg];
      widget.onSettingsChanged?.call(settings);
      if (settings.eggsFound.length == 3 && mounted) {
        showSuccessSnack(context, strings.secretThemeUnlocked);
      }
    }
  }

  void _tapLogo() {
    _logoTaps++;
    folioHaptic();
    if (_logoTaps >= 7) {
      _logoTaps = 0;
      _foundEgg('logo7');
      Navigator.of(context).push(folioRoute(_EasterEggScreen(
        lang: widget.lang,
      )));
    }
  }

  void _tapVersion() {
    _versionTaps++;
    folioHaptic();
    if (_versionTaps >= 5) {
      _versionTaps = 0;
      _foundEgg('version');
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FolioLogo(size: 72),
              const SizedBox(height: 16),
              Text(strings.toolsEdition,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w800)),
            ],
          ),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.save)),
          ],
        ),
      );
    } else {
      setState(() {});
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  Widget _link(IconData icon, String title, String url, String label) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(label),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () async {
        final ok = await FolioFiles.openUrl(url);
        if (!ok && mounted) _snack(strings.linkOpenFailed);
      },
      onLongPress: () async {
        await Clipboard.setData(ClipboardData(text: url));
        if (mounted) _snack(strings.linkCopied);
      },
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Padding(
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
          Glass(radius: 26, child: Column(children: children)),
        ],
      ),
    );
  }

  /// Word pills that spread out from behind the logo on long-press
  /// (Snippet Vault style), then settle back.
  Widget _logoWithPills() {
    const words = [
      'PDF', 'Edit', 'Extract', 'Merge', 'Sign', 'Malayalam',
      '✦', '◆', '●', '▲',
    ];
    final reduced = folioReducedMotion(context);
    return SizedBox(
      width: 320,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < words.length; i++)
            AnimatedSlide(
              offset: _pillsOut
                  ? Offset(
                      math.cos(i / words.length * 2 * math.pi) * 1.9,
                      math.sin(i / words.length * 2 * math.pi) * 1.15,
                    )
                  : Offset.zero,
              duration: Duration(milliseconds: reduced ? 0 : 620),
              curve: Curves.easeOutBack,
              child: AnimatedOpacity(
                opacity: _pillsOut ? 1 : 0,
                duration: Duration(milliseconds: reduced ? 0 : 380),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: FolioPrefs.current.accentColor
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                        color: FolioPrefs.current.accentColor
                            .withValues(alpha: 0.35)),
                  ),
                  child: Text(words[i],
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: FolioPrefs.current.accentColor)),
                ),
              ),
            ),
          GestureDetector(
            onTap: _tapLogo,
            onLongPress: () {
              _toolLongPress();
            },
            child: const FolioLogo(size: 104),
          ),
        ],
      ),
    );
  }

  void _toolLongPress() {
    folioHaptic();
    _foundEgg('pills');
    setState(() => _pillsOut = true);
    Future<void>.delayed(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _pillsOut = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    const featureIcons = [
      Icons.edit_note_outlined,
      Icons.palette_outlined,
      Icons.translate_outlined,
      Icons.picture_as_pdf_outlined,
      Icons.auto_stories_outlined,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(strings.about)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const SizedBox(height: 6),
          Center(child: _logoWithPills()),
          const Text('Folio — PDF Studio',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: _tapVersion,
            child: AnimatedScale(
              scale: 1 + _versionTaps * 0.05,
              duration: const Duration(milliseconds: 200),
              child: Text(
                _versionTaps == 0
                    ? strings.versionLabel('1.5.0')
                    : '${strings.versionLabel('1.5.0')} · ${'✦' * _versionTaps}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF636366)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(strings.aboutAppBody,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, height: 1.55)),
          const SizedBox(height: 26),
          _section(strings.features, [
            for (var i = 0; i < 5; i++)
              ListTile(
                leading: Icon(featureIcons[i],
                    color: FolioPrefs.current.accentColor),
                title: Text(strings.featureLine(i)),
              ),
          ]),
          _section(strings.aboutDeveloper, [
            ListTile(
              leading: GestureDetector(
                onLongPress: () {
                  folioHaptic();
                  _foundEgg('coin');
                  Navigator.of(context).push(
                      folioRoute(_CoinFlipScreen(lang: widget.lang)));
                },
                child: CircleAvatar(
                  backgroundColor: FolioPrefs.current.accentColor,
                  foregroundColor: Colors.white,
                  child: const Text('AB',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              title: const Text('Aby Bijo'),
              subtitle: Text(strings.developerOfFolio),
            ),
            _link(Icons.language_outlined, strings.website,
                'https://abybijo.web.app', 'abybijo.web.app'),
            _link(Icons.code_outlined, 'GitHub',
                'https://github.com/AbyBijo', 'github.com/AbyBijo'),
            _link(
                Icons.coffee_outlined,
                strings.buyMeCoffee,
                'https://www.buymeacoffee.com/AbyBijo',
                'buymeacoffee.com/AbyBijo'),
          ]),
          _section(strings.licence, [
            ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: const Text('AGPL-3.0'),
              subtitle: Text(
                  '${strings.copyrightLine}\n${strings.licenceSummary}'),
              isThreeLine: true,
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
          _section(strings.about, [
            ListTile(
              title: Text(strings.aboutVersion(widget.docCount)),
            ),
          ]),
          const SizedBox(height: 10),
          const Text(
            "Don't unnecessarily tap the logo 😈",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
          ),
        ],
      ),
    );
  }
}

/// Easter egg: pulsing logo, colourful radial rings, falling paper
/// pages and rotating messages. Tap anywhere.
class _EasterEggScreen extends StatefulWidget {
  final String lang;
  const _EasterEggScreen({required this.lang});
  @override
  State<_EasterEggScreen> createState() => _EasterEggScreenState();
}

class _EasterEggScreenState extends State<_EasterEggScreen> {
  int _taps = 0;
  final List<int> _rings = [];

  static const _ringColors = [
    Color(0xFFED5325),
    Color(0xFF8052CF),
    Color(0xFF0B6BCB),
    Color(0xFF1D7A5F),
    Color(0xFFFFC400),
    Color(0xFFC2185B),
  ];

  static const _messages = [
    'Write beautifully.',
    'Publish as PDF.',
    'English · Malayalam · Offline',
    'Tools Edition',
    "Don't unnecessarily tap the logo 😈",
  ];

  void _pulse() {
    folioHaptic();
    setState(() {
      _taps++;
      _rings.add(_taps);
      if (_rings.length > 8) _rings.removeAt(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduced = folioReducedMotion(context);
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Falling paper pages.
          for (var i = 0; i < 14; i++)
            TweenAnimationBuilder<double>(
              key: ValueKey('paper-$i-$_taps'),
              tween: Tween(begin: 0, end: 1),
              duration:
                  Duration(milliseconds: reduced ? 1 : 2600 + i * 170),
              curve: Curves.easeIn,
              builder: (context, t, _) {
                final x = (i * 67 % 100) / 100 * size.width;
                return Positioned(
                  left: x + math.sin(t * 6 + i) * 18,
                  top: -40 + t * (size.height + 80),
                  child: Transform.rotate(
                    angle: t * 2 + i,
                    child: Container(
                      width: 22,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const Center(
                        child: Icon(Icons.picture_as_pdf_outlined,
                            size: 13, color: Color(0xFFED5325)),
                      ),
                    ),
                  ),
                );
              },
            ),
          Positioned.fill(
            child: GestureDetector(
              onTap: _pulse,
              behavior: HitTestBehavior.opaque,
              child: Center(
                child: SizedBox(
                  width: 340,
                  height: 340,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      for (final ring in _rings)
                        TweenAnimationBuilder<double>(
                          key: ValueKey('ring-$ring'),
                          tween: Tween(begin: 0, end: 1),
                          duration:
                              Duration(milliseconds: reduced ? 1 : 950),
                          curve: Curves.easeOutCubic,
                          onEnd: () {
                            if (mounted) {
                              setState(() => _rings.remove(ring));
                            }
                          },
                          builder: (context, t, _) {
                            final ringSize = 130 + 210 * t;
                            return Container(
                              width: ringSize,
                              height: ringSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _ringColors[
                                          ring % _ringColors.length]
                                      .withValues(
                                          alpha: (1 - t) * 0.85),
                                  width: 3 + 5 * (1 - t),
                                ),
                              ),
                            );
                          },
                        ),
                      TweenAnimationBuilder<double>(
                        key: ValueKey('pulse-$_taps'),
                        tween: Tween(begin: 0, end: 1),
                        duration:
                            Duration(milliseconds: reduced ? 1 : 460),
                        curve: Curves.easeOutBack,
                        builder: (context, t, child) {
                          final scale =
                              1 + 0.22 * math.sin(t * math.pi);
                          return Transform.scale(
                              scale: scale, child: child);
                        },
                        child: const FolioLogo(size: 140),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 44),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  child: Text(
                    _messages[_taps % _messages.length],
                    key: ValueKey('egg-msg-$_taps'),
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: Colors.white70),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Coin flip: lion head on one side, Folio icon on the other, same
/// coin quality both sides. Long-press the developer avatar.
class _CoinFlipScreen extends StatefulWidget {
  final String lang;
  const _CoinFlipScreen({required this.lang});
  @override
  State<_CoinFlipScreen> createState() => _CoinFlipScreenState();
}

class _CoinFlipScreenState extends State<_CoinFlipScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _heads = true;
  int _flips = 0;

  FolioStrings get strings => FolioStrings(widget.lang);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1100));
    _flip();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _flip() {
    folioHaptic();
    setState(() {
      _heads = math.Random().nextBool();
      _flips++;
    });
    _controller.forward(from: 0);
  }

  Widget _coinFace(bool heads) {
    return Container(
      width: 210,
      height: 210,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          center: Alignment(-0.35, -0.4),
          radius: 1.1,
          colors: [
            Color(0xFFFFE9A8),
            Color(0xFFF2C14E),
            Color(0xFFC98A1B),
            Color(0xFF8A5A00),
          ],
        ),
        border: Border.all(color: const Color(0xFF8A5A00), width: 4),
        boxShadow: const [
          BoxShadow(
              color: Colors.black45, blurRadius: 34, offset: Offset(0, 16)),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: const Color(0xFF8A5A00).withValues(alpha: 0.55),
              width: 2),
        ),
        child: Center(
          child: heads
              ? const Text('🦁', style: TextStyle(fontSize: 92))
              : const FolioLogo(size: 104),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = folioReducedMotion(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _controller.isAnimating ? null : _flip,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = reduced ? 1.0 : _controller.value;
                  final angle = t * math.pi * 6;
                  final showHeads =
                      (math.cos(angle) >= 0) == _heads || t >= 1;
                  final faceHeads = t >= 1 ? _heads : showHeads;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateY(angle)
                      ..translateByDouble(
                          0, -math.sin(t * math.pi) * 70, 0, 1),
                    child: _coinFace(faceHeads),
                  );
                },
              ),
              const SizedBox(height: 36),
              AnimatedOpacity(
                opacity: _controller.isAnimating && !reduced ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                child: Column(
                  children: [
                    Text(
                      _heads ? strings.coinHeads : strings.coinTails,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.none),
                    ),
                    const SizedBox(height: 8),
                    Text(strings.tapToFlipAgain,
                        style: const TextStyle(
                            color: Colors.white54,
                            decoration: TextDecoration.none)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
