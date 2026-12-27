// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/app_changelog.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

/// Offline bilingual release history & Play Store update handoff screen,
/// accessible from Settings → Changelog (or tapping the Guardia version row).
class ChangelogScreen extends StatelessWidget {
  const ChangelogScreen({
    super.key,
    required this.settings,
    this.androidBridge,
    this.rulesVersion,
  });

  final AppSettings settings;
  final AndroidBridge? androidBridge;
  final String? rulesVersion;

  bool get _isTaglish => settings.language == AppLanguage.taglish;

  Future<void> _checkPlayStoreUpdates(BuildContext context) async {
    if (settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await androidBridge?.openPlayStoreListing() ?? false;
    if (!context.mounted || opened) return;
    await Clipboard.setData(
      const ClipboardData(text: AndroidBridge.playStoreWebUrl),
    );
    if (!context.mounted) return;
    showGuardiaSnackBar(
      context,
      SnackBar(
        content: Text(
          _isTaglish
              ? 'Hindi mabuksan ang Play Store. Nakopya ang link ng Guardia.'
              : 'Could not open Play Store. Copied Guardia listing link.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = _isTaglish;
    final backLabel = isTl ? 'Bumalik' : 'Back';
    final effectiveRules = rulesVersion ?? AppReleaseInfo.bundledRulesVersion;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Full-Bleed GuardiaHeroCanopy Version Header + Play Store Handoff
            GuardiaHeroCanopy(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
              bottomRadius: 26,
              radarCenter: const Alignment(0.86, -0.2),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Tooltip(
                            message: backLabel,
                            child: SpringButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              haptic: settings.hapticsEnabled,
                              borderRadius: AppRadius.borderPill,
                              semanticLabel: backLabel,
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: GuardiaHeroCanopy.glassFill,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: GuardiaHeroCanopy.glassBorder,
                                    width: 0.75,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: const PixelIcon(
                                  'arrow-right',
                                  size: 18,
                                  color: GuardiaHeroCanopy.ink,
                                  flipX: true,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isTl ? 'Mga Update (Changelog)' : 'Changelog',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.h2.copyWith(
                                fontSize: 20,
                                color: GuardiaHeroCanopy.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: GuardiaHeroCanopy.glassFill,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(13),
                              ),
                              border: Border.all(
                                color: GuardiaHeroCanopy.glassBorder,
                                width: 0.75,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const GuardiaLogo(
                              size: 26,
                              color: GuardiaHeroCanopy.ink,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Guardia ${AppReleaseInfo.appVersionLabel}',
                                  style: AppTypography.h2.copyWith(
                                    color: GuardiaHeroCanopy.ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Rules v$effectiveRules · Build ${AppReleaseInfo.buildNumber} · Offline-first',
                                  style: AppTypography.monoSmall.copyWith(
                                    color: GuardiaHeroCanopy.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: isTl
                            ? 'Tingnan ang Update sa Play Store'
                            : 'Check for Updates on Play Store',
                        leadingIcon: 'external-link',
                        minHeight: 46,
                        borderRadius: AppRadius.borderPill,
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF0A1512),
                        onPressed: () => _checkPlayStoreUpdates(context),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isTl
                            ? 'Offline-first ang Guardia — bubuksan nito ang Google Play Store app mo para makita kung may bagong bersyon.'
                            : 'Guardia is offline-first — this opens Google Play Store directly so you can check for newer releases.',
                        style: AppTypography.meta.copyWith(
                          fontSize: 12,
                          color: GuardiaHeroCanopy.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Release Timeline Cards
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EditorialSectionHeader(
                        title: isTl
                            ? 'KASAYSAYAN NG RELEASE'
                            : 'RELEASE HISTORY',
                        count: AppChangelog.releases.length,
                        leadingIcon: 'layers',
                        padding: const EdgeInsets.only(
                          left: 4,
                          right: 4,
                          bottom: 10,
                        ),
                      ),
                      for (
                        var i = 0;
                        i < AppChangelog.releases.length;
                        i++
                      ) ...[
                        if (i > 0) const SizedBox(height: 14),
                        StaggeredBlurReveal(
                          index: i,
                          child: _ReleaseCard(
                            release: AppChangelog.releases[i],
                            isTaglish: isTl,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({required this.release, required this.isTaglish});

  final ChangelogRelease release;
  final bool isTaglish;

  ({Color bg, Color fg, Color border}) _tagColors(
    ChangelogTag tag,
    AppPalette palette,
  ) {
    return switch (tag) {
      ChangelogTag.added => (
        bg: palette.brandTint,
        fg: palette.isDark ? palette.brandLight : palette.brandDark,
        border: palette.brandBorder,
      ),
      ChangelogTag.security => (
        bg: palette.riskHighTint,
        fg: palette.riskHigh,
        border: palette.riskHighBorder,
      ),
      ChangelogTag.improved => (
        bg: palette.surfaceMuted,
        fg: palette.ink,
        border: palette.lineStrong,
      ),
      ChangelogTag.fixed => (
        bg: palette.riskLowTint,
        fg: palette.riskLow,
        border: palette.riskLowBorder,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: release.isLatest
                      ? palette.ctaFill
                      : palette.surfaceMuted,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  release.version,
                  style: AppTypography.monoSmall.copyWith(
                    color: release.isLatest ? palette.ctaInk : palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (release.isLatest)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: palette.brandTint,
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(
                      color: palette.brandBorder.withValues(alpha: 0.75),
                      width: 0.75,
                    ),
                  ),
                  child: Text(
                    isTaglish ? 'PINAKABAGO' : 'LATEST',
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 10,
                      color: palette.isDark
                          ? palette.brandLight
                          : palette.brandDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              Text(
                release.date(isTaglish: isTaglish),
                style: AppTypography.meta.copyWith(
                  fontSize: 12.5,
                  color: palette.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            release.headline(isTaglish: isTaglish),
            style: AppTypography.title.copyWith(
              fontSize: 17,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: palette.line),
          const SizedBox(height: 12),
          for (var i = 0; i < release.items.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: 12),
              Divider(height: 1, color: palette.line),
              const SizedBox(height: 12),
            ],
            Builder(
              builder: (context) {
                final item = release.items[i];
                final colors = _tagColors(item.tag, palette);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.bg,
                            borderRadius: AppRadius.borderPill,
                            border: Border.all(
                              color: colors.border.withValues(alpha: 0.75),
                              width: 0.75,
                            ),
                          ),
                          child: Text(
                            item.tag.label(isTaglish: isTaglish),
                            style: AppTypography.monoSmall.copyWith(
                              fontSize: 10,
                              letterSpacing: 0.4,
                              fontWeight: FontWeight.w700,
                              color: colors.fg,
                            ),
                          ),
                        ),
                        Text(
                          item.title(isTaglish: isTaglish),
                          style: AppTypography.label.copyWith(
                            fontSize: 14.5,
                            color: palette.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.detail(isTaglish: isTaglish),
                      style: AppTypography.bodySoft.copyWith(
                        fontSize: 13.8,
                        height: 1.46,
                        color: palette.inkSoft,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
