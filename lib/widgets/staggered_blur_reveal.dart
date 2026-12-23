import 'dart:ui';

import 'package:flutter/widgets.dart';

import '../theme/app_tokens.dart';

/// Blur + fade + rise entrance choreographer with staggered delay per index.
/// Respects OS reduced-motion preferences by dropping blur and vertical offset,
/// and removes the ImageFiltered layer once settled so scrolling stays crisp.
class StaggeredBlurReveal extends StatefulWidget {
  const StaggeredBlurReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.maxStaggerIndex = 6,
  });

  final Widget child;
  final int index;
  final int maxStaggerIndex;

  @override
  State<StaggeredBlurReveal> createState() => _StaggeredBlurRevealState();
}

class _StaggeredBlurRevealState extends State<StaggeredBlurReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _progress;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    final clampedIndex = widget.index.clamp(0, widget.maxStaggerIndex);
    final delayMs = clampedIndex * AppDurations.stagger.inMilliseconds;
    final revealMs = AppDurations.reveal.inMilliseconds;
    final totalMs = delayMs + revealMs;

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
    );
    final startFraction = totalMs == 0 ? 0.0 : delayMs / totalMs;
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        startFraction,
        1.0,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.duration = const Duration(milliseconds: 180);
      _progress = CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      );
    }
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _progress,
      child: widget.child,
      builder: (context, child) {
        final t = _progress.value.clamp(0.0, 1.0);
        if (t >= 0.999) {
          return child!;
        }
        if (disableAnimations) {
          return Opacity(opacity: t, child: child);
        }
        final dy = 14.0 * (1.0 - t);
        final sigma = 6.0 * (1.0 - t);
        Widget content = Transform.translate(
          offset: Offset(0, dy),
          child: Opacity(opacity: t, child: child),
        );
        if (sigma > 0.15) {
          content = ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.decal,
            ),
            child: content,
          );
        }
        return content;
      },
    );
  }
}
