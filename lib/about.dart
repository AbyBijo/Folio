import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'main.dart' show FolioLogo;
import 'settings.dart';
import 'store.dart';
import 'ui_strings.dart';

/// About page: logo centred, about the app, features, version, and
/// About Developer (moved here from Settings in 1.4.0).
class AboutScreen extends StatefulWidget {
  final String lang;
  final int docCount;
  const AboutScreen({super.key, required this.lang, required this.docCount});
  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  int _logoTaps = 0;
  FolioStrings get strings => FolioStrings(widget.lang);

  void _tapLogo() {
    _logoTaps++;
    folioHaptic();
    if (_logoTaps > 6) {
      _logoTaps = 0;
      Navigator.of(context).push(folioRoute(const _EasterEggScreen()));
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
          const SizedBox(height: 18),
          Center(
            child: Pressable(
              scale: 0.92,
              onTap: _tapLogo,
              child: const FolioLogo(size: 104),
            ),
          ),
          const SizedBox(height: 18),
          const Text('Folio — PDF Studio',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(strings.versionLabel('1.4.0'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF636366))),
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
              leading: CircleAvatar(
                backgroundColor: FolioPrefs.current.accentColor,
                foregroundColor: Colors.white,
                child: const Text('AB',
                    style: TextStyle(fontWeight: FontWeight.w800)),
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
          _section(strings.about, [
            ListTile(
              title: Text(strings.aboutVersion(widget.docCount)),
            ),
            ListTile(
              title: Text(strings.openSourceLicenses),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Folio',
                  applicationVersion: '1.4.0'),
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

/// Easter egg: the logo, centre stage. Tap it — it pulses and
/// colourful rings ripple out from behind it.
class _EasterEggScreen extends StatefulWidget {
  const _EasterEggScreen();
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
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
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
                            final size = 130 + 210 * t;
                            return Container(
                              width: size,
                              height: size,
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
