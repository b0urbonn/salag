import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// 4-step interactive onboarding flow introducing Bantay, live readability
/// setup, the 4-theme studio, and a hands-on first scam catch.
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
  static const int _totalSteps = 4;

  int _step = 0;
  int _direction = 1;

  // Step 0 state
  bool _greetTapped = false;

  // Step 1 state (0 = Para sa Akin, 1 = Senior / Big Text, 2 = Family GC)
  late int _selectedProfileIndex;

  // Step 3 state
  _DemoScanPhase _demoPhase = _DemoScanPhase.ready;
  Timer? _scanTimer;

  @override
  void initState() {
    super.initState();
    _selectedProfileIndex = widget.settings.bigTextMode ? 1 : 0;
  }

  @override
  void didUpdateWidget(covariant OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.bigTextMode != widget.settings.bigTextMode) {
      if (widget.settings.bigTextMode) {
        _selectedProfileIndex = 1;
      } else if (_selectedProfileIndex == 1) {
        _selectedProfileIndex = 0;
      }
    }
  }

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

  void _selectProfile(int index) {
    _triggerSelectionHaptic();
    setState(() => _selectedProfileIndex = index);
    final enableBigText = index == 1;
    if (widget.settings.bigTextMode != enableBigText) {
      widget.onUpdateSettings(
        widget.settings.copyWith(bigTextMode: enableBigText),
      );
    }
  }

  void _selectTheme(AppThemeId themeId) {
    _triggerSelectionHaptic();
    if (widget.settings.themeId != themeId) {
      widget.onUpdateSettings(widget.settings.copyWith(themeId: themeId));
    }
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
    _scanTimer = Timer(const Duration(milliseconds: 420), () {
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
              child: _buildTopBar(context, palette, disableAnimations),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                reverseDuration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 240),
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
                      ? Offset(0.08 * _direction, 0)
                      : Offset(-0.08 * _direction, 0);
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
                  child: _buildStepBody(context, palette),
                ),
              ),
            ),
            _buildBottomBar(context, palette, disableAnimations),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    AppPalette palette,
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
          semanticLabel: 'Bumalik sa nakaraang hakbang',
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
      label: 'Laktawan',
      onPressed: widget.onComplete,
      minHeight: 48,
    );

    final progressBar = _SegmentedStepProgress(
      currentStep: _step,
      totalSteps: _totalSteps,
      palette: palette,
      disableAnimations: disableAnimations,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackProgressBelow =
            textScale > 1.25 || constraints.maxWidth < 340;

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
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: progressBar,
                  ),
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: SizedBox(
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: backButton,
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 112),
                  child: progressBar,
                ),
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

  Widget _buildStepBody(BuildContext context, AppPalette palette) {
    return switch (_step) {
      0 => _buildStepMeetBantay(context, palette),
      1 => _buildStepAudienceProfile(context, palette),
      2 => _buildStepThemeStudio(context, palette),
      _ => _buildStepFirstScamCatch(context, palette),
    };
  }

  /// Step 0 — Meet Bantay.
  Widget _buildStepMeetBantay(BuildContext context, AppPalette palette) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final bubbleText = _greetTapped
        ? 'Ayos! Offline guard activated!'
        : 'Kumusta! Pindutin o i-drag ako — handa akong magbantay.';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StaggeredBlurReveal(
                index: 0,
                child: SurfaceCard(
                  radius: AppRadius.xl,
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  color: palette.surface,
                  child: Column(
                    children: [
                      // Soft ambient stage behind Bantay
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: palette.tint,
                          borderRadius: AppRadius.borderLg,
                          border: Border.all(
                            color: palette.line,
                            width: palette.cardBorderWidth,
                          ),
                        ),
                        child: Center(
                          child: BantayMascot(
                            mood: _greetTapped
                                ? BantayMood.celebrate
                                : BantayMood.idle,
                            size: 164,
                            hapticsEnabled: widget.settings.hapticsEnabled,
                            onTap: _handleGreetTap,
                            semanticLabel:
                                'Si Bantay. Pindutin o i-drag para kumaway.',
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : AppDurations.selection,
                        curve: Curves.easeOutCubic,
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _greetTapped
                              ? palette.brandTint
                              : palette.canvas,
                          borderRadius: AppRadius.borderMd,
                          border: Border.all(
                            color: _greetTapped
                                ? palette.brandBorder
                                : palette.line,
                            width: palette.cardBorderWidth,
                          ),
                        ),
                        child: AnimatedSwitcher(
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          child: Row(
                            key: ValueKey<bool>(_greetTapped),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: PixelIcon(
                                  _greetTapped ? 'check-circle' : 'shield',
                                  size: 17,
                                  color: _greetTapped
                                      ? palette.brand
                                      : palette.muted,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  bubbleText,
                                  style: AppTypography.label.copyWith(
                                    color: _greetTapped
                                        ? palette.brandDark
                                        : palette.inkSoft,
                                    fontWeight: _greetTapped
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              StaggeredBlurReveal(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hinto muna.\nAko si Bantay.',
                      style: AppTypography.display.copyWith(
                        color: palette.ink,
                        fontSize: 33,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'I-paste o i-share ang kahina-hinalang text — sasabihin ko agad sa Taglish kung may red flags.',
                      style: AppTypography.bodySoft.copyWith(
                        color: palette.muted,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              StaggeredBlurReveal(
                index: 2,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _TrustPill(
                      iconName: 'wifi-off',
                      label: '100% Offline',
                      palette: palette,
                    ),
                    _TrustPill(
                      iconName: 'lock',
                      label: 'Walang Data na Lalabas',
                      palette: palette,
                    ),
                    _TrustPill(
                      iconName: 'shield-check',
                      label: 'Libre · Walang Ads',
                      palette: palette,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Step 1 — Audience / Readability Profile (One Decision, Pre-Selected Default).
  Widget _buildStepAudienceProfile(BuildContext context, AppPalette palette) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'PARA KANINO ANG PHONE NA \'TO?',
                style: AppTypography.eyebrow.copyWith(color: palette.brand),
              ),
              const SizedBox(height: 8),
              Text(
                'Sino ang madalas gagamit?',
                style: AppTypography.h1.copyWith(
                  color: palette.ink,
                  fontSize: 28,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Pumili ng isa — iaayon agad natin ang laki ng letra at pwede mo itong baguhin kahit kailan.',
                style: AppTypography.bodySoft.copyWith(color: palette.muted),
              ),
              const SizedBox(height: 22),
              _ProfileOptionCard(
                iconName: 'shield-check',
                title: 'Para sa Akin',
                description: 'Mabilis na check bago mag-click o mag-GCash',
                selected: _selectedProfileIndex == 0,
                hapticsEnabled: widget.settings.hapticsEnabled,
                onTap: () => _selectProfile(0),
              ),
              const SizedBox(height: 12),
              _ProfileOptionCard(
                iconName: 'type',
                title: 'Para kay Nanay / Tatay / Senior',
                description:
                    'Awtomatikong malalaking letra (Aa+) para mas malinaw',
                selected: _selectedProfileIndex == 1,
                hapticsEnabled: widget.settings.hapticsEnabled,
                liveBadge: _selectedProfileIndex == 1
                    ? 'Aa+ Malaking letra aktibo'
                    : null,
                onTap: () => _selectProfile(1),
              ),
              const SizedBox(height: 12),
              _ProfileOptionCard(
                iconName: 'share-2',
                title: 'Tagapagbantay ng Family GC',
                description:
                    'Mabilis gumawa ng warning card para sa buong pamilya',
                selected: _selectedProfileIndex == 2,
                hapticsEnabled: widget.settings.hapticsEnabled,
                onTap: () => _selectProfile(2),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Step 2 — Live 4-Theme Studio.
  Widget _buildStepThemeStudio(BuildContext context, AppPalette palette) {
    const themes = AppThemeId.values;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LIVE THEME STUDIO',
                      style: AppTypography.eyebrow.copyWith(
                        color: palette.brand,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Piliin ang kulay na bagay sa mata mo',
                      style: AppTypography.h1.copyWith(
                        color: palette.ink,
                        fontSize: 27,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SurfaceCard(
                radius: AppRadius.lg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                color: palette.tint,
                borderColor: palette.line,
                shadows: const [],
                child: Column(
                  children: [
                    BantayMascot(
                      mood: BantayMood.calm,
                      size: 108,
                      hapticsEnabled: widget.settings.hapticsEnabled,
                      semanticLabel:
                          'Si Bantay na nagpapakita ng napiling kulay ng tema',
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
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
                          PixelIcon(
                            'palette',
                            size: 14,
                            color: palette.brand,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${widget.settings.themeId.title} · ${widget.settings.themeId.subtitleTaglish}',
                              textAlign: TextAlign.center,
                              style: AppTypography.meta.copyWith(
                                color: palette.inkSoft,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // 2x2 Theme Swatch Grid using IntrinsicHeight rows so cards grow
              // cleanly at 200% font scale without RenderFlex overflow.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _ThemeSwatchCard(
                        themeId: themes[0],
                        selected: widget.settings.themeId == themes[0],
                        hapticsEnabled: widget.settings.hapticsEnabled,
                        onTap: () => _selectTheme(themes[0]),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeSwatchCard(
                        themeId: themes[1],
                        selected: widget.settings.themeId == themes[1],
                        hapticsEnabled: widget.settings.hapticsEnabled,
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
                      child: _ThemeSwatchCard(
                        themeId: themes[2],
                        selected: widget.settings.themeId == themes[2],
                        hapticsEnabled: widget.settings.hapticsEnabled,
                        onTap: () => _selectTheme(themes[2]),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeSwatchCard(
                        themeId: themes[3],
                        selected: widget.settings.themeId == themes[3],
                        hapticsEnabled: widget.settings.hapticsEnabled,
                        onTap: () => _selectTheme(themes[3]),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Step 3 — Catch Your First Scam! (Celebration Before Work).
  Widget _buildStepFirstScamCatch(BuildContext context, AppPalette palette) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isCaught = _demoPhase == _DemoScanPhase.caught;
    final isScanning = _demoPhase == _DemoScanPhase.scanning;

    final BantayMood mascotMood = switch (_demoPhase) {
      _DemoScanPhase.ready => BantayMood.idle,
      _DemoScanPhase.scanning => BantayMood.scanning,
      _DemoScanPhase.caught => BantayMood.celebrate,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isCaught ? 'UNANG HULI NI BANTAY' : 'MABILIS NA PRACTICE',
                style: AppTypography.eyebrow.copyWith(
                  color: isCaught ? palette.riskHigh : palette.brand,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                child: Align(
                  key: ValueKey<bool>(isCaught),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    isCaught
                        ? 'Huli agad ang scam!'
                        : 'Huliin ang unang scam!',
                    style: AppTypography.h1.copyWith(
                      color: palette.ink,
                      fontSize: 28,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isCaught
                    ? 'Ganito kabilis makikita ni Bantay ang red flags — kahit walang internet.'
                    : 'Pindutin ang button sa ibaba para subukan si Bantay sa pekeng SMS na ito.',
                style: AppTypography.bodySoft.copyWith(color: palette.muted),
              ),
              const SizedBox(height: 16),
              Center(
                child: BantayMascot(
                  mood: mascotMood,
                  size: 124,
                  hapticsEnabled: widget.settings.hapticsEnabled,
                  onTap: _demoPhase == _DemoScanPhase.ready
                      ? _runDemoScan
                      : null,
                  semanticLabel: isCaught
                      ? 'Si Bantay ay nagdiriwang dahil nahuli ang scam'
                      : 'Si Bantay ay handang suriin ang sample scam text',
                ),
              ),
              const SizedBox(height: 14),
              // Realistic miniature scam SMS card
              SpringButton(
                onPressed:
                    _demoPhase == _DemoScanPhase.ready ? _runDemoScan : null,
                enabled: _demoPhase == _DemoScanPhase.ready,
                haptic: widget.settings.hapticsEnabled,
                borderRadius: AppRadius.borderLg,
                semanticLabel: 'Sample na pekeng SMS message',
                child: SurfaceCard(
                  radius: AppRadius.lg,
                  padding: const EdgeInsets.all(16),
                  color: palette.surface,
                  borderColor: isCaught
                      ? palette.riskHighBorder
                      : isScanning
                          ? palette.brand
                          : palette.lineStrong,
                  borderWidth: isCaught || isScanning
                      ? 1.5
                      : palette.cardBorderWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PixelIcon(
                                'message-square',
                                size: 14,
                                color: isCaught
                                    ? palette.riskHigh
                                    : palette.muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'SAMPLE SMS',
                                style: AppTypography.monoSmall.copyWith(
                                  color: isCaught
                                      ? palette.riskHigh
                                      : palette.muted,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isCaught
                                  ? palette.riskHighTint
                                  : isScanning
                                      ? palette.brandTint
                                      : palette.tint,
                              borderRadius: AppRadius.borderPill,
                            ),
                            child: Text(
                              isCaught
                                  ? '2 RED FLAGS'
                                  : isScanning
                                      ? 'SINUSURI...'
                                      : '+63 9XX ••• ••42',
                              style: AppTypography.monoSmall.copyWith(
                                fontSize: 11,
                                color: isCaught
                                    ? palette.riskHigh
                                    : isScanning
                                        ? palette.brandDark
                                        : palette.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildSampleSmsText(palette, highlightFlags: isCaught),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Animated verdict reveal after catching the scam
              _buildVerdictReveal(
                palette: palette,
                isCaught: isCaught,
                disableAnimations: disableAnimations,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerdictReveal({
    required AppPalette palette,
    required bool isCaught,
    required bool disableAnimations,
  }) {
    final content = isCaught
        ? Column(
            key: const ValueKey<String>('caught_verdict'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Crimson HULI KA pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: palette.riskHighTint,
                  borderRadius: AppRadius.borderMd,
                  border: Border.all(
                    color: palette.riskHighBorder,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: PixelIcon(
                        'shield-ban',
                        size: 20,
                        color: palette.riskHigh,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'HULI KA! Mataas ang red flags (80/100)',
                        style: AppTypography.label.copyWith(
                          color: palette.riskHigh,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _DemoMiniFlag(
                iconName: 'globe',
                title: 'Pekeng website domain',
                snippet: 'gcash-verify.xyz',
                palette: palette,
              ),
              const SizedBox(height: 8),
              _DemoMiniFlag(
                iconName: 'clock',
                title: 'Pananakot / 24 hours',
                snippet: 'suspended within 24 hours',
                palette: palette,
              ),
            ],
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
        duration: const Duration(milliseconds: 280),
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

  Widget _buildBottomBar(
    BuildContext context,
    AppPalette palette,
    bool disableAnimations,
  ) {
    final Widget cta;
    if (_step < _totalSteps - 1) {
      cta = PrimaryButton(
        key: const ValueKey<String>('cta_next'),
        label: 'Susunod',
        trailingIcon: 'arrow-right',
        minHeight: 56,
        onPressed: _goNext,
      );
    } else {
      cta = switch (_demoPhase) {
        _DemoScanPhase.ready => PrimaryButton(
            key: const ValueKey<String>('cta_catch'),
            label: 'Huliin ang Scam!',
            leadingIcon: 'zap',
            minHeight: 56,
            backgroundColor: palette.brand,
            foregroundColor: palette.isDark ? palette.canvas : palette.surface,
            onPressed: _runDemoScan,
          ),
        _DemoScanPhase.scanning => PrimaryButton(
            key: const ValueKey<String>('cta_scanning'),
            label: 'Sinusuri ni Bantay...',
            isLoading: true,
            minHeight: 56,
            onPressed: null,
          ),
        _DemoScanPhase.caught => PrimaryButton(
            key: const ValueKey<String>('cta_start'),
            label: 'Simulan ang Hinto Muna',
            trailingIcon: 'arrow-right',
            minHeight: 56,
            onPressed: widget.onComplete,
          ),
      };
    }

    return Container(
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(
          top: BorderSide(color: palette.line, width: palette.cardBorderWidth),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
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

class _SegmentedStepProgress extends StatelessWidget {
  const _SegmentedStepProgress({
    required this.currentStep,
    required this.totalSteps,
    required this.palette,
    required this.disableAnimations,
  });

  final int currentStep;
  final int totalSteps;
  final AppPalette palette;
  final bool disableAnimations;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Hakbang ${currentStep + 1} sa $totalSteps',
      child: Row(
        children: [
          for (int i = 0; i < totalSteps; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : AppDurations.nav,
                curve: Curves.easeOutCubic,
                height: 5,
                decoration: BoxDecoration(
                  color: i <= currentStep ? palette.brand : palette.tintStrong,
                  borderRadius: AppRadius.borderPill,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrustPill extends StatelessWidget {
  const _TrustPill({
    required this.iconName,
    required this.label,
    required this.palette,
  });

  final String iconName;
  final String label;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: palette.line,
          width: palette.cardBorderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(iconName, size: 14, color: palette.brand),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: AppTypography.meta.copyWith(
                color: palette.inkSoft,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileOptionCard extends StatelessWidget {
  const _ProfileOptionCard({
    required this.iconName,
    required this.title,
    required this.description,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
    this.liveBadge,
  });

  final String iconName;
  final String title;
  final String description;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;
  final String? liveBadge;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final onBrandInk = palette.isDark ? palette.canvas : palette.surface;

    return Semantics(
      selected: selected,
      button: true,
      label: '$title. $description',
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderMd,
        child: SurfaceCard(
          radius: AppRadius.md,
          padding: const EdgeInsets.all(16),
          color: selected ? palette.brandTint : palette.surface,
          borderColor: selected ? palette.brand : palette.line,
          borderWidth: selected ? 1.5 : palette.cardBorderWidth,
          shadows: selected ? const [] : palette.cardShadows,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : AppDurations.selection,
                curve: Curves.easeOutCubic,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? palette.brand : palette.tint,
                  borderRadius: AppRadius.borderSm,
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  iconName,
                  size: 20,
                  color: selected ? onBrandInk : palette.brand,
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
                        color: palette.ink,
                        fontSize: 16.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: AppTypography.meta.copyWith(
                        color: selected ? palette.inkSoft : palette.muted,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    if (liveBadge != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: AppRadius.borderPill,
                          border: Border.all(
                            color: palette.brandBorder,
                            width: palette.cardBorderWidth,
                          ),
                        ),
                        child: Text(
                          liveBadge!,
                          style: AppTypography.monoSmall.copyWith(
                            color: palette.brandDark,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: AnimatedContainer(
                  duration: disableAnimations
                      ? Duration.zero
                      : AppDurations.selection,
                  curve: Curves.easeOutCubic,
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selected ? palette.brand : palette.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? palette.brand : palette.lineStrong,
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: selected
                      ? PixelIcon('check', size: 13, color: onBrandInk)
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeSwatchCard extends StatelessWidget {
  const _ThemeSwatchCard({
    required this.themeId,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final AppThemeId themeId;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final swatch = AppPalette.ofId(themeId);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final swatchOnBrand = swatch.isDark ? swatch.canvas : swatch.surface;

    return Semantics(
      selected: selected,
      button: true,
      label: '${themeId.title}. ${themeId.subtitleTaglish}',
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderMd,
        child: SurfaceCard(
          radius: AppRadius.md,
          padding: const EdgeInsets.all(11),
          color: selected ? palette.brandTint : palette.surface,
          borderColor: selected ? palette.brand : palette.line,
          borderWidth: selected ? 1.8 : palette.cardBorderWidth,
          shadows: selected ? const [] : palette.cardShadows,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Miniature live UI preview rendered using AppPalette.ofId(themeId)
              Stack(
                children: [
                  Container(
                    height: 68,
                    width: double.infinity,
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Mini top bar: brand pill + tiny ink line
                        Row(
                          children: [
                            Container(
                              width: 18,
                              height: 6,
                              decoration: BoxDecoration(
                                color: swatch.brand,
                                borderRadius: AppRadius.borderPill,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Container(
                                height: 5,
                                decoration: BoxDecoration(
                                  color: swatch.tintStrong,
                                  borderRadius: AppRadius.borderPill,
                                ),
                              ),
                            ),
                            const SizedBox(width: 24),
                          ],
                        ),
                        // Mini elevated card with mock text bars + CTA pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: swatch.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: swatch.line,
                              width: swatch.cardBorderWidth,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      height: 5,
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: swatch.ink.withValues(
                                          alpha: 0.78,
                                        ),
                                        borderRadius: AppRadius.borderPill,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 2,
                                          child: Container(
                                            height: 4,
                                            decoration: BoxDecoration(
                                              color: swatch.muted.withValues(
                                                alpha: 0.65,
                                              ),
                                              borderRadius:
                                                  AppRadius.borderPill,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 20,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: swatch.ctaFill,
                                  borderRadius: AppRadius.borderPill,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Active check badge pinned top-right of preview
                  Positioned(
                    top: 6,
                    right: 6,
                    child: AnimatedScale(
                      scale: selected ? 1.0 : 0.0,
                      duration: disableAnimations
                          ? Duration.zero
                          : AppDurations.selection,
                      curve: Curves.easeOutCubic,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: swatch.brand,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: PixelIcon(
                          'check',
                          size: 11,
                          color: swatchOnBrand,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                themeId.title,
                style: AppTypography.label.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                themeId.subtitleTaglish,
                style: AppTypography.meta.copyWith(
                  color: selected ? palette.inkSoft : palette.muted,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoMiniFlag extends StatelessWidget {
  const _DemoMiniFlag({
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
    return SurfaceCard(
      radius: AppRadius.md,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: palette.surface,
      borderColor: palette.line,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: palette.riskHighTint,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: PixelIcon(iconName, size: 16, color: palette.riskHigh),
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 3),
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
      ),
    );
  }
}
