import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'settings.dart';

/// Liquid-glass surface (reference-led): clear, not milky.
/// Low blur so content behind stays legible, a translucent fill that
/// keeps text contrast in both modes, a 1px specular rim (bright at
/// the top, fading down the sides, with a whisper of chromatic fringe
/// only at the corners) and a soft, wide shadow.
/// Use sparingly — floating nav, sheets, segmented controls — never
/// over every row of a scrolling list.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;

  /// Overrides [radius] when only some corners are rounded (sheets).
  final BorderRadius? borderRadius;
  final double blur;
  const Glass({
    super.key,
    required this.child,
    this.radius = 26,
    this.padding,
    this.borderRadius,
    this.blur = 10,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final prefs = FolioPrefs.current;
    final effectiveBlur =
        prefs.reduceTransparency ? 0.0 : (prefs.reduceBlur ? blur * 0.35 : blur);
    final corners = borderRadius ?? BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.45 : 0.10),
            blurRadius: 32,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: effectiveBlur, sigmaY: effectiveBlur),
          child: Stack(
            children: [
              Container(
                padding: padding,
                decoration: BoxDecoration(
                  borderRadius: corners,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: prefs.reduceTransparency
                        ? (dark
                            ? [const Color(0xFF1C1C1E), const Color(0xFF1C1C1E)]
                            : [Colors.white, Colors.white])
                        : dark
                            ? [
                                Colors.white.withValues(alpha: 0.13),
                                Colors.white.withValues(alpha: 0.08),
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.72),
                                Colors.white.withValues(alpha: 0.58),
                              ],
                  ),
                ),
                child: child,
              ),
              // Specular rim + top highlight, drawn above the fill but
              // below nothing interactive.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _RimPainter(corners: corners, dark: dark),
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

/// 1px rim: brightest along the top edge, fading down the sides,
/// with faint cyan (top-left) / warm (bottom-right) fringe at the
/// corners only. This is the Liquid Glass specular edge.
class _RimPainter extends CustomPainter {
  final BorderRadius corners;
  final bool dark;
  const _RimPainter({required this.corners, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = corners.resolve(TextDirection.ltr).toRRect(rect);
    final inset = rrect.deflate(0.5);
    final topAlpha = dark ? 0.55 : 0.95;
    final sideAlpha = dark ? 0.16 : 0.45;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF9BE8FF).withValues(alpha: topAlpha * 0.55),
          Colors.white.withValues(alpha: topAlpha),
          Colors.white.withValues(alpha: sideAlpha),
          Colors.white.withValues(alpha: sideAlpha * 0.5),
          const Color(0xFFFFC4A3).withValues(alpha: sideAlpha * 0.8),
        ],
        stops: const [0, 0.18, 0.45, 0.8, 1],
      ).createShader(rect);
    canvas.drawRRect(inset, paint);
    // Soft inner top highlight just below the rim.
    final highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: dark ? 0.18 : 0.35),
          Colors.white.withValues(alpha: 0),
        ],
        stops: const [0, 0.12],
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(1.6), highlight);
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.corners != corners || old.dark != dark;
}

/// Normalised bottom-sheet shell: radius 28 top corners, centred drag
/// handle with real top padding, heading inset 24 and clear of the
/// curve, content padded 24 horizontally and 24 + safe-area below.
class GlassSheet extends StatelessWidget {
  final String? heading;
  final List<Widget> children;
  final ScrollController? controller;
  final bool scrollable;
  const GlassSheet({
    super.key,
    this.heading,
    required this.children,
    this.controller,
    this.scrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final content = <Widget>[
      const SizedBox(height: 12),
      Center(
        child: Container(
          width: 40,
          height: 5,
          decoration: BoxDecoration(
            color: dark
                ? Colors.white.withValues(alpha: 0.35)
                : Colors.black.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(99),
          ),
        ),
      ),
      const SizedBox(height: 20),
      if (heading != null) ...[
        Text(
          heading!,
          style: const TextStyle(
            fontSize: 24,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 16),
      ],
      ...children,
      SizedBox(height: 24 + bottom),
    ];
    return Glass(
      borderRadius:
          const BorderRadius.vertical(top: Radius.circular(28)),
      child: scrollable
          ? ListView(
              controller: controller,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: content,
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: content,
              ),
            ),
    );
  }
}

/// Sheet entrance: smooth ease-out morph, no bounce.
const AnimationStyle folioSheetAnimation = AnimationStyle(
  curve: Curves.easeOutCubic,
  reverseCurve: Curves.easeInCubic,
  duration: Duration(milliseconds: 420),
  reverseDuration: Duration(milliseconds: 300),
);

/// Smooth fade + gentle rise page transition.
Route<T> folioRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondary) => page,
    transitionsBuilder: (context, animation, secondary, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
                  begin: const Offset(0, 0.035), end: Offset.zero)
              .animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// True when the user asked the OS to reduce motion; micro-
/// interactions then become instant instead of animated.
bool folioReducedMotion(BuildContext context) =>
    FolioPrefs.current.reduceMotion ||
    MediaQuery.disableAnimationsOf(context);

/// Selection haptic, honouring the Settings haptics switch.
void folioHaptic() {
  if (FolioPrefs.current.haptics) HapticFeedback.selectionClick();
}

/// Press-scale wrapper for premium-feeling controls. Scale is driven
/// by a passive [Listener], so it never steals taps from buttons,
/// chips or tiles inside it; [onTap] is only for bare surfaces
/// (nav items, mode segments) that have no button of their own.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  /// Scale while pressed (1 = no scale).
  final double scale;
  final bool haptic;
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.965,
    this.haptic = true,
  });
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = folioReducedMotion(context);
    Widget child = AnimatedScale(
      scale: _down && !reduced ? widget.scale : 1,
      duration: Duration(milliseconds: reduced ? 0 : 140),
      curve: Curves.easeOutCubic,
      child: widget.child,
    );
    child = Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: child,
    );
    if (widget.onTap == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.haptic) folioHaptic();
        widget.onTap!();
      },
      child: child,
    );
  }
}

/// Staggered entrance for list items (light: capped delay, capped
/// travel, transform/opacity only).
class Entrance extends StatelessWidget {
  final int index;
  final Widget child;
  const Entrance({super.key, required this.index, required this.child});
  @override
  Widget build(BuildContext context) {
    if (folioReducedMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + (index.clamp(0, 6) * 40)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
            offset: Offset(0, 12 * (1 - value)), child: child),
      ),
      child: child,
    );
  }
}

/// Small pop-in (favourite star, success check). Replays when the
/// widget's key changes.
class PopIn extends StatelessWidget {
  final Widget child;
  const PopIn({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    if (folioReducedMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0, 1),
        child: Transform.scale(scale: 0.55 + 0.45 * value, child: child),
      ),
      child: child,
    );
  }
}

/// Gentle fade-in for thumbnails/images once they are ready.
class FadeIn extends StatelessWidget {
  final Widget child;
  const FadeIn({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    if (folioReducedMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) =>
          Opacity(opacity: value, child: child),
      child: child,
    );
  }
}

/// Success message with an animated check, for save/export complete.
void showSuccessSnack(BuildContext context, String message) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16)),
      content: Row(
        children: [
          PopIn(
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: FolioPrefs.current.accentColor,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 16, color: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message,
                style: TextStyle(
                    color: dark ? Colors.black : Colors.white)),
          ),
        ],
      ),
    ),
  );
}
