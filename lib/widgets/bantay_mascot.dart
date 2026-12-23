import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/app_tokens.dart';

/// Canonical interactive state machine moods for **Bantay** (Hinto Muna's
/// geometric Shield-Tarsier guardian mascot).
enum BantayMood {
  idle,
  listening,
  scanning,
  danger,
  caution,
  calm,
  celebrate,
}

/// Rigged 2D geometric vector mascot built with pure Flutter Canvas paths
/// (<35 primitives, 3-value cel shading, constrained 2D pupil tracking,
/// blinking eyelids, state-driven physics, and strict reduced-motion fallback).
class BantayMascot extends StatefulWidget {
  const BantayMascot({
    super.key,
    this.mood = BantayMood.idle,
    this.size = 120,
    this.interactive = true,
    this.hapticsEnabled = true,
    this.onTap,
    this.semanticLabel = 'Si Bantay, ang offline scam guard mascot',
  });

  final BantayMood mood;
  final double size;
  final bool interactive;
  final bool hapticsEnabled;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  State<BantayMascot> createState() => _BantayMascotState();
}

class _BantayMascotState extends State<BantayMascot>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _reactionController;

  // Constrained pupil look offsets in [-1.0, 1.0].
  Offset _targetLook = Offset.zero;
  Offset _currentLook = Offset.zero;
  bool _isTouchActive = false;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    );
    _reactionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _ambientController.addListener(_tickLookLerp);
  }

  void _tickLookLerp() {
    final dx = _targetLook.dx - _currentLook.dx;
    final dy = _targetLook.dy - _currentLook.dy;
    if (dx.abs() > 0.004 || dy.abs() > 0.004) {
      _currentLook = Offset(
        _currentLook.dx + dx * 0.16,
        _currentLook.dy + dy * 0.16,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _ambientController.stop();
      _reactionController.stop();
    } else if (!_ambientController.isAnimating) {
      _ambientController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant BantayMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood &&
        !MediaQuery.disableAnimationsOf(context)) {
      _reactionController.forward(from: 0);
    }
  }

  void _triggerTapReaction(Offset localPosition) {
    if (!widget.interactive) return;
    if (widget.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _updateLookFromLocal(localPosition);
    if (!MediaQuery.disableAnimationsOf(context)) {
      _reactionController.forward(from: 0);
    }
    widget.onTap?.call();
  }

  void _updateLookFromLocal(Offset localPosition) {
    final center = Offset(widget.size / 2, widget.size / 2);
    final nx = ((localPosition.dx - center.dx) / (widget.size * 0.45))
        .clamp(-1.0, 1.0);
    final ny = ((localPosition.dy - center.dy) / (widget.size * 0.45))
        .clamp(-1.0, 1.0);
    _targetLook = Offset(nx, ny);
  }

  @override
  void dispose() {
    _ambientController.removeListener(_tickLookLerp);
    _ambientController.dispose();
    _reactionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    Widget stage = SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_ambientController, _reactionController]),
        builder: (context, _) {
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _BantayPainter(
              palette: palette,
              mood: widget.mood,
              ambientT: reducedMotion ? 0.0 : _ambientController.value,
              reactionT: reducedMotion ? 1.0 : _reactionController.value,
              look: reducedMotion ? Offset.zero : _currentLook,
              isTouchActive: _isTouchActive,
              reducedMotion: reducedMotion,
            ),
          );
        },
      ),
    );

    if (widget.interactive) {
      stage = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) {
          _isTouchActive = true;
          _triggerTapReaction(details.localPosition);
        },
        onTapUp: (_) => _isTouchActive = false,
        onTapCancel: () => _isTouchActive = false,
        onPanStart: (details) {
          _isTouchActive = true;
          _updateLookFromLocal(details.localPosition);
        },
        onPanUpdate: (details) => _updateLookFromLocal(details.localPosition),
        onPanEnd: (_) {
          _isTouchActive = false;
          _targetLook = Offset.zero;
        },
        child: stage,
      );
    }

    return Semantics(
      image: true,
      button: widget.interactive,
      label: widget.semanticLabel,
      child: stage,
    );
  }
}

class _BantayPainter extends CustomPainter {
  const _BantayPainter({
    required this.palette,
    required this.mood,
    required this.ambientT,
    required this.reactionT,
    required this.look,
    required this.isTouchActive,
    required this.reducedMotion,
  });

  final AppPalette palette;
  final BantayMood mood;
  final double ambientT;
  final double reactionT;
  final Offset look;
  final bool isTouchActive;
  final bool reducedMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 160.0;
    canvas.save();
    canvas.scale(s, s);

