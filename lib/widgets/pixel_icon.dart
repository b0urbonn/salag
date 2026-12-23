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

/// Renders the Hinto Muna Shield-Pause vector brand mark from `assets/brand/`.
class HintoLogo extends StatelessWidget {
  const HintoLogo({
    super.key,
    this.size = 28,
    this.color,
    this.semanticLabel = 'Hinto Muna logo',
  });

  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? context.palette.brand;
    return SvgPicture.asset(
      'assets/brand/hinto_muna_mark.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
    );
  }
}
