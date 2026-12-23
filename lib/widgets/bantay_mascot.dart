import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/app_tokens.dart';

/// Interactive moods for **Bantay**, Hinto Muna's minimalist pocket guardian.
enum BantayMood {
  idle,
  listening,
  scanning,
  danger,
  caution,
  calm,
  celebrate,
}

/// Sleek, iconic minimalist 2D mascot inspired by Headspace / Duolingo / Apple
/// character craft: soft rounded hooded companion silhouette, warm ivory face,
/// glossy dark eyes with touch/drag pupil tracking, natural double-blinking,
/// and subtle contextual status badges. Zero clunky visor boxes or random blobs.
class BantayMascot extends StatefulWidget {
  const BantayMascot({
    super.key,
    this.mood = BantayMood.idle,
    this.size = 120,
    this.interactive = true,
    this.hapticsEnabled = true,
    this.onTap,
    this.semanticLabel = 'Bantay offline safety mascot',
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

  Offset _targetLook = Offset.zero;
  Offset _currentLook = Offset.zero;
  bool _isTouchActive = false;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _reactionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
    );
    _ambientController.addListener(_tickLook);
  }

  void _tickLook() {
    final dx = _targetLook.dx - _currentLook.dx;
    final dy = _targetLook.dy - _currentLook.dy;
    if (dx.abs() > 0.004 || dy.abs() > 0.004) {
      _currentLook = Offset(
        _currentLook.dx + dx * 0.18,
        _currentLook.dy + dy * 0.18,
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

  void _triggerTap(Offset local) {
    if (!widget.interactive) return;
    if (widget.hapticsEnabled) HapticFeedback.lightImpact();
    _updateLook(local);
    if (!MediaQuery.disableAnimationsOf(context)) {
      _reactionController.forward(from: 0);
    }
    widget.onTap?.call();
  }

  void _updateLook(Offset local) {
    final center = Offset(widget.size / 2, widget.size / 2);
    _targetLook = Offset(
      ((local.dx - center.dx) / (widget.size * 0.42)).clamp(-1.0, 1.0),
      ((local.dy - center.dy) / (widget.size * 0.42)).clamp(-1.0, 1.0),
    );
  }

  @override
  void dispose() {
    _ambientController.removeListener(_tickLook);
    _ambientController.dispose();
    _reactionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    Widget canvas = SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_ambientController, _reactionController]),
        builder: (context, _) {
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _SleekGuardianPainter(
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
      canvas = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) {
          _isTouchActive = true;
          _triggerTap(d.localPosition);
        },
        onTapUp: (_) => _isTouchActive = false,
        onTapCancel: () => _isTouchActive = false,
        onPanStart: (d) {
          _isTouchActive = true;
          _updateLook(d.localPosition);
        },
        onPanUpdate: (d) => _updateLook(d.localPosition),
        onPanEnd: (_) {
          _isTouchActive = false;
          _targetLook = Offset.zero;
        },
        child: canvas,
      );
    }

    return Semantics(
      image: true,
      button: widget.interactive,
      label: widget.semanticLabel,
      child: canvas,
    );
  }
}

