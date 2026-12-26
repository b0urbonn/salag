import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'guardia_ui_kit.dart';
import 'spring_button.dart';

/// Prominent in-app disclosure modal required by Google Play User Data &
/// Default SMS Handler policies before requesting sensitive SMS/Contacts access.
///
/// Always lets the user decline gracefully without blocking the rest of Guardia
/// (Text Check, Link X-Ray, Video Call Guard, Emergency Rescue, Learn).
Future<bool> showProminentDisclosureDialog({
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
      return _ProminentDisclosureDialog(isTaglish: isTaglish);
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

class _ProminentDisclosureDialog extends StatelessWidget {
  const _ProminentDisclosureDialog({required this.isTaglish});

  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final title = isTaglish
        ? 'Bago gawing Default SMS App'
        : 'Before enabling Default SMS';
    final intro = isTaglish
        ? 'Para gumana ang Messages inbox at offline scam alerts, hihingin ng Guardia ang Android Default SMS role at mga sumusunod na lokal na access:'
        : 'To power the Messages inbox and offline scam alerts, Guardia requests the Android Default SMS role and local access to:';

    final bullets = <({String icon, String heading, String body})>[
      (
        icon: 'message-square',
        heading: isTaglish
            ? 'Mga SMS Message (READ / RECEIVE / SEND SMS)'
            : 'SMS Messages (READ / RECEIVE / SEND SMS)',
        body: isTaglish
            ? 'Binabasa at sinusuri nang lokal sa phone mo para ipakita ang inbox, magpadala ng reply, at magbigay ng babala sa scam.'
            : 'Read and scanned locally on your phone to display conversations, send replies, and warn against scam texts.',
      ),
      (
        icon: 'shield-check',
        heading: isTaglish
            ? 'Mga Contact (READ_CONTACTS · Opsyonal)'
            : 'Contacts (READ_CONTACTS · Optional)',
        body: isTaglish
            ? 'Ginagamit lang sa device para ipakita ang pangalan ng naka-save na contact. Gumagana pa rin ang SMS kahit tanggihan.'
            : 'Used strictly on-device to show saved names in threads and compose search. SMS still works if declined.',
      ),
      (
        icon: 'wifi-off',
        heading: isTaglish
            ? '100% Offline SMS · Pribado sa Device'
            : '100% Offline SMS · Private on Device',
        body: isTaglish
            ? 'Ang iyong mga SMS at contact ay hindi kailanman ina-upload o ibinabahagi. Puwede mong tanggihan ito o palitan ang Default SMS App anumang oras — gumagana pa rin ang Scam Check, Link X-Ray, Call Guard, at CallBlock.'
            : 'Your SMS messages and contacts are never uploaded or shared. You can decline now or switch Default SMS App anytime — Scam Check, Link X-Ray, Call Guard, and CallBlock keep working.',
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
                                  iconName: 'lock',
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
                      label: isTaglish ? 'Magpatuloy' : 'Continue',
                      leadingIcon: 'shield-check',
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
