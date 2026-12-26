import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'guardia_ui_kit.dart';
import 'spring_button.dart';

/// Prominent in-app disclosure shown before enabling the Floating Deepfake
/// Bubble. Explains what the overlay does, why Android's "Appear on top"
/// (SYSTEM_ALERT_WINDOW) permission is required, and how to turn it off.
///
/// The bubble is strictly user-initiated: no ads, no touch interception of
/// other apps' content, no background capture. Screen capture still requires
/// a per-session MediaProjection consent inside the app.
Future<bool> showBubbleDisclosureDialog({
  required BuildContext context,
  required bool isTaglish,
}) async {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isTaglish ? 'Hindi muna' : 'Not now',
    barrierColor: const Color(0x590F1512),
    transitionDuration:
        disableAnimations ? Duration.zero : const Duration(milliseconds: 160),
    pageBuilder: (dialogContext, _, _) {
      return _BubbleDisclosureDialog(isTaglish: isTaglish);
    },
    transitionBuilder: (context, animation, _, child) {
      if (disableAnimations) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 8 * curved.value,
          sigmaY: 8 * curved.value,
        ),
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
  return result ?? false;
}

class _BubbleDisclosureDialog extends StatelessWidget {
  const _BubbleDisclosureDialog({required this.isTaglish});

  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    const title = 'Floating Deepfake Bubble';
    final intro = isTaglish
        ? 'Lalabas ang isang maliit na bubble sa ibabaw ng ibang apps para mabilisang ma-access ang Deepfake Call Guard at mabilis na scam check nang hindi umaalis sa tawag. Kailangan ng Android na "Appear on top" (draw over other apps) permission para mag-overlay ang bubble. Ganito ito gumagana:'
        : 'A small bubble will float on top of other apps so you can reach Deepfake Call Guard and quick scam checks without leaving a call. Android requires the "Appear on top" (draw over other apps) permission for the bubble to overlay other screens. Here is what it does:';

    final bullets = <({String icon, String heading, String body})>[
      (
        icon: 'layers',
        heading: isTaglish
            ? 'Maliit na Bubble · Draggable'
            : 'Small Bubble · Draggable',
        body: isTaglish
            ? 'Isa lang na bilog na icon na puwede mong i-drag at i-snap sa gilid ng screen. I-tap ito para lumabas ang actions: Start/Stop detection, Scan check (mag-paste ng kahina-hinalang text para sa on-device scam check), Show alert result (kapag may na-detect), Open app, at Hide this button.'
            : 'A single circular icon you can drag and snap to either screen edge. Tap it to reveal its actions: Start/Stop detection, Scan check (paste suspicious text for an on-device scam check), Show alert result (after a detection), Open app, and Hide this button.',
      ),
      (
        icon: 'eye',
        heading: isTaglish
            ? 'Walang Babasahin sa Ibang Apps'
            : 'Nothing Read From Other Apps',
        body: isTaglish
            ? 'Hindi nakikialam ang bubble sa content ng ibang apps — walang ads, walang data collection, walang background recording. Nagsisimula lang ang screen capture kapag pinindot mo ang "Start detection", at hihingi pa rin ang Android ng sarili nitong consent prompt. Para sa "Scan check", binabasa lang ang clipboard kapag pinindot mo ang Paste at 100% on-device itong sinusuri.'
            : 'The bubble never reads other apps\' content — no ads, no data collection, no background recording. Screen capture only begins when you tap "Start detection", and Android still shows its own consent prompt. For "Scan check", your clipboard is read only when you tap Paste and analyzed 100% on-device.',
      ),
      (
        icon: 'settings',
        heading: isTaglish ? 'Paano I-off' : 'How to Turn It Off',
        body: isTaglish
            ? 'I-disable ito anumang oras sa Deepfake tab → Floating Bubble, sa Settings → Configure Protection → Floating Bubble (Deepfake), o i-tap ang "Stop" sa "Guardia Floating Bubble" notification. Gamitin ang "Hide this button" para pansamantalang itago, o i-revoke ang "Appear on top" permission sa Android Settings anumang oras.'
            : 'Disable it anytime in Deepfake tab → Floating Bubble, Settings → Configure Protection → Floating Bubble (Deepfake), or tap "Stop" in the "Guardia Floating Bubble" notification. Use "Hide this button" to hide it temporarily, or revoke "Appear on top" in Android Settings anytime.',
      ),
    ];

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Material(
              color: palette.surface,
              borderRadius: AppRadius.borderXl,
              elevation: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: AppRadius.borderXl,
                  border: Border.all(
                    color: palette.line,
                    width: palette.cardBorderWidth,
                  ),
                  boxShadow: palette.floatingShadows,
                ),
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const TintedIconBadge(
                                  iconName: 'layers',
                                  size: 44,
                                  iconSize: 21,
                                  tone: GuardiaTone.brand,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isTaglish
                                            ? 'PAHAYAG SA PRIVACY'
                                            : 'PRIVACY DISCLOSURE',
                                        style: AppTypography.eyebrow.copyWith(
                                          color: palette.isDark
                                              ? palette.brandLight
                                              : palette.brandDark,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        title,
                                        style: AppTypography.h2
                                            .copyWith(color: palette.ink),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              intro,
                              style: AppTypography.bodySoft.copyWith(
                                fontSize: 14.5,
                                height: 1.48,
                                color: palette.inkSoft,
                              ),
                            ),
                            const SizedBox(height: 14),
                            for (var i = 0; i < bullets.length; i++) ...[
                              if (i > 0) const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  color: palette.canvas,
                                  borderRadius: AppRadius.borderMd,
                                  border: Border.all(
                                    color: palette.line,
                                    width: palette.cardBorderWidth,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TintedIconBadge(
                                      iconName: bullets[i].icon,
                                      size: 32,
                                      iconSize: 16,
                                      radius: 10,
                                      tone: GuardiaTone.brand,
                                    ),
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            bullets[i].heading,
                                            style: AppTypography.label.copyWith(
                                              fontSize: 13.5,
                                              color: palette.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            bullets[i].body,
                                            style: AppTypography.meta.copyWith(
                                              fontSize: 13,
                                              height: 1.42,
                                              color: palette.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1, color: palette.line),
                    ),
                    PrimaryButton(
                      label: isTaglish
                          ? 'Payagan ang Bubble'
                          : 'Enable Bubble',
                      leadingIcon: 'layers',
                      minHeight: 50,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                    const SizedBox(height: 8),
                    SecondaryButton(
                      label: isTaglish ? 'Hindi muna' : 'Not now',
                      minHeight: 46,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