class _SleekGuardianPainter extends CustomPainter {
  const _SleekGuardianPainter({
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

    // State accent palette
    final Color hoodColor;
    final Color hoodShade;
    final Color hoodHighlight;

    switch (mood) {
      case BantayMood.danger:
        hoodColor = palette.riskHigh;
        hoodShade =
            Color.lerp(palette.riskHigh, const Color(0xFF000000), 0.22)!;
        hoodHighlight =
            Color.lerp(palette.riskHigh, const Color(0xFFFFFFFF), 0.24)!;
      case BantayMood.caution:
        hoodColor = palette.riskMedium;
        hoodShade =
            Color.lerp(palette.riskMedium, const Color(0xFF000000), 0.22)!;
        hoodHighlight =
            Color.lerp(palette.riskMedium, const Color(0xFFFFFFFF), 0.26)!;
      case BantayMood.calm:
      case BantayMood.celebrate:
      case BantayMood.scanning:
      case BantayMood.listening:
      case BantayMood.idle:
        hoodColor = palette.brand;
        hoodShade = palette.brandDark;
        hoodHighlight = palette.brandLight;
    }

    final phase = ambientT * math.pi * 2;
    final bobY = reducedMotion ? 0.0 : math.sin(phase) * 2.5;
    final breathe = reducedMotion ? 0.0 : math.sin(phase) * 0.015;

    double scaleX = 1.0 - breathe * 0.4;
    double scaleY = 1.0 + breathe;
    double shakeX = 0.0;
    double tilt = 0.0;

    if (!reducedMotion && reactionT < 1.0) {
      final decay = math.exp(-reactionT * 4.8);
      if (mood == BantayMood.danger) {
        shakeX = math.sin(reactionT * math.pi * 6.5) * 6.0 * decay;
      } else {
        final pop = math.sin(reactionT * math.pi * 3.0) * 0.085 * decay;
        scaleY += pop;
        scaleX -= pop * 0.65;
      }
    }

    if (mood == BantayMood.caution) {
      tilt = reducedMotion ? 0.08 : 0.08 + math.sin(phase) * 0.025;
    } else if (mood == BantayMood.scanning) {
      tilt = reducedMotion ? 0.0 : math.sin(phase * 2) * 0.06;
    } else if (mood == BantayMood.listening) {
      tilt = -0.05;
    } else if (isTouchActive) {
      tilt = look.dx * 0.09;
    }

    // 1. Ambient radar / burst effects behind character
    if (mood == BantayMood.scanning && !reducedMotion) {
      _drawRadar(canvas, hoodColor, ambientT);
    } else if (mood == BantayMood.danger && !reducedMotion) {
      final p = (ambientT * 2) % 1.0;
      canvas.drawCircle(
        const Offset(80, 82),
        46 + p * 26,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = hoodColor.withValues(alpha: (1 - p) * 0.35),
      );
    } else if ((mood == BantayMood.celebrate || mood == BantayMood.calm) &&
        !reducedMotion &&
        reactionT < 0.96) {
      _drawConfettiTicks(canvas, hoodColor, reactionT);
    }

    // 2. Soft floor contact shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(80, 143),
        width: 68 - bobY * 1.2,
        height: 11,
      ),
      Paint()
        ..color = palette.ink.withValues(alpha: palette.isDark ? 0.38 : 0.09),
    );

    // 3. Rigged character transform
    canvas.save();
    canvas.translate(80 + shakeX, 92 + bobY);
    canvas.rotate(tilt);
    canvas.scale(scaleX, scaleY);
    canvas.translate(-80, -92);

    // 3a. Cute little guardian antenna / sprout beacon on top
    final beaconSway = reducedMotion ? 0.0 : math.sin(phase) * 2.5;
    final stemPath = Path()
      ..moveTo(80, 32)
      ..quadraticBezierTo(80 + beaconSway * 0.5, 22, 80 + beaconSway, 17);
    canvas.drawPath(
      stemPath,
      Paint()
        ..color = hoodShade
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(80 + beaconSway, 15),
      5.5,
      Paint()..color = hoodHighlight,
    );

    // 3b. Cozy rounded guardian body (smooth organic chubby squircle-capsule)
    final bodyRect = RRect.fromRectAndCorners(
      const Rect.fromLTWH(34, 30, 92, 102),
      topLeft: const Radius.circular(44),
      topRight: const Radius.circular(44),
      bottomLeft: const Radius.circular(38),
      bottomRight: const Radius.circular(38),
    );
    final bodyPath = Path()..addRRect(bodyRect);
    canvas.drawPath(bodyPath, Paint()..color = hoodColor);

    // Subtle 3-value cel depth (clean top specular + soft right shadow)
    canvas.save();
    canvas.clipPath(bodyPath);
    canvas.drawOval(
      const Rect.fromLTWH(32, 24, 62, 34),
      Paint()..color = hoodHighlight.withValues(alpha: 0.26),
    );
    canvas.drawPath(
      Path()
        ..moveTo(106, 30)
        ..lineTo(132, 30)
        ..lineTo(132, 136)
        ..lineTo(76, 136)
        ..quadraticBezierTo(110, 114, 106, 30)
        ..close(),
      Paint()..color = hoodShade.withValues(alpha: 0.24),
    );
    canvas.restore();