    // 1. State-driven accent color & motion rig values
    final Color primaryFill;
    final Color shadowFill;
    final Color highlightFill;
    final Color auraColor;

    switch (mood) {
      case BantayMood.danger:
        primaryFill = palette.riskHigh;
        shadowFill = Color.lerp(palette.riskHigh, const Color(0xFF000000), 0.28)!;
        highlightFill = Color.lerp(palette.riskHigh, const Color(0xFFFFFFFF), 0.25)!;
        auraColor = palette.riskHigh;
      case BantayMood.caution:
        primaryFill = palette.riskMedium;
        shadowFill = Color.lerp(palette.riskMedium, const Color(0xFF000000), 0.25)!;
        highlightFill = Color.lerp(palette.riskMedium, const Color(0xFFFFFFFF), 0.28)!;
        auraColor = palette.riskMedium;
      case BantayMood.calm:
      case BantayMood.celebrate:
      case BantayMood.scanning:
      case BantayMood.listening:
      case BantayMood.idle:
        primaryFill = palette.brand;
        shadowFill = palette.brandDark;
        highlightFill = palette.brandLight;
        auraColor = palette.brand;
    }

    final phase = ambientT * math.pi * 2;
    final breathe = reducedMotion ? 0.0 : math.sin(phase) * 0.018;
    final floatY = reducedMotion ? 0.0 : math.sin(phase) * 2.2;

    // Damped spring reactions on state change / tap
    double scaleX = 1.0 - breathe * 0.45;
    double scaleY = 1.0 + breathe;
    double shakeX = 0.0;
    double tiltRad = 0.0;

    if (!reducedMotion && reactionT < 1.0) {
      final decay = math.exp(-reactionT * 4.5);
      if (mood == BantayMood.danger) {
        // Horizontal damped alert shake (+/- 6px decaying in ~280ms)
        shakeX = math.sin(reactionT * math.pi * 7) * 6.5 * decay;
      } else {
        // Celebratory / tactile squash-and-stretch spring pop
        final spring = math.sin(reactionT * math.pi * 3.2) * 0.095 * decay;
        scaleY += spring;
        scaleX -= spring * 0.7;
      }
    }

    if (mood == BantayMood.caution) {
      tiltRad = reducedMotion ? 0.08 : 0.09 + math.sin(phase) * 0.03;
    } else if (mood == BantayMood.scanning) {
      tiltRad = reducedMotion ? 0.0 : math.sin(phase * 2) * 0.08;
    } else if (mood == BantayMood.listening) {
      tiltRad = reducedMotion ? -0.05 : -0.06 + math.sin(phase) * 0.02;
    } else if (isTouchActive) {
      tiltRad = look.dx * 0.1;
    }

    // 2. Radar rings / celebratory micro-burst behind Bantay
    if (mood == BantayMood.scanning && !reducedMotion) {
      _drawScanRadar(canvas, auraColor, ambientT);
    } else if (mood == BantayMood.danger && !reducedMotion) {
      _drawPulseHalo(canvas, auraColor, ambientT);
    } else if ((mood == BantayMood.celebrate || mood == BantayMood.calm) &&
        !reducedMotion &&
        reactionT < 0.96) {
      _drawGeometricBurst(canvas, auraColor, reactionT);
    } else {
      // Soft grounded aura disc
      canvas.drawCircle(
        const Offset(80, 82),
        56,
        Paint()..color = auraColor.withValues(alpha: palette.isDark ? 0.16 : 0.10),
      );
    }

