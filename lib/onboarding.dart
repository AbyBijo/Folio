import 'package:flutter/material.dart';

import 'glass.dart' show Pressable;
import 'main.dart' show FolioLogo, folioAccent;
import 'ui_strings.dart';

/// First-run introduction: three calm pages, lightweight
/// transform/opacity animation only, shown once and replayable
/// from Settings. Skip is always available.
class OnboardingScreen extends StatefulWidget {
  final String lang;
  final VoidCallback onDone;
  const OnboardingScreen(
      {super.key, required this.lang, required this.onDone});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;
  FolioStrings get strings => FolioStrings(widget.lang);

  static const _icons = [
    Icons.edit_note_outlined,
    Icons.palette_outlined,
    Icons.picture_as_pdf_outlined,
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page >= 2) {
      widget.onDone();
      return;
    }
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    _controller.animateToPage(_page + 1,
        duration: Duration(milliseconds: reduceMotion ? 0 : 420),
        curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.onDone,
                child: Text(strings.skip,
                    style: const TextStyle(decoration: TextDecoration.none)),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: 3,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(36, 24, 36, 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          key: ValueKey('onboarding-icon-$i-$_page'),
                          tween: Tween(begin: 0, end: 1),
                          duration:
                              Duration(milliseconds: reduceMotion ? 0 : 520),
                          curve: Curves.easeOutCubic,
                          builder: (context, t, child) => Opacity(
                            opacity: t,
                            child: Transform.translate(
                              offset: Offset(0, 18 * (1 - t)),
                              child: Transform.scale(
                                  scale: 0.92 + 0.08 * t, child: child),
                            ),
                          ),
                          child: i == 0
                              ? const FolioLogo(size: 96)
                              : Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    color:
                                        folioAccent.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(28),
                                  ),
                                  child: Icon(_icons[i],
                                      size: 46, color: folioAccent),
                                ),
                        ),
                        const SizedBox(height: 36),
                        Text(strings.onboardingTitle(i),
                            textAlign: TextAlign.center,
                            style: const TextStyle(decoration: TextDecoration.none, fontSize: 28, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 14),
                        Text(strings.onboardingBody(i),
                            textAlign: TextAlign.center,
                            style: const TextStyle(decoration: TextDecoration.none, fontSize: 16,
                                height: 1.55,
                                color: Color(0xFF636366))),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  AnimatedContainer(
                    duration:
                        Duration(milliseconds: reduceMotion ? 0 : 320),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? folioAccent
                          : Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: Pressable(
                  scale: 0.97,
                  child: FilledButton(
                  onPressed: _next,
                  style: FilledButton.styleFrom(
                    backgroundColor: folioAccent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99)),
                  ),
                  child: Text(
                      _page >= 2 ? strings.getStarted : strings.next,
                      style: const TextStyle(decoration: TextDecoration.none, fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
