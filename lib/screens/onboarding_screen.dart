import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// 3-step airy onboarding flow introducing Bantay, live personalization
/// (theme, language, large text), and a 1-tap offline scam scan demo.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.settings,
    required this.onUpdateSettings,
    required this.onComplete,
  });

  final AppSettings settings;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _DemoScanPhase {
  ready,
  scanning,
  caught,
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _totalSteps = 3;

  int _step = 0;
  int _direction = 1;

  bool _greetTapped = false;
  _DemoScanPhase _demoPhase = _DemoScanPhase.ready;
  Timer? _scanTimer;

  @override
  void dispose() {
    _scanTimer?.cancel();
    super.dispose();
  }

  void _triggerSelectionHaptic() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  void _goNext() {
    if (_step < _totalSteps - 1) {
      setState(() {
        _direction = 1;
        _step++;
      });
    } else {
      widget.onComplete();
    }
  }

  void _goBack() {
    if (_step <= 0) return;
    _scanTimer?.cancel();
    setState(() {
      _direction = -1;
      if (_demoPhase == _DemoScanPhase.scanning) {
        _demoPhase = _DemoScanPhase.ready;
      }
      _step--;
    });
  }

  void _handleGreetTap() {
    if (!_greetTapped) {
      setState(() => _greetTapped = true);
    }
  }

  void _selectTheme(AppThemeId themeId) {
    if (widget.settings.themeId == themeId) return;
    _triggerSelectionHaptic();
    widget.onUpdateSettings(widget.settings.copyWith(themeId: themeId));
  }

  void _selectLanguage(AppLanguage language) {
    if (widget.settings.language == language) return;
    _triggerSelectionHaptic();
    widget.onUpdateSettings(widget.settings.copyWith(language: language));
  }

  void _toggleBigText(bool enabled) {
    if (widget.settings.bigTextMode == enabled) return;
    _triggerSelectionHaptic();
    widget.onUpdateSettings(widget.settings.copyWith(bigTextMode: enabled));
  }

  void _runDemoScan() {
    if (_demoPhase != _DemoScanPhase.ready) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final skipScanDelay =
        disableAnimations || !widget.settings.scanAnimationEnabled;

    if (skipScanDelay) {
      if (widget.settings.hapticsEnabled) {
        HapticFeedback.mediumImpact();
      }
      setState(() => _demoPhase = _DemoScanPhase.caught);
      return;
    }

    setState(() => _demoPhase = _DemoScanPhase.scanning);
    _scanTimer?.cancel();
    _scanTimer = Timer(const Duration(milliseconds: 380), () {
      if (!mounted) return;
      if (widget.settings.hapticsEnabled) {
        HapticFeedback.mediumImpact();
      }
      setState(() => _demoPhase = _DemoScanPhase.caught);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) {
          _goBack();
        }
      },
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: _buildTopBar(
                context,
                palette,
                strings,
                disableAnimations,
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                reverseDuration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previousChildren) {
                  return Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      ...previousChildren,
                      ?currentChild,
                    ],
                  );
                },
                transitionBuilder: (child, animation) {
                  if (disableAnimations) return child;
                  final isIncoming = child.key == ValueKey<int>(_step);
                  final beginOffset = isIncoming
                      ? Offset(0.06 * _direction, 0)
                      : Offset(-0.06 * _direction, 0);
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: beginOffset,
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<int>(_step),
                  child: _buildStepBody(context, palette, strings),
                ),
              ),
            ),
            _buildBottomBar(context, palette, strings, disableAnimations),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
    bool disableAnimations,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final showBack = _step > 0;

    final backButton = AnimatedOpacity(
      duration: disableAnimations ? Duration.zero : AppDurations.selection,
      opacity: showBack ? 1.0 : 0.0,
      child: IgnorePointer(
        ignoring: !showBack,
        child: SpringButton(
          onPressed: _goBack,
          haptic: widget.settings.hapticsEnabled,
          borderRadius: AppRadius.borderSm,
          semanticLabel: strings.back,
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            alignment: Alignment.center,
            child: PixelIcon(
              'arrow-right',
              size: 20,
              color: palette.ink,
              flipX: true,
            ),
          ),
        ),
      ),
    );

    final skipButton = GhostButton(
      label: strings.skip,
      onPressed: widget.onComplete,
      minHeight: 48,
    );

    final progressDots = _StepProgressDots(
      currentStep: _step,
      totalSteps: _totalSteps,
      palette: palette,
      strings: strings,
      disableAnimations: disableAnimations,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackProgressBelow =
            textScale > 1.2 || constraints.maxWidth < 340;

        if (stackProgressBelow) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    backButton,
                    const Spacer(),
                    Flexible(child: skipButton),
                  ],
                ),
                const SizedBox(height: 6),
                progressDots,
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SizedBox(
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: backButton,
                ),
                progressDots,
                Align(
                  alignment: Alignment.centerRight,
                  child: skipButton,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStepBody(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    return switch (_step) {
      0 => _buildStepWelcome(context, palette, strings),
      1 => _buildStepComfortable(context, palette, strings),
      _ => _buildStepLiveScan(context, palette, strings),
    };
  }

  /// Step 0 — Welcome (open canvas, floating Bantay, tight display headline).
  Widget _buildStepWelcome(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minBodyHeight =
            (constraints.maxHeight - 40).clamp(0.0, double.infinity);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minBodyHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    StaggeredBlurReveal(
                      index: 0,
                      child: BantayMascot(
                        mood: _greetTapped
                            ? BantayMood.celebrate
                            : BantayMood.idle,
                        size: 168,
                        hapticsEnabled: widget.settings.hapticsEnabled,
                        onTap: _handleGreetTap,
                        semanticLabel: strings.isTaglish
                            ? 'Si Bantay. Pindutin para kumaway.'
                            : 'Bantay offline guardian mascot. Tap to wave.',
                      ),
                    ),
                    const SizedBox(height: 28),
                    StaggeredBlurReveal(
                      index: 1,
                      child: Column(
                        children: [
                          Text(
                            strings.onboard1Title,
                            textAlign: TextAlign.center,
                            style: AppTypography.display.copyWith(
                              color: palette.ink,
                              fontSize: 36,
                              height: 1.06,
                              letterSpacing: -1.1,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 340),
                            child: Text(
                              strings.onboard1Sub,
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySoft.copyWith(
                                color: palette.muted,
                                fontSize: 15.5,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 36),
                    StaggeredBlurReveal(
                      index: 2,
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 20,
                        runSpacing: 12,
                        children: [
                          _InlineFeatureItem(
                            iconName: 'wifi-off',
                            label: '100% Offline',
                            palette: palette,
                          ),
                          _InlineFeatureItem(
                            iconName: 'shield-check',
                            label: strings.isTaglish ? 'Walang Ads' : 'No Ads',
                            palette: palette,
                          ),
                          _InlineFeatureItem(
                            iconName: 'lock',
                            label: strings.isTaglish
                                ? 'Walang Data Sent'
                                : 'Zero Data Sent',
                            palette: palette,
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
      },
    );
  }

  /// Step 1 — Make It Comfortable (live Theme + Language + Large Text setup).
  Widget _buildStepComfortable(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    const themes = AppThemeId.values;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StaggeredBlurReveal(
                index: 0,
                child: Column(
                  children: [
                    BantayMascot(
                      mood: BantayMood.calm,
                      size: 92,
                      hapticsEnabled: widget.settings.hapticsEnabled,
                      semanticLabel: strings.isTaglish
                          ? 'Si Bantay na nagpapakita ng napiling tema'
                          : 'Bantay previewing your chosen theme',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      strings.onboard2Title,
                      textAlign: TextAlign.center,
                      style: AppTypography.h1.copyWith(
                        color: palette.ink,
                        fontSize: 28,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Text(
                        strings.onboard2Sub,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySoft.copyWith(
                          color: palette.muted,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              StaggeredBlurReveal(
                index: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final useTwoByTwo =
                        textScale > 1.35 || constraints.maxWidth < 310;

                    if (useTwoByTwo) {
                      return Column(
                        children: [
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _ThemeMiniSwatch(
                                    themeId: themes[0],
                                    selected:
                                        widget.settings.themeId == themes[0],
                                    hapticsEnabled:
                                        widget.settings.hapticsEnabled,
                                    disableAnimations: disableAnimations,
                                    onTap: () => _selectTheme(themes[0]),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _ThemeMiniSwatch(
                                    themeId: themes[1],
                                    selected:
                                        widget.settings.themeId == themes[1],
                                    hapticsEnabled:
                                        widget.settings.hapticsEnabled,
                                    disableAnimations: disableAnimations,
                                    onTap: () => _selectTheme(themes[1]),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _ThemeMiniSwatch(
                                    themeId: themes[2],
                                    selected:
                                        widget.settings.themeId == themes[2],
                                    hapticsEnabled:
                                        widget.settings.hapticsEnabled,
                                    disableAnimations: disableAnimations,
                                    onTap: () => _selectTheme(themes[2]),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _ThemeMiniSwatch(
                                    themeId: themes[3],
                                    selected:
                                        widget.settings.themeId == themes[3],
                                    hapticsEnabled:
                                        widget.settings.hapticsEnabled,
                                    disableAnimations: disableAnimations,
                                    onTap: () => _selectTheme(themes[3]),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        for (int i = 0; i < themes.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: _ThemeMiniSwatch(
                              themeId: themes[i],
                              selected: widget.settings.themeId == themes[i],
                              hapticsEnabled: widget.settings.hapticsEnabled,
                              disableAnimations: disableAnimations,
                              onTap: () => _selectTheme(themes[i]),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              StaggeredBlurReveal(
                index: 2,
                child: SurfaceCard(
                  radius: AppRadius.lg,
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _LanguagePreferenceRow(
                        selected: widget.settings.language,
                        strings: strings,
                        hapticsEnabled: widget.settings.hapticsEnabled,
                        disableAnimations: disableAnimations,
                        onSelect: _selectLanguage,
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 16,
                        endIndent: 16,
                        color: palette.line,
                      ),
                      _LargeTextPreferenceRow(
                        enabled: widget.settings.bigTextMode,
                        strings: strings,
                        onChanged: _toggleBigText,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Step 2 — Try a Live Scan (iMessage-style preview + instant verdict).
  Widget _buildStepLiveScan(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isCaught = _demoPhase == _DemoScanPhase.caught;
    final isScanning = _demoPhase == _DemoScanPhase.scanning;

    final BantayMood mascotMood = switch (_demoPhase) {
      _DemoScanPhase.ready => BantayMood.idle,
      _DemoScanPhase.scanning => BantayMood.scanning,
      _DemoScanPhase.caught => BantayMood.celebrate,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StaggeredBlurReveal(
                index: 0,
                child: Column(
                  children: [
                    BantayMascot(
                      mood: mascotMood,
                      size: 112,
                      hapticsEnabled: widget.settings.hapticsEnabled,
                      onTap: _demoPhase == _DemoScanPhase.ready
                          ? _runDemoScan
                          : null,
                      semanticLabel: isCaught
                          ? (strings.isTaglish
                              ? 'Nahuli ni Bantay ang pekeng SMS'
                              : 'Bantay celebrating the caught scam')
                          : (strings.isTaglish
                              ? 'Handa si Bantay na suriin ang sample SMS'
                              : 'Bantay ready to scan the sample SMS'),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      strings.onboard3Title,
                      textAlign: TextAlign.center,
                      style: AppTypography.h1.copyWith(
                        color: palette.ink,
                        fontSize: 28,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 350),
                      child: Text(
                        strings.onboard3Sub,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySoft.copyWith(
                          color: palette.muted,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              StaggeredBlurReveal(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // iMessage-style sender header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: disableAnimations
                                ? Duration.zero
                                : AppDurations.selection,
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isCaught
                                  ? palette.riskHighTint
                                  : palette.tintStrong,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: PixelIcon(
                              isCaught ? 'shield-ban' : 'message-square',
                              size: 12,
                              color:
                                  isCaught ? palette.riskHigh : palette.muted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Unknown · +63 917 ••• 4821',
                              style: AppTypography.meta.copyWith(
                                color: palette.muted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Soft iMessage chat bubble (tappable when ready)
                    SpringButton(
                      onPressed: _demoPhase == _DemoScanPhase.ready
                          ? _runDemoScan
                          : null,
                      enabled: _demoPhase == _DemoScanPhase.ready,
                      haptic: widget.settings.hapticsEnabled,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                        bottomLeft: Radius.circular(6),
                      ),
                      semanticLabel: strings.isTaglish
                          ? 'Sample na pekeng GCash text message'
                          : 'Sample fake GCash text message',
                      child: AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : AppDurations.selection,
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                            bottomRight: Radius.circular(20),
                            bottomLeft: Radius.circular(6),
                          ),
                          border: isCaught
                              ? Border.all(
                                  color: palette.riskHighBorder,
                                  width: 1.5,
                                )
                              : isScanning
                                  ? Border.all(
                                      color: palette.brand,
                                      width: 1.5,
                                    )
                                  : palette.showDefaultCardBorder
                                      ? Border.all(
                                          color: palette.line,
                                          width: palette.cardBorderWidth,
                                        )
                                      : null,
                          boxShadow: palette.cardShadows,
                        ),
                        child: _buildSampleSmsText(
                          palette,
                          highlightFlags: isCaught,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _buildVerdictReveal(
                palette: palette,
                strings: strings,
                isCaught: isCaught,
                disableAnimations: disableAnimations,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSampleSmsText(
    AppPalette palette, {
    required bool highlightFlags,
  }) {
    final baseStyle = AppTypography.body.copyWith(
      color: palette.ink,
      fontSize: 15.5,
      height: 1.5,
    );

    if (!highlightFlags) {
      return Text(
        'GCash: Your account will be suspended within 24 hours. Verify now: gcash-verify.xyz',
        style: baseStyle,
      );
    }

    final flagStyle = baseStyle.copyWith(
      color: palette.riskHigh,
      fontWeight: FontWeight.w700,
      backgroundColor: palette.riskHighTint,
    );

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          const TextSpan(text: 'GCash: Your account will be '),
          TextSpan(text: 'suspended within 24 hours', style: flagStyle),
          const TextSpan(text: '. Verify now: '),
          TextSpan(
            text: 'gcash-verify.xyz',
            style: flagStyle.copyWith(fontFamily: AppTypography.monoFamily),
          ),
        ],
      ),
    );
  }

  Widget _buildVerdictReveal({
    required AppPalette palette,
    required AppStrings strings,
    required bool isCaught,
    required bool disableAnimations,
  }) {
    final verdictLabel = strings.isTaglish
        ? '${strings.riskEyebrow(RiskLevel.high)} · 80/100'
        : 'HIGH RISK · 80/100';

    final content = isCaught
        ? SurfaceCard(
            key: const ValueKey<String>('caught_verdict'),
            radius: AppRadius.lg,
            padding: const EdgeInsets.all(16),
            color: palette.riskHighTint,
            borderColor: palette.riskHighBorder,
            borderWidth: 1.25,
            shadows: const [],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    PixelIcon(
                      'shield-ban',
                      size: 19,
                      color: palette.riskHigh,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        verdictLabel,
                        style: AppTypography.monoSmall.copyWith(
                          color: palette.riskHigh,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: palette.riskHighBorder.withValues(alpha: 0.75),
                ),
                const SizedBox(height: 12),
                _VerdictFlagLine(
                  iconName: 'globe',
                  title: strings.isTaglish
                      ? 'Pekeng lookalike domain'
                      : 'Fake lookalike domain',
                  snippet: 'gcash-verify.xyz',
                  palette: palette,
                ),
                const SizedBox(height: 10),
                _VerdictFlagLine(
                  iconName: 'clock',
                  title: strings.isTaglish
                      ? 'Pananakot at pagmamadali'
                      : 'Urgency threat',
                  snippet: 'suspended within 24 hours',
                  palette: palette,
                ),
              ],
            ),
          )
        : const SizedBox.shrink(
            key: ValueKey<String>('pending_verdict'),
          );

    if (disableAnimations) {
      return content;
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.08),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: content,
      ),
    );
  }

  Widget _buildBottomBar(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
    bool disableAnimations,
  ) {
    final Widget cta;
    if (_step == 0) {
      cta = PrimaryButton(
        key: const ValueKey<String>('cta_get_started'),
        label: strings.getStarted,
        trailingIcon: 'arrow-right',
        minHeight: 54,
        onPressed: _goNext,
      );
    } else if (_step == 1) {
      cta = PrimaryButton(
        key: const ValueKey<String>('cta_continue'),
        label: strings.next,
        trailingIcon: 'arrow-right',
        minHeight: 54,
        onPressed: _goNext,
      );
    } else {
      cta = switch (_demoPhase) {
        _DemoScanPhase.ready => PrimaryButton(
            key: const ValueKey<String>('cta_scan'),
            label: strings.onboardCatchCta,
            leadingIcon: 'zap',
            minHeight: 54,
            backgroundColor: palette.brand,
            foregroundColor: palette.isDark ? palette.canvas : palette.surface,
            onPressed: _runDemoScan,
          ),
        _DemoScanPhase.scanning => PrimaryButton(
            key: const ValueKey<String>('cta_scanning'),
            label: strings.scanningLabel,
            isLoading: true,
            minHeight: 54,
            onPressed: null,
          ),
        _DemoScanPhase.caught => PrimaryButton(
            key: const ValueKey<String>('cta_finish'),
            label: strings.onboardFinishCta,
            trailingIcon: 'arrow-right',
            minHeight: 54,
            onPressed: widget.onComplete,
          ),
      };
    }

    return Container(
      color: palette.canvas,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AnimatedSwitcher(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                child: cta,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepProgressDots extends StatelessWidget {
  const _StepProgressDots({
    required this.currentStep,
    required this.totalSteps,
    required this.palette,
    required this.strings,
    required this.disableAnimations,
  });

  final int currentStep;
  final int totalSteps;
  final AppPalette palette;
  final AppStrings strings;
  final bool disableAnimations;

  @override
  Widget build(BuildContext context) {
    final semantic = strings.isTaglish
        ? 'Hakbang ${currentStep + 1} sa $totalSteps'
        : 'Step ${currentStep + 1} of $totalSteps';

    return Semantics(
      label: semantic,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < totalSteps; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            AnimatedContainer(
              duration:
                  disableAnimations ? Duration.zero : AppDurations.nav,
              curve: Curves.easeOutCubic,
              width: i == currentStep ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == currentStep ? palette.brand : palette.tintStrong,
                borderRadius: AppRadius.borderPill,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineFeatureItem extends StatelessWidget {
  const _InlineFeatureItem({
    required this.iconName,
    required this.label,
    required this.palette,
  });

  final String iconName;
  final String label;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PixelIcon(iconName, size: 15, color: palette.brand),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: AppTypography.meta.copyWith(
              color: palette.inkSoft,
              fontWeight: FontWeight.w600,
              fontSize: 13,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}

class _ThemeMiniSwatch extends StatelessWidget {
  const _ThemeMiniSwatch({
    required this.themeId,
    required this.selected,
    required this.hapticsEnabled,
    required this.disableAnimations,
    required this.onTap,
  });

  final AppThemeId themeId;
  final bool selected;
  final bool hapticsEnabled;
  final bool disableAnimations;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final swatch = AppPalette.ofId(themeId);

    return Semantics(
      selected: selected,
      button: true,
      label: '${themeId.title}. ${themeId.subtitleTaglish}',
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderMd,
        child: AnimatedContainer(
          duration:
              disableAnimations ? Duration.zero : AppDurations.selection,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppRadius.borderMd,
            border: Border.all(
              color: selected
                  ? palette.brand
                  : palette.showDefaultCardBorder
                      ? palette.line
                      : Colors.transparent,
              width: selected ? 2.0 : palette.cardBorderWidth,
            ),
            boxShadow: palette.cardShadows,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Clean dual-tone swatch dot (theme canvas + brand accent core)
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: swatch.canvas,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: themeId == AppThemeId.araw
                        ? swatch.ink
                        : swatch.lineStrong,
                    width: themeId == AppThemeId.araw ? 1.8 : 1.0,
                  ),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: swatch.brand,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                themeId.title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta.copyWith(
                  color: selected ? palette.brand : palette.inkSoft,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 12.5,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguagePreferenceRow extends StatelessWidget {
  const _LanguagePreferenceRow({
    required this.selected,
    required this.strings,
    required this.hapticsEnabled,
    required this.disableAnimations,
    required this.onSelect,
  });

  final AppLanguage selected;
  final AppStrings strings;
  final bool hapticsEnabled;
  final bool disableAnimations;
  final ValueChanged<AppLanguage> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final labelText = strings.isTaglish ? 'Wika' : 'Language';

    final segmented = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.tint,
        borderRadius: AppRadius.borderSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final lang in AppLanguage.values)
            _LanguageSegmentButton(
              label: lang.label,
              selected: selected == lang,
              hapticsEnabled: hapticsEnabled,
              disableAnimations: disableAnimations,
              onTap: () => onSelect(lang),
            ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackControl = textScale > 1.1 || constraints.maxWidth < 340;

        if (stackControl) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _RowIconBadge(iconName: 'globe', palette: palette),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        labelText,
                        style: AppTypography.label.copyWith(
                          color: palette.ink,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: palette.tint,
                    borderRadius: AppRadius.borderSm,
                  ),
                  child: Row(
                    children: [
                      for (final lang in AppLanguage.values)
                        Expanded(
                          child: _LanguageSegmentButton(
                            label: lang.label,
                            selected: selected == lang,
                            hapticsEnabled: hapticsEnabled,
                            disableAnimations: disableAnimations,
                            onTap: () => onSelect(lang),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _RowIconBadge(iconName: 'globe', palette: palette),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  labelText,
                  style: AppTypography.label.copyWith(
                    color: palette.ink,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              segmented,
            ],
          ),
        );
      },
    );
  }
}

class _LanguageSegmentButton extends StatelessWidget {
  const _LanguageSegmentButton({
    required this.label,
    required this.selected,
    required this.hapticsEnabled,
    required this.disableAnimations,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool hapticsEnabled;
  final bool disableAnimations;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration:
              disableAnimations ? Duration.zero : AppDurations.selection,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? palette.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected && !palette.isDark
                ? const [
                    BoxShadow(
                      color: Color(0x12111614),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ]
                : const [],
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTypography.meta.copyWith(
              color: selected ? palette.ink : palette.muted,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              fontSize: 13.5,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _LargeTextPreferenceRow extends StatelessWidget {
  const _LargeTextPreferenceRow({
    required this.enabled,
    required this.strings,
    required this.onChanged,
  });

  final bool enabled;
  final AppStrings strings;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return MergeSemantics(
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => onChanged(!enabled),
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(AppRadius.lg),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _RowIconBadge(iconName: 'type', palette: palette),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            strings.largeTextTitle,
                            style: AppTypography.label.copyWith(
                              color: palette.ink,
                              fontSize: 15,
                            ),
                          ),
                          if (!strings.isTaglish)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    enabled ? palette.brandTint : palette.tint,
                                borderRadius: AppRadius.borderPill,
                              ),
                              child: Text(
                                'Aa+',
                                style: AppTypography.monoSmall.copyWith(
                                  color:
                                      enabled ? palette.brand : palette.muted,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        strings.largeTextSubtitle,
                        style: AppTypography.meta.copyWith(
                          color: palette.muted,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Switch.adaptive(
                  value: enabled,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RowIconBadge extends StatelessWidget {
  const _RowIconBadge({
    required this.iconName,
    required this.palette,
  });

  final String iconName;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: palette.brandTint,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: PixelIcon(iconName, size: 18, color: palette.brand),
    );
  }
}

class _VerdictFlagLine extends StatelessWidget {
  const _VerdictFlagLine({
    required this.iconName,
    required this.title,
    required this.snippet,
    required this.palette,
  });

  final String iconName;
  final String title;
  final String snippet;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: PixelIcon(iconName, size: 16, color: palette.riskHigh),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.label.copyWith(
                  color: palette.ink,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                snippet,
                style: AppTypography.monoSmall.copyWith(
                  color: palette.riskHigh,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