    // 3. Soft contact shadow on floor (scales inversely with floatY)
    final shadowWidth = 34.0 - floatY * 0.6;
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(80, 144),
        width: shadowWidth * 2,
        height: 11,
      ),
      Paint()
        ..color = palette.ink.withValues(alpha: palette.isDark ? 0.35 : 0.10),
    );

    // 4. Transform body rig around optical anchor (80, 92)
    canvas.save();
    canvas.translate(80 + shakeX, 92 + floatY);
    canvas.rotate(tiltRad);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-80, -92);

    // 4a. Philippine Tarsier-inspired shield ear tufts (perk up on touch/listening)
    final earLift = isTouchActive || mood == BantayMood.listening ? -3.0 : 0.0;
    _drawEarTuft(canvas, isLeft: true, fill: primaryFill, inner: highlightFill, lift: earLift);
    _drawEarTuft(canvas, isLeft: false, fill: primaryFill, inner: highlightFill, lift: earLift);

    // 4b. Architectural Shield Torso (3-value cel shaded)
    final shieldPath = Path()
      ..moveTo(80, 26)
      ..lineTo(126, 44)
      ..quadraticBezierTo(132, 46.5, 132, 54)
      ..lineTo(132, 86)
      ..cubicTo(132, 114, 110, 132, 83, 140)
      ..quadraticBezierTo(80, 141, 77, 140)
      ..cubicTo(50, 132, 28, 114, 28, 86)
      ..lineTo(28, 54)
      ..quadraticBezierTo(28, 46.5, 34, 44)
      ..close();

    // Base fill
    canvas.drawPath(shieldPath, Paint()..color = primaryFill);

    // Clipped cel shading (top-left specular band + right-bottom grounding shade)
    canvas.save();
    canvas.clipPath(shieldPath);
    canvas.drawPath(
      Path()
        ..moveTo(24, 24)
        ..lineTo(92, 24)
        ..lineTo(54, 142)
        ..lineTo(24, 142)
        ..close(),
      Paint()..color = highlightFill.withValues(alpha: 0.24),
    );
    canvas.drawPath(
      Path()
        ..moveTo(108, 36)
        ..lineTo(138, 36)
        ..lineTo(138, 145)
        ..lineTo(74, 145)
        ..quadraticBezierTo(108, 122, 108, 86)
        ..close(),
      Paint()..color = shadowFill.withValues(alpha: 0.26),
    );
    canvas.restore();

    // Subtle crisp inner shield highlight line
    canvas.drawPath(
      shieldPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = highlightFill.withValues(alpha: 0.55),
    );

    // 4c. Visor Face Plate (rounded organic visor holding the big Tarsier eyes)
    final visorRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(42, 52, 76, 46),
      const Radius.circular(23),
    );
    final visorColor = palette.isDark
        ? const Color(0xFF0E1714)
        : const Color(0xFFF6F9F7);
    canvas.drawRRect(visorRect, Paint()..color = visorColor);

    // 4d. Expressive Tarsier Eyes (blink + constrained 2D pupil tracking)
    final blinkCycle = ambientT;
    final isBlinking = !reducedMotion &&
        mood != BantayMood.danger &&
        mood != BantayMood.scanning &&
        ((blinkCycle > 0.88 && blinkCycle < 0.915) ||
            (blinkCycle > 0.935 && blinkCycle < 0.965));

    Offset effectiveLook = look;
    if (mood == BantayMood.scanning && !reducedMotion) {
      effectiveLook = Offset(math.sin(phase * 2.5) * 0.85, -0.15);
    } else if (mood == BantayMood.caution) {
      effectiveLook = const Offset(0.45, -0.2);
    }

    _drawEyes(
      canvas,
      look: effectiveLook,
      isBlinking: isBlinking,
      eyeInk: palette.isDark ? const Color(0xFFF1F5F3) : const Color(0xFF101613),
      visorColor: visorColor,
      accent: primaryFill,
    );

    // 4e. Expressive Mouth
    _drawMouth(
      canvas,
      ink: palette.isDark ? const Color(0xFFDDE7E2) : const Color(0xFF101613),
    );

    // 4f. Iconic Pause (`||`) Chest Emblem below the visor
    final badgeColor = palette.isDark
        ? const Color(0xFFF1F5F3).withValues(alpha: 0.92)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.95);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(69, 108, 8.5, 19),
        const Radius.circular(4.2),
      ),
      Paint()..color = badgeColor,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(82.5, 108, 8.5, 19),
        const Radius.circular(4.2),
      ),
      Paint()..color = badgeColor,
    );

    // 4g. Contextual Guardian Hands / Props
    _drawHandsAndProps(canvas, primaryFill, highlightFill, shadowFill, phase);

    canvas.restore();
    canvas.restore();
  }

  void _drawEarTuft(
    Canvas canvas, {
    required bool isLeft,
    required Color fill,
    required Color inner,
    required double lift,
  }) {
    final path = isLeft
        ? (Path()
          ..moveTo(40, 44 + lift)
          ..quadraticBezierTo(30, 22 + lift, 49, 25 + lift)
          ..quadraticBezierTo(58, 28 + lift, 60, 36 + lift)
          ..close())
        : (Path()
          ..moveTo(120, 44 + lift)
          ..quadraticBezierTo(130, 22 + lift, 111, 25 + lift)
          ..quadraticBezierTo(102, 28 + lift, 100, 36 + lift)
          ..close());
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawCircle(
      Offset(isLeft ? 45 : 115, 33 + lift),
      4.5,
      Paint()..color = inner.withValues(alpha: 0.55),
    );
  }

  void _drawEyes(
    Canvas canvas, {
    required Offset look,
    required bool isBlinking,
    required Color eyeInk,
    required Color visorColor,
    required Color accent,
  }) {
    const leftCenter = Offset(62, 74);
    const rightCenter = Offset(98, 74);

    if (mood == BantayMood.celebrate || mood == BantayMood.calm) {
      // Joyful curved happy eyes
      final happyPaint = Paint()
        ..color = eyeInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round;
      for (final c in [leftCenter, rightCenter]) {
        final arc = Path()
          ..moveTo(c.dx - 10, c.dy + 2)
          ..quadraticBezierTo(c.dx, c.dy - 10, c.dx + 10, c.dy + 2);
        canvas.drawPath(arc, happyPaint);
      }
      // Subtle warm cheek blushes
      final blush = Paint()..color = accent.withValues(alpha: 0.24);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(52, 85), width: 11, height: 6),
        blush,
      );
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(108, 85), width: 11, height: 6),
        blush,
      );
      return;
    }

    if (isBlinking) {
      final lidPaint = Paint()
        ..color = eyeInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(52, 75),
        const Offset(72, 75),
        lidPaint,
      );
      canvas.drawLine(
        const Offset(88, 75),
        const Offset(108, 75),
        lidPaint,
      );
      return;
    }

    // Large attentive Tarsier eye sockets
    final socketRing = Paint()
      ..color = accent.withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final pupilDx = look.dx * 3.8;
    final pupilDy = look.dy * 3.0;

    for (final c in [leftCenter, rightCenter]) {
      canvas.drawCircle(c, 12.5, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(c, 12.5, socketRing);

      final pupilCenter = Offset(c.dx + pupilDx, c.dy + pupilDy);
      final pupilRadius = mood == BantayMood.danger ? 6.8 : 7.6;
      canvas.drawCircle(
        pupilCenter,
        pupilRadius,
        Paint()..color = const Color(0xFF101613),
      );
      // Dual crisp catchlights for lifelike depth
      canvas.drawCircle(
        pupilCenter + const Offset(-2.4, -2.6),
        2.5,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawCircle(
        pupilCenter + const Offset(2.5, 2.2),
        1.1,
        Paint()..color = const Color(0xCCFFFFFF),
      );
    }

    // Expressive eyebrows based on state
    final browPaint = Paint()
      ..color = eyeInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;

    if (mood == BantayMood.danger) {
      // Determined protective angled V-brows
      canvas.drawLine(const Offset(50, 58), const Offset(72, 65), browPaint);
      canvas.drawLine(const Offset(110, 58), const Offset(88, 65), browPaint);
    } else if (mood == BantayMood.caution) {
      // Curious detective squint: one brow arched, one flat
      canvas.drawPath(
        Path()
          ..moveTo(50, 61)
          ..quadraticBezierTo(62, 54, 72, 60),
        browPaint,
      );
      canvas.drawLine(const Offset(88, 62), const Offset(109, 60), browPaint);
    } else if (mood == BantayMood.scanning) {
      // Focused narrow scanner lids
      canvas.drawRect(
        const Rect.fromLTWH(48, 59, 64, 5),
        Paint()..color = visorColor,
      );
      canvas.drawLine(const Offset(50, 63), const Offset(74, 63), browPaint);
      canvas.drawLine(const Offset(86, 63), const Offset(110, 63), browPaint);
    }
  }

  void _drawMouth(Canvas canvas, {required Color ink}) {
    final mouthPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    switch (mood) {
      case BantayMood.danger:
        // Firm warning line / slight frown
        canvas.drawPath(
          Path()
            ..moveTo(72, 91)
            ..quadraticBezierTo(80, 86, 88, 91),
          mouthPaint,
        );
      case BantayMood.caution:
        // Thinking slight wave
        canvas.drawPath(
          Path()
            ..moveTo(73, 89)
            ..quadraticBezierTo(80, 91, 87, 87),
          mouthPaint,
        );
      case BantayMood.scanning:
        // Focused little "o"
        canvas.drawCircle(
          const Offset(80, 89),
          3.2,
          mouthPaint,
        );
      case BantayMood.celebrate:
        // Big cheerful grin
        canvas.drawPath(
          Path()
            ..moveTo(70, 86)
            ..quadraticBezierTo(80, 96, 90, 86),
          mouthPaint..strokeWidth = 3.2,
        );
      case BantayMood.idle:
      case BantayMood.listening:
      case BantayMood.calm:
        // Warm friendly smile
        canvas.drawPath(
          Path()
            ..moveTo(73, 87)
            ..quadraticBezierTo(80, 93, 87, 87),
          mouthPaint,
        );
    }
  }

  void _drawHandsAndProps(
    Canvas canvas,
    Color primary,
    Color highlight,
    Color shadow,
    double phase,
  ) {
    final waveOffset = reducedMotion ? 0.0 : math.sin(phase * 2) * 5.0;

    if (mood == BantayMood.danger) {
      // Protective STOP palm raised clearly on the right!
      canvas.save();
      canvas.translate(136, 76);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-12, -14, 24, 26),
          const Radius.circular(10),
        ),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-12, -14, 24, 26),
          const Radius.circular(10),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = primary,
      );
      // Minimalist stop-bar mark on palm
      canvas.drawLine(
        const Offset(-6, 0),
        const Offset(6, 0),
        Paint()
          ..color = primary
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    } else if (mood == BantayMood.caution || mood == BantayMood.scanning) {
      // Clean geometric magnifying glass held beside face
      final glassDrift = reducedMotion ? 0.0 : math.cos(phase * 2) * 3.0;
      final lensCenter = Offset(131 + glassDrift, 78 - glassDrift * 0.5);
      canvas.drawLine(
        lensCenter + const Offset(8, 8),
        lensCenter + const Offset(17, 17),
        Paint()
          ..color = shadow
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        lensCenter,
        12,
        Paint()..color = palette.surface.withValues(alpha: 0.9),
      );
      canvas.drawCircle(
        lensCenter,
        12,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..color = primary,
      );
      canvas.drawArc(
        Rect.fromCircle(center: lensCenter, radius: 7.5),
        -2.4,
        1.0,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..color = highlight,
      );
    } else if (mood == BantayMood.celebrate || mood == BantayMood.idle) {
      // Friendly waving side nub hand
      canvas.drawCircle(
        Offset(138, 84 + waveOffset * 0.6),
        8.5,
        Paint()..color = primary,
      );
      canvas.drawCircle(
        Offset(137, 82 + waveOffset * 0.6),
        3.2,
        Paint()..color = highlight.withValues(alpha: 0.6),
      );
    }
  }

  void _drawScanRadar(Canvas canvas, Color color, double t) {
    for (int i = 0; i < 2; i++) {
      final p = (t * 2 + i * 0.5) % 1.0;
      final radius = 36 + p * 42;
      final alpha = (1.0 - p) * 0.35;
      canvas.drawCircle(
        const Offset(80, 82),
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = color.withValues(alpha: alpha),
      );
    }
    // Orbiting radar sweep arc
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(80, 82), radius: 66),
      t * math.pi * 4,
      1.15,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.72),
    );
  }

  void _drawPulseHalo(Canvas canvas, Color color, double t) {
    final p = (t * 2) % 1.0;
    canvas.drawCircle(
      const Offset(80, 82),
      46 + p * 30,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = color.withValues(alpha: (1.0 - p) * 0.42),
    );
    canvas.drawCircle(
      const Offset(80, 82),
      56,
      Paint()..color = color.withValues(alpha: 0.12),
    );
  }

  void _drawGeometricBurst(Canvas canvas, Color color, double t) {
    final ease = Curves.easeOutCubic.transform(t);
    final alpha = (1.0 - t).clamp(0.0, 1.0) * 0.85;
    final paint = Paint()..color = color.withValues(alpha: alpha);

    for (int i = 0; i < 8; i++) {
      final angle = (i * math.pi / 4) + 0.25;
      final dist = 42 + ease * 32;
      final cx = 80 + math.cos(angle) * dist;
      final cy = 80 + math.sin(angle) * dist;
      if (i.isEven) {
        // Crisp small circle dot
        canvas.drawCircle(Offset(cx, cy), 3.6 * (1 - t * 0.4), paint);
      } else {
        // Crisp rotated diamond
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(math.pi / 4 + t * 1.2);
        final sz = 5.4 * (1 - t * 0.35);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: sz, height: sz),
            const Radius.circular(1.2),
          ),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BantayPainter oldDelegate) {
    return oldDelegate.ambientT != ambientT ||
        oldDelegate.reactionT != reactionT ||
        oldDelegate.mood != mood ||
        oldDelegate.look != look ||
        oldDelegate.palette != palette ||
        oldDelegate.isTouchActive != isTouchActive ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}
