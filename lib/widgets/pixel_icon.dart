import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_tokens.dart';

/// Bundled offline Pixelicons SVGs in `assets/icons/`.
const Set<String> kAvailablePixelIcons = {
  'alert-circle',
  'alert-triangle',
  'arrow-right',
  'book-open',
  'briefcase',
  'camera',
  'check',
  'check-circle',
  'chevron-right',
  'clipboard-copy',
  'clipboard-paste',
  'clock',
  'external-link',
  'eye',
  'gift',
  'globe',
  'heart',
  'history',
  'info',
  'layers',
  'link',
  'list-checks',
  'lock',
  'message-square',
  'moon',
  'package',
  'palette',
  'phone-call',
  'refresh-cw',
  'scan-face',
  'settings',
  'share-2',
  'shield',
  'shield-alert',
  'shield-ban',
  'shield-check',
  'sliders',
  'smartphone-otp',
  'sun',
  'trash',
  'trending-up',
  'type',
  'user-x',
  'video',
  'volume-2',
  'wallet',
  'wifi-off',
  'x-circle',
  'zap',
};

/// Renders a local bundled Pixelicons SVG with safe fallback so unknown rule
/// icon names never throw an asset load exception.
class PixelIcon extends StatelessWidget {
  const PixelIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticLabel,
    this.flipX = false,
  });

  final String name;
  final double size;
  final Color? color;
  final String? semanticLabel;
  final bool flipX;

  @override
  Widget build(BuildContext context) {
    final safeName = kAvailablePixelIcons.contains(name) ? name : 'alert-circle';
    final effectiveColor = color ?? context.palette.ink;
    final svg = SvgPicture.asset(
      'assets/icons/$safeName.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
    );
    if (!flipX) return svg;
    return Transform.flip(flipX: true, child: svg);
  }
}

/// Renders the Salag architectural deflection vector brand mark from `assets/brand/`.
class SalagLogo extends StatelessWidget {
  const SalagLogo({
    super.key,
    this.size = 28,
    this.color,
    this.semanticLabel = 'Salag logo',
  });

  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? context.palette.brand;
    return SvgPicture.asset(
      'assets/brand/salag_mark.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
      placeholderBuilder: (_) => CustomPaint(
        size: Size.square(size),
        painter: _SalagMarkPainter(effectiveColor),
      ),
    );
  }
}

/// Backward-compatible alias so existing call sites render the new Salag mark.
typedef HintoLogo = SalagLogo;

/// Exact vector fallback painter matching `assets/brand/salag_mark.svg` (0 0 512 512).
class _SalagMarkPainter extends CustomPainter {
  const _SalagMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 512.0;
    final scaleY = size.height / 512.0;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    final path = Path()
      // Upper deflection blade
      ..moveTo(416, 152)
      ..lineTo(256, 60)
      ..lineTo(96, 152)
      ..lineTo(96, 248)
      ..lineTo(164, 287)
      ..lineTo(196, 232)
      ..lineTo(160, 211)
      ..lineTo(160, 189)
      ..lineTo(256, 134)
      ..lineTo(384, 208)
      ..close()
      // Lower shelter blade
      ..moveTo(96, 360)
      ..lineTo(256, 452)
      ..lineTo(416, 360)
      ..lineTo(416, 264)
      ..lineTo(348, 225)
      ..lineTo(316, 280)
      ..lineTo(352, 301)
      ..lineTo(352, 323)
      ..lineTo(256, 378)
      ..lineTo(128, 304)
      ..close()
      // Central vigilance eye core
      ..moveTo(256, 228)
      ..lineTo(304, 256)
      ..lineTo(256, 284)
      ..lineTo(208, 256)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SalagMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
