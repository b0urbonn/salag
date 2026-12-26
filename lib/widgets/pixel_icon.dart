import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_tokens.dart';

/// Bundled offline Pixelicons Tonal SVGs in `assets/icons/`.
const Set<String> kAvailablePixelIcons = {
  'ai',
  'alert-circle',
  'alert-triangle',
  'arrow-right',
  'bell',
  'book-open',
  'bot',
  'brain',
  'briefcase',
  'camera',
  'check',
  'check-circle',
  'chevron-down',
  'chevron-right',
  'clipboard-copy',
  'clipboard-paste',
  'clock',
  'cloud',
  'cpu',
  'cpu-ai',
  'download',
  'external-link',
  'eye',
  'flame',
  'gift',
  'globe',
  'heart',
  'history',
  'home',
  'image',
  'info',
  'key',
  'layers',
  'link',
  'list-checks',
  'lock',
  'message-ai',
  'message-square',
  'menu',
  'moon',
  'package',
  'palette',
  'phone-call',
  'phone-incoming',
  'phone-missed',
  'phone-off',
  'phone-outgoing',
  'refresh-cw',
  'scan-face',
  'search',
  'send',
  'settings',
  'share-2',
  'shield',
  'shield-alert',
  'shield-ban',
  'shield-check',
  'shield-search',
  'sliders',
  'smartphone-otp',
  'sparkles',
  'stop-circle',
  'sun',
  'text-scan-ai',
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

/// Remaps the `#fefefe` inner-detail sentinel on Pixelicons Tonal SVGs:
/// - On dark/saturated icons (`luminance <= 0.65`), maps `#fefefe` -> pure `#ffffff`.
/// - On light/white icons (`luminance > 0.65`, e.g. white icons on red/black CTAs),
///   maps `#fefefe` -> crisp contrasting dark ink so inner details (clock hands,
///   chat lines, exclamation marks) stay razor-sharp without touching `currentColor`!
class _TonalDetailColorMapper extends ColorMapper {
  const _TonalDetailColorMapper(this.detailColor);

  final Color detailColor;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    final int r = (color.r * 255.0).round();
    final int g = (color.g * 255.0).round();
    final int b = (color.b * 255.0).round();
    if (r == 0xFE && g == 0xFE && b == 0xFE) {
      return detailColor.withValues(alpha: color.a);
    }
    return color;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _TonalDetailColorMapper && other.detailColor == detailColor;

  @override
  int get hashCode => detailColor.hashCode;
}

/// Renders a local bundled Pixelicons Tonal SVG with native `currentColor`
/// theming so translucent tonal fills, crisp strokes, masks, and inverted
/// detail lines all render with full contrast on Light, Dark, Red, and Black.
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
    final palette = context.palette;
    final safeName = kAvailablePixelIcons.contains(name) ? name : 'alert-circle';
    final effectiveColor = color ?? palette.ink;
    final bool isLightIcon = effectiveColor.computeLuminance() > 0.65;
    final ColorMapper mapper = _TonalDetailColorMapper(
      isLightIcon
          ? (palette.isDark ? palette.canvas : const Color(0xFF141418))
          : const Color(0xFFFFFFFF),
    );

    final svg = SvgPicture.asset(
      'assets/icons/$safeName.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      theme: SvgTheme(currentColor: effectiveColor),
      colorMapper: mapper,
    );
    if (!flipX) return svg;
    return Transform.flip(flipX: true, child: svg);
  }
}

/// Renders the Guardia rounded-square guard-dog brand mark from `assets/brand/`.
class GuardiaLogo extends StatelessWidget {
  const GuardiaLogo({
    super.key,
    this.size = 28,
    this.color,
    this.semanticLabel = 'Guardia logo',
  });

  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? context.palette.brand;
    return SvgPicture.asset(
      'assets/brand/guardia_mark.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
      placeholderBuilder: (_) => CustomPaint(
        size: Size.square(size),
        painter: _GuardiaMarkPainter(effectiveColor),
      ),
    );
  }
}

/// Full-color Guardia brand mark (red squircle + guard dog) used in the
/// screen headers so every tab shows the identical, consistent logo.
class GuardiaBrandMark extends StatelessWidget {
  const GuardiaBrandMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/brand/guardia_squircle.svg',
      width: size,
      height: size,
      semanticsLabel: 'Guardia logo',
    );
  }
}

/// Backward-compatible alias so existing call sites render the Guardia mark.
typedef HintoLogo = GuardiaLogo;

/// Exact vector fallback painter matching `assets/brand/guardia_mark.svg` (0 0 512 512):
/// Apple continuous rounded square with even-odd guard-dog shadow cutout.
class _GuardiaMarkPainter extends CustomPainter {
  const _GuardiaMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 512.0;
    final scaleY = size.height / 512.0;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    final path = Path()
      ..fillType = PathFillType.evenOdd
      // Rounded square outer container
      ..moveTo(140, 24)
      ..cubicTo(48, 24, 24, 48, 24, 140)
      ..lineTo(24, 372)
      ..cubicTo(24, 464, 48, 488, 140, 488)
      ..lineTo(372, 488)
      ..cubicTo(464, 488, 488, 464, 488, 372)
      ..lineTo(488, 140)
      ..cubicTo(488, 48, 464, 24, 372, 24)
      ..close()
      // Guard-dog bust silhouette cutout
      ..moveTo(123.5, 386.8)
      ..cubicTo(127.2, 307.7, 149.3, 241.4, 182.4, 193.6)
      ..lineTo(178.7, 118.2)
      ..cubicTo(178.7, 103.4, 195.3, 97.9, 206.3, 109)
      ..lineTo(261.5, 166)
      ..cubicTo(292.8, 167.8, 320.4, 184.4, 338.8, 217.5)
      ..lineTo(384.8, 224.9)
      ..cubicTo(399.5, 228.6, 405, 243.3, 399.5, 259.8)
      ..cubicTo(392.2, 281.9, 370.1, 298.5, 337, 300.3)
      ..lineTo(307.5, 300.3)
      ..cubicTo(298.3, 327.9, 298.3, 357.4, 305.7, 386.8)
      ..lineTo(248.6, 410.7)
      ..close()
      // Far alert ear cutout
      ..moveTo(268.9, 145.8)
      ..lineTo(291, 110.8)
      ..cubicTo(298.3, 99.8, 313, 105.3, 314.9, 118.2)
      ..lineTo(316.7, 162.3)
      ..cubicTo(300.2, 154, 284.5, 148.5, 268.9, 145.8)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GuardiaMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