    // 3c. Warm cream face oval (Headspace/Duolingo cozy contrast)
    const faceRect = Rect.fromLTWH(46, 48, 68, 52);
    final faceRRect = RRect.fromRectAndRadius(faceRect, const Radius.circular(26));
    canvas.drawRRect(
      faceRRect,
      Paint()..color = const Color(0xFFFFFDF9),
    );

    // Soft blush cheeks
    final blushColor = mood == BantayMood.danger
        ? palette.riskHigh.withValues(alpha: 0.22)
        : const Color(0xFFF39B84).withValues(alpha: 0.34);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(57, 84), width: 12, height: 6.5),
      Paint()..color = blushColor,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(103, 84), width: 12, height: 6.5),
      Paint()..color = blushColor,
    );

    // 3d. Expressive glossy dark eyes (natural double-blink + pupil tracking)
    final isBlinking = !reducedMotion &&
        mood != BantayMood.danger &&
        mood != BantayMood.scanning &&
        ((ambientT > 0.86 && ambientT < 0.895) ||
            (ambientT > 0.92 && ambientT < 0.95));

    Offset effectiveLook = look;
    if (mood == BantayMood.scanning && !reducedMotion) {
      effectiveLook = Offset(math.sin(phase * 2.4) * 0.8, -0.1);
    } else if (mood == BantayMood.caution) {
      effectiveLook = const Offset(0.45, -0.2);
    }

    _drawFaceFeatures(
      canvas,
      look: effectiveLook,
      isBlinking: isBlinking,
    );

    // 3e. Clean minimalist Pause (`||`) belly badge
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(71.5, 110, 6.5, 14),
        const Radius.circular(3.2),
      ),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.92),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(82.0, 110, 6.5, 14),
        const Radius.circular(3.2),
      ),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.92),
    );

    // 3f. Crisp floating status badge pill on top-right corner for danger/caution/calm
    if (mood == BantayMood.danger ||
        mood == BantayMood.caution ||
        mood == BantayMood.celebrate) {
      _drawStatusCornerBadge(canvas, hoodColor);
    }

    canvas.restore();
    canvas.restore();
  }

  void _drawFaceFeatures(
    Canvas canvas, {
    required Offset look,
    required bool isBlinking,
  }) {
    const ink = Color(0xFF161B19);
    const leftEye = Offset(66, 73);
    const rightEye = Offset(94, 73);

    if (mood == BantayMood.celebrate || mood == BantayMood.calm) {
      final arcPaint = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round;
      for (final c in [leftEye, rightEye]) {
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - 7.5, c.dy + 2)
            ..quadraticBezierTo(c.dx, c.dy - 7.5, c.dx + 7.5, c.dy + 2),
          arcPaint,
        );
      }
    } else if (isBlinking) {
      final lid = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        leftEye + const Offset(-7, 1),
        leftEye + const Offset(7, 1),
        lid,
      );
      canvas.drawLine(
        rightEye + const Offset(-7, 1),
        rightEye + const Offset(7, 1),
        lid,
      );
    } else {
      final dx = look.dx * 3.0;
      final dy = look.dy * 2.2;
      for (final c in [leftEye, rightEye]) {
        final pos = Offset(c.dx + dx, c.dy + dy);
        canvas.drawOval(
          Rect.fromCenter(center: pos, width: 13, height: 15),
          Paint()..color = ink,
        );
        // Glossy top-left catchlight
        canvas.drawCircle(
          pos + const Offset(-2.6, -3.2),
          2.6,
          Paint()..color = const Color(0xFFFFFFFF),
        );
        canvas.drawCircle(
          pos + const Offset(2.4, 2.8),
          1.1,
          Paint()..color = const Color(0xCCFFFFFF),
        );
      }

      final browPaint = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;

      if (mood == BantayMood.danger) {
        canvas.drawLine(const Offset(57, 58), const Offset(73, 63), browPaint);
        canvas.drawLine(const Offset(103, 58), const Offset(87, 63), browPaint);
      } else if (mood == BantayMood.caution) {
        canvas.drawPath(
          Path()
            ..moveTo(57, 60)
            ..quadraticBezierTo(65, 55, 73, 60),
          browPaint,
        );
        canvas.drawLine(const Offset(87, 62), const Offset(103, 60), browPaint);
      }
    }

    // Minimalist mouth
    final mouth = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    switch (mood) {
      case BantayMood.danger:
        canvas.drawPath(
          Path()
            ..moveTo(74, 88)
            ..quadraticBezierTo(80, 83.5, 86, 88),
          mouth,
        );
      case BantayMood.caution:
        canvas.drawLine(const Offset(75, 86), const Offset(85, 85), mouth);
      case BantayMood.scanning:
        canvas.drawCircle(const Offset(80, 86), 2.8, mouth);
      case BantayMood.celebrate:
        canvas.drawPath(
          Path()
            ..moveTo(72, 83)
            ..quadraticBezierTo(80, 93, 88, 83),
          mouth..strokeWidth = 3.1,
        );
      case BantayMood.idle:
      case BantayMood.listening:
      case BantayMood.calm:
        canvas.drawPath(
          Path()
            ..moveTo(74, 84)
            ..quadraticBezierTo(80, 89.5, 86, 84),
          mouth,
        );
    }
  }

  void _drawStatusCornerBadge(Canvas canvas, Color accent) {
    const center = Offset(124, 42);
    canvas.drawCircle(center, 15, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawCircle(center, 12.5, Paint()..color = accent);

    final mark = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (mood == BantayMood.danger) {
      canvas.drawLine(
        center + const Offset(0, -5),
        center + const Offset(0, 1.5),
        mark,
      );
      canvas.drawCircle(
        center + const Offset(0, 5.2),
        1.5,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    } else if (mood == BantayMood.caution) {
      canvas.drawPath(
        Path()
          ..moveTo(center.dx - 3, center.dy - 3)
          ..quadraticBezierTo(
            center.dx,
            center.dy - 6.5,
            center.dx + 3.2,
            center.dy - 3,
          )
          ..quadraticBezierTo(
            center.dx + 3.2,
            center.dy,
            center.dx,
            center.dy + 1.5,
          ),
        mark,
      );
      canvas.drawCircle(
        center + const Offset(0, 5.2),
        1.4,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(center.dx - 4.5, center.dy + 0.5)
          ..lineTo(center.dx - 1, center.dy + 4)
          ..lineTo(center.dx + 5.2, center.dy - 3.5),
        mark,
      );
    }
  }

  void _drawRadar(Canvas canvas, Color color, double t) {
    for (int i = 0; i < 2; i++) {
      final p = (t * 2 + i * 0.5) % 1.0;
      canvas.drawCircle(
        const Offset(80, 82),
        38 + p * 38,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = color.withValues(alpha: (1 - p) * 0.32),
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(80, 82), radius: 64),
      t * math.pi * 4,
      1.1,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.7),
    );
  }

  void _drawConfettiTicks(Canvas canvas, Color color, double t) {
    final ease = Curves.easeOutCubic.transform(t);
    final alpha = (1.0 - t).clamp(0.0, 1.0) * 0.85;
    final paint = Paint()..color = color.withValues(alpha: alpha);
    for (int i = 0; i < 8; i++) {
      final angle = (i * math.pi / 4) + 0.3;
      final d = 44 + ease * 30;
      final pos = Offset(80 + math.cos(angle) * d, 80 + math.sin(angle) * d);
      canvas.drawCircle(pos, i.isEven ? 3.4 * (1 - t * 0.4) : 2.2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SleekGuardianPainter oldDelegate) {
    return oldDelegate.ambientT != ambientT ||
        oldDelegate.reactionT != reactionT ||
        oldDelegate.mood != mood ||
        oldDelegate.look != look ||
        oldDelegate.palette != palette ||
        oldDelegate.isTouchActive != isTouchActive ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}
