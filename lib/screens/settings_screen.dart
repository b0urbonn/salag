// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Dedicated Settings, Interactive Bantay Playground & Themes Studio (`Tab 3: Ayos`).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.history,
    required this.onUpdateSettings,
    required this.onReplayOnboarding,
    required this.androidBridge,
  });

  final AppSettings settings;
  final List<AnalysisResult> history;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onReplayOnboarding;
  final AndroidBridge androidBridge;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const List<_PlaygroundMoodSpec> _playgroundMoods = [
    _PlaygroundMoodSpec(
      mood: BantayMood.idle,
      chipLabel: 'Idle',
      voiceLine:
          'Handa na akong magbantay! Mag-paste ka lang ng text kapag may duda ka.',
    ),
    _PlaygroundMoodSpec(
      mood: BantayMood.scanning,
      chipLabel: 'Sinusuri',
      voiceLine:
          'Tinitingnan ko nang mabuti ang links, urgency, at OTP traps — 100% offline.',
    ),
    _PlaygroundMoodSpec(
      mood: BantayMood.caution,
      chipLabel: 'Mag-ingat',
      voiceLine:
          'Hmm, may kahina-hinala rito. I-verify muna sa opisyal na app bago kumilos.',
    ),
    _PlaygroundMoodSpec(
      mood: BantayMood.danger,
      chipLabel: 'Bawal Click!',
      voiceLine:
          'Hinto muna! Malakas ang senyales ng scam — huwag mag-click o magbigay ng OTP.',
    ),
    _PlaygroundMoodSpec(
      mood: BantayMood.calm,
      chipLabel: 'Ayos!',
      voiceLine:
          'Mukhang kalmado ang mensahe, pero second opinion lang ito — mag-ingat pa rin!',
    ),
    _PlaygroundMoodSpec(
      mood: BantayMood.celebrate,
      chipLabel: 'Huli Ka!',
      voiceLine:
          'Galing! Naka-iwas na naman sa scam ang pamilya. I-share na ang paalala sa Family GC!',
    ),
  ];

  int _moodIndex = 0;

  _PlaygroundMoodSpec get _activeMoodSpec => _playgroundMoods[_moodIndex];

  void _cycleMood() {
    setState(() {
      _moodIndex = (_moodIndex + 1) % _playgroundMoods.length;
    });
  }

  void _selectMood(int index) {
    if (_moodIndex == index) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _moodIndex = index;
    });
  }

  void _selectTheme(AppThemeId themeId) {
    if (widget.settings.themeId == themeId) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    widget.onUpdateSettings(widget.settings.copyWith(themeId: themeId));
  }

  void _toggleBigText(bool next) {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    widget.onUpdateSettings(widget.settings.copyWith(bigTextMode: next));
  }

  void _toggleScanAnimation(bool next) {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    widget.onUpdateSettings(
      widget.settings.copyWith(scanAnimationEnabled: next),
    );
  }

  void _toggleHaptics(bool next) {
    if (next) {
      HapticFeedback.selectionClick();
    }
    widget.onUpdateSettings(widget.settings.copyWith(hapticsEnabled: next));
  }

  Future<void> _copyText(String text, String toastMessage) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(toastMessage)));
  }

  Future<void> _openExternalLink(
    String url, {
    required String fallbackCopyText,
    required String fallbackToast,
  }) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await widget.androidBridge.openExternalUrl(url);
    if (!mounted) return;
    if (!opened) {
      await _copyText(fallbackCopyText, fallbackToast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final redFlagCount = widget.history
        .where((item) => item.riskLevel != RiskLevel.low)
        .length;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 116),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Header
                StaggeredBlurReveal(
                  index: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ayos at Tema',
                        style: AppTypography.h1.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'I-customize ang hitsura, laki ng letra, at galaw ni Bantay.',
                        style: AppTypography.bodyMuted.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 2. Interactive Bantay Playground Card
                StaggeredBlurReveal(
                  index: 1,
                  child: _BantayPlaygroundCard(
                    moods: _playgroundMoods,
                    activeIndex: _moodIndex,
                    activeSpec: _activeMoodSpec,
                    hapticsEnabled: widget.settings.hapticsEnabled,
                    onTapMascot: _cycleMood,
                    onSelectMood: _selectMood,
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Local Safety Bento Stats Strip (100% offline, strictly from history)
                StaggeredBlurReveal(
                  index: 2,
                  child: _LocalSafetyBentoStrip(
                    totalChecked: widget.history.length,
                    redFlagCount: redFlagCount,
                  ),
                ),
                const SizedBox(height: 24),

                // 4. Theme Studio (TEMA AT KULAY)
                StaggeredBlurReveal(
                  index: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'TEMA AT KULAY',
                        style: AppTypography.eyebrow.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Piliin ang kulay na pinakakomportable sa mata mo.',
                        style: AppTypography.meta.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ThemeStudioGrid(
                        selectedThemeId: widget.settings.themeId,
                        onSelectTheme: _selectTheme,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // 5. Senior Comfort & Motion Card (GINHAWA AT GALAW)
                StaggeredBlurReveal(
                  index: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'GINHAWA AT GALAW',
                        style: AppTypography.eyebrow.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _ComfortAndMotionCard(
                        settings: widget.settings,
                        onToggleBigText: _toggleBigText,
                        onToggleScanAnimation: _toggleScanAnimation,
                        onToggleHaptics: _toggleHaptics,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // 6. Gabay at Pribasiya + Creator Footer
                StaggeredBlurReveal(
                  index: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'GABAY AT PRIBASIYA',
                        style: AppTypography.eyebrow.copyWith(
                          color: palette.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SurfaceCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Gabay para sa Pamilya',
                              style: AppTypography.title.copyWith(
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ipakita ulit kina Nanay o Tatay ang maikling tour ni Bantay kung paano mag-check ng text.',
                              style: AppTypography.meta.copyWith(
                                color: palette.muted,
                              ),
                            ),
                            const SizedBox(height: 14),
                            SecondaryButton(
                              label: 'Ulitin ang Onboarding ni Bantay',
                              leadingIcon: 'refresh-cw',
                              minHeight: 50,
                              onPressed: widget.onReplayOnboarding,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _ZeroPermissionPrivacyCard(),
                      const SizedBox(height: 14),
                      _CreatorFooterCard(
                        onOpenPortfolio: () => _openExternalLink(
                          'https://b0urbonn.github.io',
                          fallbackCopyText: 'https://b0urbonn.github.io',
                          fallbackToast: 'Nakopya ang link: b0urbonn.github.io',
                        ),
                        onOpenEmail: () => _openExternalLink(
                          'mailto:infotech.dale03@gmail.com',
                          fallbackCopyText: 'infotech.dale03@gmail.com',
                          fallbackToast:
                              'Nakopya ang email: infotech.dale03@gmail.com',
                        ),
                        onOpenFacebook: () => _openExternalLink(
                          'https://www.facebook.com/deyllee',
                          fallbackCopyText: 'https://www.facebook.com/deyllee',
                          fallbackToast:
                              'Nakopya ang link: facebook.com/deyllee',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

@immutable
class _PlaygroundMoodSpec {
  const _PlaygroundMoodSpec({
    required this.mood,
    required this.chipLabel,
    required this.voiceLine,
  });

  final BantayMood mood;
  final String chipLabel;
  final String voiceLine;
}

Color _moodAccentColor(BantayMood mood, AppPalette palette) {
  return switch (mood) {
    BantayMood.danger => palette.riskHigh,
    BantayMood.caution => palette.riskMedium,
    BantayMood.idle ||
    BantayMood.listening ||
    BantayMood.scanning ||
    BantayMood.calm ||
    BantayMood.celebrate =>
      palette.brand,
  };
}

Color _onAccentColor(AppPalette palette) {
  return palette.isDark ? palette.canvas : palette.surface;
}

class _BantayPlaygroundCard extends StatelessWidget {
  const _BantayPlaygroundCard({
    required this.moods,
    required this.activeIndex,
    required this.activeSpec,
    required this.hapticsEnabled,
    required this.onTapMascot,
    required this.onSelectMood,
  });

  final List<_PlaygroundMoodSpec> moods;
  final int activeIndex;
  final _PlaygroundMoodSpec activeSpec;
  final bool hapticsEnabled;
  final VoidCallback onTapMascot;
  final ValueChanged<int> onSelectMood;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final activeAccent = _moodAccentColor(activeSpec.mood, palette);

    return SurfaceCard(
      color: palette.brandTint,
      borderColor: palette.brandBorder,
      shadows: const [],
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top eyebrow + live mood status chip
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Text(
                'BANTAY PLAYGROUND',
                style: AppTypography.eyebrow.copyWith(
                  color: palette.brandDark,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: activeAccent.withValues(alpha: 0.45),
                    width: palette.cardBorderWidth,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: activeAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        activeSpec.chipLabel,
                        style: AppTypography.label.copyWith(
                          fontSize: 12.5,
                          color: activeAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Rigged Interactive Bantay Stage
          Center(
            child: BantayMascot(
              mood: activeSpec.mood,
              size: 124,
              hapticsEnabled: hapticsEnabled,
              onTap: onTapMascot,
              semanticLabel:
                  'Si Bantay, mood: ${activeSpec.chipLabel}. Pindutin para magpalit ng reaksyon.',
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Pindutin si Bantay',
              style: AppTypography.meta.copyWith(
                fontSize: 12.5,
                color: palette.brandDark,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Playful Taglish Voice Line Bubble
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: AppRadius.borderMd,
              border: Border.all(
                color: palette.brandBorder,
                width: palette.cardBorderWidth,
              ),
            ),
            child: AnimatedSwitcher(
              duration: disableAnimations
                  ? Duration.zero
                  : AppDurations.selection,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: Text(
                '"${activeSpec.voiceLine}"',
                key: ValueKey(activeSpec.mood),
                textAlign: TextAlign.center,
                style: AppTypography.bodySoft.copyWith(
                  fontSize: 14.5,
                  color: palette.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Mood Selector Pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: List.generate(moods.length, (i) {
              final spec = moods[i];
              final selected = i == activeIndex;
              final pillAccent = _moodAccentColor(spec.mood, palette);
              return SpringButton(
                haptic: false,
                borderRadius: AppRadius.borderPill,
                semanticLabel: 'Mood: ${spec.chipLabel}',
                onPressed: () => onSelectMood(i),
                child: AnimatedContainer(
                  duration: disableAnimations
                      ? Duration.zero
                      : AppDurations.selection,
                  curve: Curves.easeOutCubic,
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? pillAccent : palette.surface,
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(
                      color: selected ? pillAccent : palette.brandBorder,
                      width: palette.cardBorderWidth,
                    ),
                  ),
                  child: Text(
                    spec.chipLabel,
                    style: AppTypography.label.copyWith(
                      fontSize: 13,
                      color: selected
                          ? _onAccentColor(palette)
                          : palette.inkSoft,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _LocalSafetyBentoStrip extends StatelessWidget {
  const _LocalSafetyBentoStrip({
    required this.totalChecked,
    required this.redFlagCount,
  });

  final int totalChecked;
  final int redFlagCount;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return SurfaceCard(
      color: palette.tint,
      borderColor: palette.line,
      shadows: const [],
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackVertically =
              constraints.maxWidth < 310 || textScale >= 1.5;
          final items = [
            _BentoMetricData(
              label: 'NA-CHECK',
              value: '$totalChecked',
              valueColor: palette.ink,
            ),
            _BentoMetricData(
              label: 'RED FLAGS',
              value: '$redFlagCount',
              valueColor: redFlagCount > 0 ? palette.riskHigh : palette.ink,
            ),
            _BentoMetricData(
              label: 'OFFLINE',
              value: '100%',
              valueColor: palette.brand,
            ),
          ];

          if (stackVertically) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1, color: palette.lineStrong),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          items[i].label,
                          style: AppTypography.eyebrow.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        items[i].value,
                        style: AppTypography.monoScore.copyWith(
                          color: items[i].valueColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: palette.lineStrong.withValues(alpha: 0.7),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            items[i].label,
                            textAlign: TextAlign.center,
                            style: AppTypography.eyebrow.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              items[i].value,
                              style: AppTypography.monoScore.copyWith(
                                color: items[i].valueColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

@immutable
class _BentoMetricData {
  const _BentoMetricData({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;
}

class _ThemeStudioGrid extends StatelessWidget {
  const _ThemeStudioGrid({
    required this.selectedThemeId,
    required this.onSelectTheme,
  });

  final AppThemeId selectedThemeId;
  final ValueChanged<AppThemeId> onSelectTheme;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final themes = AppThemeId.values;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useSingleColumn =
            constraints.maxWidth < 310 || textScale >= 1.55;

        if (useSingleColumn) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < themes.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _ThemePreviewCard(
                  themeId: themes[i],
                  isSelected: selectedThemeId == themes[i],
                  onTap: () => onSelectTheme(themes[i]),
                ),
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (var i = 0; i < themes.length; i += 2) {
          if (i > 0) rows.add(const SizedBox(height: 12));
          final first = themes[i];
          final second = i + 1 < themes.length ? themes[i + 1] : null;
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _ThemePreviewCard(
                      themeId: first,
                      isSelected: selectedThemeId == first,
                      onTap: () => onSelectTheme(first),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: second != null
                        ? _ThemePreviewCard(
                            themeId: second,
                            isSelected: selectedThemeId == second,
                            onTap: () => onSelectTheme(second),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.themeId,
    required this.isSelected,
    required this.onTap,
  });

  final AppThemeId themeId;
  final bool isSelected;
  final VoidCallback onTap;

  String get _themeIconName {
    return switch (themeId) {
      AppThemeId.sage => 'shield',
      AppThemeId.manila => 'palette',
      AppThemeId.gabi => 'moon',
      AppThemeId.araw => 'sun',
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final swatch = AppPalette.ofId(themeId);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${themeId.title}. ${themeId.subtitleTaglish}',
      child: SpringButton(
        haptic: false,
        borderRadius: AppRadius.borderLg,
        onPressed: onTap,
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : AppDurations.selection,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppRadius.borderLg,
            border: Border.all(
              color: isSelected ? palette.brand : palette.line,
              width: isSelected ? 2.0 : palette.cardBorderWidth,
            ),
            boxShadow: palette.cardShadows,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Miniature live UI preview rendered using AppPalette.ofId(themeId)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: swatch.canvas,
                  borderRadius: AppRadius.borderSm,
                  border: Border.all(
                    color: swatch.line,
                    width: swatch.cardBorderWidth,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Mini app top bar with brand pill & theme mode glyph
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: swatch.brandTint,
                            borderRadius: AppRadius.borderPill,
                            border: Border.all(
                              color: swatch.brandBorder,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: swatch.brand,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                width: 22,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: swatch.brandDark,
                                  borderRadius: AppRadius.borderPill,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PixelIcon(
                          _themeIconName,
                          size: 13,
                          color: swatch.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),

                    // Mini elevated surface card
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: swatch.surface,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(8),
                        ),
                        border: Border.all(
                          color: swatch.line,
                          width: swatch.cardBorderWidth,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 68,
                            height: 5,
                            decoration: BoxDecoration(
                              color: swatch.ink,
                              borderRadius: AppRadius.borderPill,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            width: 46,
                            height: 4,
                            decoration: BoxDecoration(
                              color: swatch.muted.withValues(alpha: 0.55),
                              borderRadius: AppRadius.borderPill,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 7),

                    // Mini primary CTA bar
                    Container(
                      height: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: swatch.ctaFill,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(6),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 34,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: swatch.ctaInk.withValues(alpha: 0.9),
                          borderRadius: AppRadius.borderPill,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Theme Title + Active Check Badge
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      themeId.title,
                      style: AppTypography.title.copyWith(
                        fontSize: 15.5,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedContainer(
                    duration: disableAnimations
                        ? Duration.zero
                        : AppDurations.selection,
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: isSelected ? palette.brand : palette.tint,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? palette.brand : palette.lineStrong,
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: isSelected
                        ? PixelIcon(
                            'check',
                            size: 13,
                            color: _onAccentColor(palette),
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                themeId.subtitleTaglish,
                style: AppTypography.meta.copyWith(
                  fontSize: 12.5,
                  color: palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComfortAndMotionCard extends StatelessWidget {
  const _ComfortAndMotionCard({
    required this.settings,
    required this.onToggleBigText,
    required this.onToggleScanAnimation,
    required this.onToggleHaptics,
  });

  final AppSettings settings;
  final ValueChanged<bool> onToggleBigText;
  final ValueChanged<bool> onToggleScanAnimation;
  final ValueChanged<bool> onToggleHaptics;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Malaking Letra (Aa+) + live inline preview strip
          _SettingsToggleRow(
            iconName: 'type',
            title: 'Malaking Letra (Aa+)',
            subtitle:
                'Mas malalaking text para madaling basahin ng magulang o senior',
            value: settings.bigTextMode,
            onChanged: onToggleBigText,
          ),
          const SizedBox(height: 8),
          AnimatedContainer(
            duration: disableAnimations
                ? Duration.zero
                : AppDurations.selection,
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: settings.bigTextMode ? palette.brandTint : palette.canvas,
              borderRadius: AppRadius.borderSm,
              border: Border.all(
                color: settings.bigTextMode
                    ? palette.brandBorder
                    : palette.line,
                width: palette.cardBorderWidth,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  settings.bigTextMode
                      ? 'PREVIEW · MALAKING LETRA AKTIBO'
                      : 'PREVIEW · KARANIWANG LAKI',
                  style: AppTypography.monoSmall.copyWith(
                    color: settings.bigTextMode
                        ? palette.brandDark
                        : palette.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Huwag i-click ang link. I-verify muna sa opisyal na app.',
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: settings.bigTextMode ? 16.5 : 14.5,
                    fontWeight: settings.bigTextMode
                        ? FontWeight.w500
                        : FontWeight.w400,
                    color: palette.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: palette.line),
          const SizedBox(height: 4),

          // 2. Bantay Scan Animation
          _SettingsToggleRow(
            iconName: 'zap',
            title: 'Bantay Scan Animation',
            subtitle: 'Maikling radar scan animation bago lumabas ang resulta',
            value: settings.scanAnimationEnabled,
            onChanged: onToggleScanAnimation,
          ),
          const SizedBox(height: 4),
          Divider(height: 1, color: palette.line),
          const SizedBox(height: 4),

          // 3. Haptic Feedback
          _SettingsToggleRow(
            iconName: 'sliders',
            title: 'Haptic Feedback',
            subtitle: 'Mahinang vibration sa bawat pindot',
            value: settings.hapticsEnabled,
            onChanged: onToggleHaptics,
          ),
        ],
      ),
    );
  }
}

class _SettingsToggleRow extends StatelessWidget {
  const _SettingsToggleRow({
    required this.iconName,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String iconName;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Semantics(
      toggled: value,
      label: '$title. $subtitle',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderMd,
        child: InkWell(
          borderRadius: AppRadius.borderMd,
          onTap: () => onChanged(!value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: palette.brandTint,
                      borderRadius: AppRadius.borderSm,
                    ),
                    alignment: Alignment.center,
                    child: PixelIcon(
                      iconName,
                      size: 20,
                      color: palette.brand,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTypography.title.copyWith(
                            fontSize: 16,
                            color: palette.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: AppTypography.meta.copyWith(
                            fontSize: 13,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ExcludeSemantics(
                    child: Switch.adaptive(
                      value: value,
                      onChanged: onChanged,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ZeroPermissionPrivacyCard extends StatelessWidget {
  const _ZeroPermissionPrivacyCard();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SurfaceCard(
      color: palette.brandTint,
      borderColor: palette.brandBorder,
      shadows: const [],
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PrivacyPill(
                iconName: 'wifi-off',
                label: '100% Offline',
              ),
              _PrivacyPill(
                iconName: 'lock',
                label: '0 Permissions',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '0 Permissions · Walang Internet · Walang Account · Walang Ads',
            style: AppTypography.title.copyWith(
              fontSize: 17,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Walang internet permission ang Hinto Muna. Lahat ng sinusuring mensahe, tema, at history ay nananatili lang sa sarili mong device — walang server at walang tracker.',
            style: AppTypography.bodySoft.copyWith(color: palette.inkSoft),
          ),
        ],
      ),
    );
  }
}

class _PrivacyPill extends StatelessWidget {
  const _PrivacyPill({
    required this.iconName,
    required this.label,
  });

  final String iconName;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: palette.brandBorder,
          width: palette.cardBorderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(iconName, size: 14, color: palette.brandDark),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(
                fontSize: 12.5,
                color: palette.brandDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreatorFooterCard extends StatelessWidget {
  const _CreatorFooterCard({
    required this.onOpenPortfolio,
    required this.onOpenEmail,
    required this.onOpenFacebook,
  });

  final VoidCallback onOpenPortfolio;
  final VoidCallback onOpenEmail;
  final VoidCallback onOpenFacebook;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TUNGKOL SA APP',
            style: AppTypography.eyebrow.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              HintoLogo(size: 26, color: palette.brand),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Gawa ni Raphael Dale Ogbac · Pixel6',
                  style: AppTypography.title.copyWith(color: palette.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'May nakitang bagong scam text pattern sa Pilipinas na gusto mong maidagdag? Mag-send lang ng feedback o mensahe.',
            style: AppTypography.bodyMuted.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SecondaryButton(
                label: 'b0urbonn.github.io',
                leadingIcon: 'globe',
                minHeight: 48,
                fullWidth: false,
                onPressed: onOpenPortfolio,
              ),
              SecondaryButton(
                label: 'infotech.dale03@gmail.com',
                leadingIcon: 'clipboard-copy',
                minHeight: 48,
                fullWidth: false,
                onPressed: onOpenEmail,
              ),
              SecondaryButton(
                label: 'Facebook',
                leadingIcon: 'external-link',
                minHeight: 48,
                fullWidth: false,
                onPressed: onOpenFacebook,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
