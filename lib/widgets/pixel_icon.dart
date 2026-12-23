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
  'check-circle',
  'chevron-right',
  'clipboard-copy',
  'clipboard-paste',
  'clock',
  'external-link',
  'gift',
  'globe',
  'history',
  'info',
  'link',
  'list-checks',
  'lock',
  'message-square',
  'package',
  'phone-call',
  'share-2',
  'shield',
  'shield-alert',
  'shield-ban',
  'shield-check',
  'smartphone-otp',
  'trash',
  'trending-up',
  'type',
  'user-x',
  'wallet',
  'wifi-off',
  'x-circle',
};

/// Renders a local bundled Pixelicons SVG with safe fallback so unknown rule
/// icon names never throw an asset load exception.
class PixelIcon extends StatelessWidget {
  const PixelIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color = AppColors.ink,
    this.semanticLabel,
    this.flipX = false,
  });

  final String name;
  final double size;
  final Color color;
  final String? semanticLabel;
  final bool flipX;

  @override
  Widget build(BuildContext context) {
    final safeName = kAvailablePixelIcons.contains(name) ? name : 'alert-circle';
    final svg = SvgPicture.asset(
      'assets/icons/$safeName.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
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
    return SvgPicture.asset(
      'assets/brand/hinto_muna_mark.svg',
      width: size,
      height: size,
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      colorFilter:
          color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
    );
  }
}
