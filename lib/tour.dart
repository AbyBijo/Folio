import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'glass.dart';
import 'main.dart' show FolioLogo;
import 'settings.dart';
import 'ui_strings.dart';

class TourTarget {
  final GlobalKey key;
  final String title;
  final String body;
  const TourTarget(this.key, this.title, this.body);
}

/// Spotlight tour over the real Library screen: the page dims, a
/// rounded window opens around each option, one short line explains
/// it. Skippable at every step.
class TourOverlay extends StatefulWidget {
  final List<TourTarget> targets;
  final FolioStrings strings;
  final VoidCallback onDone;
  const TourOverlay({
    super.key,
    required this.targets,
    required this.strings,
    required this.onDone,
  });
  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay> {
  int _step = 0;

  Rect? _rectFor(GlobalKey key) {
    final context = key.currentContext;
    if (context == null) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final offset = box.localToGlobal(Offset.zero);
    return (offset & box.size).inflate(8);
  }

  void _next() {
    folioHaptic();
    if (_step >= widget.targets.length - 1) {
      widget.onDone();
    } else {
      setState(() => _step++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.targets[_step];
    final rect = _rectFor(target.key);
    final size = MediaQuery.sizeOf(context);
    final reduced = folioReducedMotion(context);
    final below = rect == null || rect.center.dy < size.height * 0.55;
    final cardTop = rect == null
        ? size.height * 0.4
        : below
            ? math.min(rect.bottom + 18, size.height - 230)
            : math.max(rect.top - 218, 70.0);
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: _next,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: reduced ? 0 : 320),
                builder: (context, t, _) => CustomPaint(
                  painter: _SpotlightPainter(rect: rect, opacity: t),
                ),
              ),
            ),
          ),
          if (rect != null)
            AnimatedPositioned(
              duration: Duration(milliseconds: reduced ? 0 : 380),
              curve: Curves.easeOutCubic,
              left: rect.left,
              top: rect.top,
              width: rect.width,
              height: rect.height,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: FolioPrefs.current.accentColor, width: 2.5),
                  ),
                ),
              ),
            ),
          AnimatedPositioned(
            duration: Duration(milliseconds: reduced ? 0 : 380),
            curve: Curves.easeOutCubic,
            left: 24,
            right: 24,
            top: cardTop,
            child: Glass(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_step + 1} / ${widget.targets.length}',
                    style: TextStyle(decoration: TextDecoration.none, fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: FolioPrefs.current.accentColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(target.title,
                      style: const TextStyle(decoration: TextDecoration.none, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(target.body,
                      style: const TextStyle(decoration: TextDecoration.none, fontSize: 15,
                          height: 1.45,
                          color: Color(0xFF636366))),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: widget.onDone,
                        child: Text(widget.strings.skip,
                            style: const TextStyle(
                                decoration: TextDecoration.none)),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: FolioPrefs.current.accentColor,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99)),
                        ),
                        onPressed: _next,
                        child: Text(
                            _step >= widget.targets.length - 1
                                ? widget.strings.getStarted
                                : widget.strings.next,
                            style: const TextStyle(
                                decoration: TextDecoration.none)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? rect;
  final double opacity;
  const _SpotlightPainter({required this.rect, required this.opacity});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRect(Offset.zero & size);
    if (rect != null) {
      path.addRRect(
          RRect.fromRectAndRadius(rect!, const Radius.circular(20)));
      path.fillType = PathFillType.evenOdd;
    }
    canvas.drawPath(
        path, Paint()..color = Colors.black.withValues(alpha: 0.62 * opacity));
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) =>
      old.rect != rect || old.opacity != opacity;
}

/// The win moment between the tour and theme choice: a check that
/// draws itself in, then one calm line. You are ready.
class CaughtUpScreen extends StatelessWidget {
  final FolioStrings strings;
  final VoidCallback onDone;
  const CaughtUpScreen(
      {super.key, required this.strings, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final reduced = folioReducedMotion(context);
    final accent = FolioPrefs.current.accentColor;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 24, 32, 28),
          child: Column(
            children: [
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: reduced ? 0 : 700),
                curve: Curves.easeOutBack,
                builder: (context, t, child) => Transform.scale(
                  scale: 0.6 + 0.4 * t.clamp(0, 1),
                  child: Opacity(opacity: t.clamp(0, 1), child: child),
                ),
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 36,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child:
                      const Icon(Icons.check, size: 54, color: Colors.white),
                ),
              ),
              const SizedBox(height: 34),
              Text(strings.caughtUpTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(decoration: TextDecoration.none, fontSize: 30, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text(strings.caughtUpBody,
                  textAlign: TextAlign.center,
                  style: const TextStyle(decoration: TextDecoration.none, fontSize: 16,
                      height: 1.55,
                      color: Color(0xFF636366))),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: Pressable(
                  scale: 0.97,
                  child: FilledButton(
                    onPressed: onDone,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99)),
                    ),
                    child: Text(strings.continueText,
                        style: const TextStyle(decoration: TextDecoration.none, fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Final first-launch step: System / Dark / White, previewed live.
class ThemeChoiceScreen extends StatelessWidget {
  final FolioStrings strings;
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;
  final VoidCallback onDone;
  const ThemeChoiceScreen({
    super.key,
    required this.strings,
    required this.mode,
    required this.onChanged,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final accent = FolioPrefs.current.accentColor;
    final options = <(ThemeMode, String, IconData, Color, Color)>[
      (ThemeMode.system, strings.system, Icons.brightness_auto_outlined,
          const Color(0xFFECECF0), const Color(0xFF1C1C1E)),
      (ThemeMode.dark, strings.dark, Icons.dark_mode_outlined, Colors.black,
          Colors.white),
      (ThemeMode.light, strings.white, Icons.light_mode_outlined,
          Colors.white, const Color(0xFF1C1C1E)),
    ];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Center(child: FolioLogo(size: 64)),
              const SizedBox(height: 26),
              Text(strings.chooseTheme,
                  textAlign: TextAlign.center,
                  style: const TextStyle(decoration: TextDecoration.none, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Text(strings.chooseThemeBody,
                  textAlign: TextAlign.center,
                  style: const TextStyle(decoration: TextDecoration.none, fontSize: 15, color: Color(0xFF636366))),
              const SizedBox(height: 30),
              Row(
                children: [
                  for (final option in options) ...[
                    Expanded(
                      child: Pressable(
                        scale: 0.96,
                        onTap: () => onChanged(option.$1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                              vertical: 22, horizontal: 8),
                          decoration: BoxDecoration(
                            color: option.$4,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: mode == option.$1
                                  ? accent
                                  : Colors.black.withValues(alpha: 0.08),
                              width: mode == option.$1 ? 2.5 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(option.$3, size: 30, color: option.$5),
                              const SizedBox(height: 10),
                              Text(option.$2,
                                  style: TextStyle(decoration: TextDecoration.none, color: option.$5,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              AnimatedOpacity(
                                opacity: mode == option.$1 ? 1 : 0,
                                duration:
                                    const Duration(milliseconds: 240),
                                child: Icon(Icons.check_circle,
                                    size: 18, color: accent),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (option != options.last) const SizedBox(width: 12),
                  ],
                ],
              ),
              const Spacer(),
              SizedBox(
                height: 54,
                child: Pressable(
                  scale: 0.97,
                  child: FilledButton(
                    onPressed: onDone,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(99)),
                    ),
                    child: Text(strings.getStarted,
                        style: const TextStyle(decoration: TextDecoration.none, fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
