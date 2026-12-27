import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/pro/pro_entitlement.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';
import 'pro_paywall_screen.dart';

/// Minimalist, story-driven onboarding flow for Guardia:
/// - Step 0: Self-animating Welcome Intro (guard-dog squircle pops in ->
///   "Guardia" letters cascade -> "Pause. Inspect. Deflect." words rise -> CTA)
/// - Step 1: Feature Tour — Scam Check
/// - Step 2: Feature Tour — SMS Guard
/// - Step 3: Feature Tour — Call Guard
/// - Step 4: Feature Tour — Deepfake Scan
/// - Step 5: Feature Tour — Web Guard & Link X-Ray
/// - Step 6: Feature Tour — Guardia AI Chat (Offline / Local / Cloud)
/// - Step 7: Make It Comfortable (4 live Red/Black/White theme swatches,
///   English/Taglish toggle, Large Text Aa+)
/// - Step 8: Interactive Live Scan Demo (1-tap fake GCash deflection)
/// - Step 9: Nickname setup (optional — personalizes the Home greeting)
/// - Step 10: You're All Set finale ("Offline-first — no sign-up required.")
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

enum _DemoScanPhase { ready, scanning, caught }

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _totalSteps = 11;
  static const int _welcomeStep = 0;
  static const int _featureScamCheckStep = 1;
  static const int _featureSmsGuardStep = 2;
  static const int _featureCallGuardStep = 3;
  static const int _featureDeepfakeStep = 4;
  static const int _featureWebGuardStep = 5;
  static const int _featureAiChatStep = 6;
  static const int _comfortStep = 7;
  static const int _liveScanStep = 8;
  static const int _nicknameStep = 9;
  static const int _allSetStep = 10;

  int _step = 0;
  _DemoScanPhase _demoPhase = _DemoScanPhase.ready;
  Timer? _scanTimer;
  final TextEditingController _nicknameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nicknameController.text = widget.settings.nickname;
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _nicknameController.dispose();
    super.dispose();
  }

  void _triggerSelectionHaptic() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  void _goNext() {
    if (_step == _nicknameStep) _persistNickname();
    if (_step < _totalSteps - 1) {
      _triggerSelectionHaptic();
      setState(() => _step++);
    } else {
      widget.onComplete();
    }
  }

  void _goBack() {
    if (_step <= 0) return;
    _scanTimer?.cancel();
    _triggerSelectionHaptic();
    setState(() {
      if (_demoPhase == _DemoScanPhase.scanning) {
        _demoPhase = _DemoScanPhase.ready;
      }
      _step--;
    });
  }

  void _persistNickname() {
    final trimmed = _nicknameController.text.trim();
    if (trimmed == widget.settings.nickname.trim()) return;
    widget.onUpdateSettings(widget.settings.copyWith(nickname: trimmed));
  }

  void _skipToEnd() {
    _scanTimer?.cancel();
    _triggerSelectionHaptic();
    if (_step < _allSetStep) {
      setState(() => _step = _allSetStep);
    } else {
      widget.onComplete();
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
    _scanTimer = Timer(const Duration(milliseconds: 360), () {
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
    final bool showSkip = _step >= _featureScamCheckStep && _step < _allSetStep;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: palette.isDark
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: palette.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: palette.canvas,
      systemNavigationBarIconBrightness: palette.isDark
          ? Brightness.light
          : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: PopScope(
        canPop: _step == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _step > 0) {
            _goBack();
          }
        },
        child: Scaffold(
          backgroundColor: palette.canvas,
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    // Subtle top spacer when Skip is visible so centered pages never collide
                    if (showSkip) const SizedBox(height: 44),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        reverseDuration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          if (disableAnimations) return child;
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.03),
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

                    // Expanding page dots (hidden during welcome intro)
                    if (_step != _welcomeStep)
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 18),
                        child: _OnboardingPageDots(
                          currentStep: _step,
                          totalSteps: _totalSteps,
                          palette: palette,
                          disableAnimations: disableAnimations,
                        ),
                      ),

                    // Bottom navigation row (hidden on Step 0, which renders its own animated CTA)
                    if (_step != _welcomeStep)
                      _buildBottomActions(
                        context,
                        palette,
                        strings,
                        disableAnimations,
                      ),
                  ],
                ),

                // Top-right Skip button on tour/setup slides
                if (showSkip)
                  Positioned(
                    top: 6,
                    right: 16,
                    child: GhostButton(
                      label: strings.skip,
                      onPressed: _skipToEnd,
                      minHeight: 44,
                      foregroundColor: palette.muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    return switch (_step) {
      _welcomeStep => _GuardiaWelcomeIntro(
        strings: strings,
        hapticsEnabled: widget.settings.hapticsEnabled,
        onStart: _goNext,
      ),
      _featureScamCheckStep => _buildFeatureTourPage(
        context,
        palette: palette,
        stage: const _TourFeatureStage(iconName: 'text-scan-ai'),
        eyebrow: 'SCAM CHECK',
        title: strings.isTaglish
            ? 'Hulihin ang scam text'
            : 'Instant Scam Check',
        description: strings.isTaglish
            ? 'I-paste o i-share ang kahina-hinalang text, Messenger, o Viber message. Agad makikita ni Guardia ang red flags at OTP traps — offline.'
            : 'Paste or share any suspicious SMS, Messenger, or Viber chat. Guardia spots PH scam patterns, fake urgency, and OTP traps instantly offline.',
      ),
      _featureSmsGuardStep => _buildFeatureTourPage(
        context,
        palette: palette,
        stage: const _TourFeatureStage(iconName: 'message-square'),
        eyebrow: 'SMS GUARD',
        title: strings.isTaglish
            ? 'Bantay sa iyong SMS inbox'
            : 'Protected SMS Guard',
        description: strings.isTaglish
            ? 'Opsyonal na Default SMS shield na awtomatikong nagbababala sa scam texts habang pinananatiling malinis at 1-tap ang mga opisyal na bank OTP.'
            : 'Optional Default SMS shield that flags risky phishing texts the moment they arrive while keeping verified bank OTPs clean and 1-tap ready.',
      ),
      _featureCallGuardStep => _buildFeatureTourPage(
        context,
        palette: palette,
        stage: const _TourFeatureStage(iconName: 'phone-off'),
        eyebrow: 'CALLBLOCK',
        title: strings.isTaglish
            ? 'Offline CallBlock sa scam calls'
            : 'Offline CallBlock Protection',
        description: strings.isTaglish
            ? 'Tahimikin nang 100% offline ang scam numbers, wildcard prefixes (0917555*), high-risk scam country codes (+855/+95), at hidden caller IDs — walang READ_CALL_LOG.'
            : 'Silence scam callers, wildcard prefixes (0917555*), high-risk scam country codes (+855/+95), and hidden caller IDs 100% offline — with zero READ_CALL_LOG.',
      ),
      _featureDeepfakeStep => _buildFeatureTourPage(
        context,
        palette: palette,
        stage: const _TourFeatureStage(iconName: 'scan-face'),
        eyebrow: 'DEEPFAKE SCAN',
        title: strings.isTaglish
            ? 'Live Video Call Deepfake Scan'
            : 'Live Deepfake Detection',
        description: strings.isTaglish
            ? 'May on-device LiteRT neural model na tumutukoy sa AI face-swap habang nasa video call o mula sa profile photo — walang nire-record.'
            : 'On-device LiteRT neural scanning spots AI face-swaps live during video calls or inside suspicious profile photos — frames are never recorded.',
      ),
      _featureWebGuardStep => _buildFeatureTourPage(
        context,
        palette: palette,
        stage: const _TourFeatureStage(iconName: 'globe'),
        eyebrow: 'WEB GUARD & ADWARE',
        title: strings.isTaglish
            ? 'Web Guard at Adware Cleaner'
            : 'Web Guard & Adware Cleaner',
        description: strings.isTaglish
            ? 'Harang sa device ang OEM auto-installers, pop-up adware, scatter/gambling, at burner scam links — plus Phone Adware Cleaner at zero-click Link X-Ray.'
            : 'Block OEM auto-installers, pop-up malvertising, gambling, and burner scam domains locally — paired with Phone Adware Cleaner and zero-click Link X-Ray.',
      ),
      _featureAiChatStep => _buildFeatureTourPage(
        context,
        palette: palette,
        stage: const _TourFeatureStage(iconName: 'cpu-ai'),
        eyebrow: 'GUARDIA AI CHAT',
        title: strings.isTaglish
            ? 'Natural na Taglish / English AI'
            : 'Conversational AI Scam Guard',
        description: strings.isTaglish
            ? 'Makipag-usap nang natural, mag-paste ng text, o mag-attach ng screenshot — pumili ng Offline, On-Device brain, o live-streaming Cloud Gemini.'
            : 'Chat naturally in English or Taglish, paste suspicious texts, or attach screenshots — powered by Offline rules, On-Device brains, or live-streaming Cloud Gemini.',
      ),
      _comfortStep => _buildComfortStep(context, palette, strings),
      _liveScanStep => _buildLiveScanStep(context, palette, strings),
      _nicknameStep => _buildNicknameStep(context, palette, strings),
      _ => _buildAllSetStep(context, palette, strings),
    };
  }

  /// Open, centered feature page (`stage` + eyebrow + tight title + calm body).
  Widget _buildFeatureTourPage(
    BuildContext context, {
    required AppPalette palette,
    required Widget stage,
    required String title,
    required String description,
    String? eyebrow,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 24).clamp(0, double.infinity),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    stage,
                    const SizedBox(height: 18),
                    if (eyebrow != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.brandTint,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Text(
                          eyebrow,
                          style: AppTypography.eyebrow.copyWith(
                            fontSize: 10.5,
                            color: palette.brand,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTypography.h1.copyWith(
                        fontSize: 27,
                        letterSpacing: -0.7,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySoft.copyWith(
                        color: palette.muted,
                        fontSize: 15.5,
                        height: 1.55,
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

  /// Step 3 — Make It Comfortable (clean centered personalization, zero clutter).
  Widget _buildComfortStep(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    const themes = AppThemeId.values;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.onboard2Title,
                textAlign: TextAlign.center,
                style: AppTypography.h1.copyWith(
                  color: palette.ink,
                  fontSize: 28,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.onboard2Sub,
                textAlign: TextAlign.center,
                style: AppTypography.bodySoft.copyWith(
                  color: palette.muted,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),

              // 4 miniature Red/Black/White UI theme swatches
              SurfaceCard(
                radius: AppRadius.lg,
                padding: const EdgeInsets.all(14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final useTwoByTwo =
                        textScale > 1.35 || constraints.maxWidth < 310;
                    if (useTwoByTwo) {
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _MiniUiThemeSwatch(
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
                                child: _MiniUiThemeSwatch(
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
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _MiniUiThemeSwatch(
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
                                child: _MiniUiThemeSwatch(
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
                        ],
                      );
                    }
                    return Row(
                      children: [
                        for (int i = 0; i < themes.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: _MiniUiThemeSwatch(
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
              const SizedBox(height: 14),

              // Language & Large Text preferences
              SurfaceCard(
                radius: AppRadius.lg,
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          PixelIcon('globe', size: 20, color: palette.ink),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              strings.isTaglish ? 'Wika' : 'Language',
                              style: AppTypography.label.copyWith(
                                color: palette.ink,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 164,
                            child: GuardiaSegmentedControl<AppLanguage>(
                              segments: const [
                                GuardiaSegment(
                                  value: AppLanguage.english,
                                  label: 'English',
                                ),
                                GuardiaSegment(
                                  value: AppLanguage.taglish,
                                  label: 'Taglish',
                                ),
                              ],
                              selected: widget.settings.language,
                              onChanged: _selectLanguage,
                              hapticsEnabled: widget.settings.hapticsEnabled,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: palette.line,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          PixelIcon('type', size: 20, color: palette.ink),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.largeTextTitle,
                                  style: AppTypography.label.copyWith(
                                    color: palette.ink,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  strings.largeTextSubtitle,
                                  style: AppTypography.meta.copyWith(
                                    color: palette.muted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Switch.adaptive(
                            value: widget.settings.bigTextMode,
                            onChanged: _toggleBigText,
                          ),
                        ],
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

  /// Step 4 — Interactive Live Scan Demo (minimalist sample SMS + instant verdict).
  Widget _buildLiveScanStep(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final bool isCaught = _demoPhase == _DemoScanPhase.caught;
    final bool isScanning = _demoPhase == _DemoScanPhase.scanning;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: AnimatedContainer(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: isCaught ? palette.riskHighTint : palette.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isCaught ? palette.riskHighBorder : palette.line,
                      width: 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    isCaught ? 'shield-alert' : 'text-scan-ai',
                    size: 32,
                    color: isCaught ? palette.riskHigh : palette.brand,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                strings.onboard3Title,
                textAlign: TextAlign.center,
                style: AppTypography.h1.copyWith(
                  color: palette.ink,
                  fontSize: 27,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                strings.onboard3Sub,
                textAlign: TextAlign.center,
                style: AppTypography.bodySoft.copyWith(
                  color: palette.muted,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 18),

              // Sample fake GCash SMS bubble card
              SpringButton(
                onPressed: _demoPhase == _DemoScanPhase.ready
                    ? _runDemoScan
                    : null,
                enabled: _demoPhase == _DemoScanPhase.ready,
                haptic: widget.settings.hapticsEnabled,
                borderRadius: AppRadius.borderLg,
                semanticLabel: strings.isTaglish
                    ? 'Sample na pekeng GCash text message'
                    : 'Sample fake GCash text message',
                child: SurfaceCard(
                  radius: AppRadius.lg,
                  padding: const EdgeInsets.all(16),
                  borderColor: isCaught
                      ? palette.riskHighBorder
                      : isScanning
                      ? palette.brand
                      : null,
                  borderWidth: (isCaught || isScanning) ? 1.5 : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PixelIcon(
                            isCaught ? 'shield-ban' : 'message-square',
                            size: 18,
                            color: isCaught ? palette.riskHigh : palette.muted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '+63 917 ••• 4821 · SMS',
                              style: AppTypography.meta.copyWith(
                                color: palette.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (isCaught)
                            Text(
                              strings.isTaglish ? 'NAHULI' : 'CAUGHT',
                              style: AppTypography.eyebrow.copyWith(
                                color: palette.riskHigh,
                                fontSize: 10.5,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.tint,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                            bottomRight: Radius.circular(16),
                            bottomLeft: Radius.circular(4),
                          ),
                        ),
                        child: _buildSampleSmsText(
                          palette,
                          highlightFlags: isCaught,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Caught verdict reveal
              AnimatedSize(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                child: isCaught
                    ? Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: SurfaceCard(
                          radius: AppRadius.lg,
                          padding: EdgeInsets.zero,
                          borderColor: palette.riskHighBorder,
                          child: ClipRRect(
                            borderRadius: AppRadius.borderLg,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                GuardiaVerdictHeader(
                                  color: palette.riskHigh,
                                  eyebrow: 'HIGH RISK',
                                  title: strings.isTaglish
                                      ? 'Mataas ang panganib'
                                      : 'High scam risk',
                                  scoreLabel: '80 / 100',
                                  iconName: 'shield-ban',
                                  topRadius: AppRadius.lg,
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.riskHighTint,
                                          borderRadius: AppRadius.borderSm,
                                        ),
                                        child: Text(
                                          'gcash-verify[.]xyz',
                                          style: AppTypography.monoSmall
                                              .copyWith(
                                                color: palette.riskHigh,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        '≠',
                                        style: AppTypography.mono.copyWith(
                                          color: palette.muted,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.riskLowTint,
                                          borderRadius: AppRadius.borderSm,
                                        ),
                                        child: Text(
                                          'gcash.com',
                                          style: AppTypography.monoSmall
                                              .copyWith(
                                                color: palette.riskLow,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNicknameStep(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final isTl = strings.isTaglish;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isTl
                    ? 'Paano ka tatawagin ni Guardia?'
                    : 'What should Guardia call you?',
                textAlign: TextAlign.center,
                style: AppTypography.h1.copyWith(
                  color: palette.ink,
                  fontSize: 28,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isTl
                    ? 'Opsyonal — gagamitin ito sa "Good morning" greeting sa Home. Pwede mong palitan anytime sa Settings.'
                    : 'Optional — used in your "Good morning" greeting on Home. You can change it anytime in Settings.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySoft.copyWith(
                  color: palette.muted,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              SurfaceCard(
                radius: AppRadius.lg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    PixelIcon('type', size: 20, color: palette.muted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _nicknameController,
                        autofocus: true,
                        maxLength: 24,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _goNext(),
                        style: AppTypography.body.copyWith(
                          color: palette.ink,
                          fontSize: 16,
                        ),
                        decoration: InputDecoration(
                          hintText: isTl ? 'hal. Juan' : 'e.g. Juan',
                          hintStyle: AppTypography.body.copyWith(
                            color: palette.disabledInk,
                            fontSize: 16,
                          ),
                          counterText: '',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 14,
                          ),
                        ),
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

  /// "You're all set" finale.
  Widget _buildAllSetStep(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 24).clamp(0, double.infinity),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const _TourFeatureStage(
                      iconName: 'shield-check',
                      showAppLogo: true,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      strings.isTaglish ? 'Handa ka na' : "You're all set",
                      textAlign: TextAlign.center,
                      style: AppTypography.h1.copyWith(
                        fontSize: 30,
                        letterSpacing: -0.8,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      strings.isTaglish
                          ? 'Nakaantabay na si Guardia para protektahan ang mga text, link, tawag, at screenshot mo.'
                          : 'Guardia is ready to guard your messages, links, calls, and screenshots.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySoft.copyWith(
                        color: palette.muted,
                        fontSize: 15.5,
                        height: 1.55,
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

  Widget _buildSampleSmsText(
    AppPalette palette, {
    required bool highlightFlags,
  }) {
    final baseStyle = AppTypography.body.copyWith(
      color: palette.ink,
      fontSize: 15,
      height: 1.48,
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

  /// Bottom navigation actions:
  /// - Final step: full-width primary CTA + "No sign-up — everything stays on this phone."
  /// - Middle steps: `← Back` + expanded `Next` (or `Scan Sample Text` on Step 4 ready)
  Widget _buildBottomActions(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
    bool disableAnimations,
  ) {
    final bool isLast = _step == _allSetStep;
    final bool isScanReady =
        _step == _liveScanStep && _demoPhase == _DemoScanPhase.ready;
    final bool isScanning =
        _step == _liveScanStep && _demoPhase == _DemoScanPhase.scanning;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: isLast
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListenableBuilder(
                      listenable: ProEntitlement.instance,
                      builder: (context, _) {
                        final pro = ProEntitlement.instance;
                        if (pro.isPro) {
                          return const SizedBox.shrink();
                        }
                        final price = pro.priceLabel ?? '₱249';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SecondaryButton(
                              label: strings.isTaglish
                                  ? 'I-unlock ang Lifetime — $price'
                                  : 'Unlock Lifetime — $price',
                              leadingIcon: 'sparkles',
                              minHeight: 50,
                              onPressed: () => unawaited(
                                showProPaywall(
                                  context,
                                  isTaglish: strings.isTaglish,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              strings.isTaglish
                                  ? 'Isang beses lang · deepfake guard, on-device AI, Adware Cleaner & extended history'
                                  : 'One-time · deepfake guard, on-device AI, Adware Cleaner & extended history',
                              textAlign: TextAlign.center,
                              style: AppTypography.meta.copyWith(
                                color: palette.muted,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                        );
                      },
                    ),
                    PrimaryButton(
                      label: strings.onboardFinishCta,
                      trailingIcon: 'arrow-right',
                      minHeight: 54,
                      onPressed: widget.onComplete,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      strings.isTaglish
                          ? 'Offline-first — walang sign-up na kailangan.'
                          : 'Offline-first — no sign-up required.',
                      textAlign: TextAlign.center,
                      style: AppTypography.meta.copyWith(
                        color: palette.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    SpringButton(
                      onPressed: _goBack,
                      haptic: widget.settings.hapticsEnabled,
                      borderRadius: AppRadius.borderMd,
                      semanticLabel: strings.back,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PixelIcon(
                              'arrow-right',
                              size: 18,
                              color: palette.muted,
                              flipX: true,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              strings.back,
                              style: AppTypography.label.copyWith(
                                color: palette.muted,
                                fontSize: 14.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PrimaryButton(
                        label: isScanReady
                            ? strings.onboardCatchCta
                            : isScanning
                            ? (strings.isTaglish
                                  ? 'Sinusuri...'
                                  : 'Scanning...')
                            : (strings.isTaglish ? 'Susunod' : 'Next'),
                        leadingIcon: isScanReady ? 'zap' : null,
                        trailingIcon: (!isScanReady && !isScanning)
                            ? 'arrow-right'
                            : null,
                        backgroundColor: isScanReady ? palette.brand : null,
                        foregroundColor: isScanReady ? palette.onBrand : null,
                        minHeight: 54,
                        isLoading: isScanning,
                        onPressed: isScanReady
                            ? _runDemoScan
                            : isScanning
                            ? null
                            : _goNext,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Welcome intro choreography for Guardia:
/// 1. Guard-dog rounded-square app icon pops in at center (`0.7 -> 1.0`)
/// 2. "G u a r d i a" letters cascade up one by one
/// 3. "Pause. Inspect. Deflect." tagline words appear one by one
/// 4. "Get Started" CTA fades & rises cleanly at the bottom
class _GuardiaWelcomeIntro extends StatefulWidget {
  const _GuardiaWelcomeIntro({
    required this.strings,
    required this.hapticsEnabled,
    required this.onStart,
  });

  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onStart;

  @override
  State<_GuardiaWelcomeIntro> createState() => _GuardiaWelcomeIntroState();
}

class _GuardiaWelcomeIntroState extends State<_GuardiaWelcomeIntro>
    with SingleTickerProviderStateMixin {
  static const List<String> _letters = ['G', 'u', 'a', 'r', 'd', 'i', 'a'];

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _segment(double start, double end) {
    final t = ((_controller.value - start) / (end - start)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(t);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final words = widget.strings.isTaglish
        ? const ['Hinto.', 'Suri.', 'Bantay.']
        : const ['Pause.', 'Inspect.', 'Deflect.'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final logoT = _segment(0.0, 0.28);
              final ctaT = _segment(0.76, 1.0);

              return Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 1. Popping 132x132 Guard-Dog Rounded-Square Icon
                          Opacity(
                            opacity: logoT,
                            child: Transform.scale(
                              scale: 0.72 + 0.28 * logoT,
                              child: Container(
                                width: 132,
                                height: 132,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(32),
                                  boxShadow: [
                                    BoxShadow(
                                      color: palette.brand.withValues(
                                        alpha: palette.isDark ? 0.34 : 0.22,
                                      ),
                                      blurRadius: 28,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                                child: SvgPicture.asset(
                                  'assets/brand/guardia_squircle.svg',
                                  width: 132,
                                  height: 132,
                                  semanticsLabel: 'Guardia logo',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),

                          // 2. Cascading "Guardia" letters
                          Semantics(
                            label: 'Guardia',
                            excludeSemantics: true,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < _letters.length; i++)
                                  Builder(
                                    builder: (_) {
                                      final start = 0.22 + i * 0.055;
                                      final t = _segment(start, start + 0.18);
                                      return Opacity(
                                        opacity: t,
                                        child: Transform.translate(
                                          offset: Offset(0, 16 * (1 - t)),
                                          child: Text(
                                            _letters[i],
                                            style: AppTypography.display
                                                .copyWith(
                                                  fontSize: 40,
                                                  letterSpacing: -1.0,
                                                  color: palette.ink,
                                                ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),

                          // 3. Staggered tagline words ("Pause. Inspect. Deflect.")
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            children: [
                              for (var i = 0; i < words.length; i++)
                                Builder(
                                  builder: (_) {
                                    final start = 0.48 + i * 0.10;
                                    final t = _segment(start, start + 0.18);
                                    return Opacity(
                                      opacity: t,
                                      child: Transform.translate(
                                        offset: Offset(0, 14 * (1 - t)),
                                        child: Text(
                                          words[i],
                                          style: AppTypography.bodySoft
                                              .copyWith(
                                                fontSize: 16.5,
                                                fontWeight:
                                                    i == words.length - 1
                                                    ? FontWeight.w600
                                                    : FontWeight.w400,
                                                color: i == words.length - 1
                                                    ? palette.brand
                                                    : palette.muted,
                                              ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 4. Rising "Get Started" CTA + offline whisper
                  Opacity(
                    opacity: ctaT,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - ctaT)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PrimaryButton(
                            label: widget.strings.getStarted,
                            trailingIcon: 'arrow-right',
                            minHeight: 54,
                            onPressed: widget.onStart,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.strings.isTaglish
                                ? 'Offline-First · Scam Shield at AI Guard'
                                : 'Offline-First · Scam Shield & AI Guard',
                            textAlign: TextAlign.center,
                            style: AppTypography.meta.copyWith(
                              color: palette.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Clean minimal Carbon feature stage (`164×164`) showcasing a crisp
/// Pixelicons Tonal feature icon (or the Guardia app icon on the finale).
class _TourFeatureStage extends StatelessWidget {
  const _TourFeatureStage({required this.iconName, this.showAppLogo = false});

  final String iconName;
  final bool showAppLogo;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      width: 164,
      height: 164,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.line.withValues(alpha: 0.7),
                width: 1,
              ),
            ),
          ),
          Container(
            width: 122,
            height: 122,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.surface,
              border: Border.all(color: palette.line, width: 1),
              boxShadow: palette.cardShadows,
            ),
            alignment: Alignment.center,
            child: showAppLogo
                ? const GuardiaLogo(size: 62)
                : PixelIcon(iconName, size: 50, color: palette.brand),
          ),
        ],
      ),
    );
  }
}

/// Animated bottom page dots (`6px` inactive -> `18px` pill active).
class _OnboardingPageDots extends StatelessWidget {
  const _OnboardingPageDots({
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
      label: 'Step ${currentStep + 1} of $totalSteps',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(totalSteps, (i) {
          final active = i == currentStep;
          return Padding(
            padding: EdgeInsets.only(right: i < totalSteps - 1 ? 6 : 0),
            child: AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: 6,
              width: active ? 18 : 6,
              decoration: BoxDecoration(
                color: active ? palette.brand : palette.lineStrong,
                borderRadius: AppRadius.borderPill,
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Compact miniature UI mockup theme swatch (matches Settings appearance cards).
class _MiniUiThemeSwatch extends StatelessWidget {
  const _MiniUiThemeSwatch({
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
    final activePalette = context.palette;
    final preview = AppPalette.ofId(themeId);

    return Semantics(
      button: true,
      selected: selected,
      label: '${themeId.title}. ${themeId.subtitleTaglish}',
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderMd,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: disableAnimations
                      ? Duration.zero
                      : AppDurations.selection,
                  curve: Curves.easeOutCubic,
                  height: 66,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: preview.canvas,
                    borderRadius: AppRadius.borderMd,
                    border: Border.all(
                      color: selected
                          ? activePalette.brand
                          : preview.lineStrong,
                      width: selected ? 2.0 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tiny header bar
                      Row(
                        children: [
                          Container(
                            width: 14,
                            height: 4,
                            decoration: BoxDecoration(
                              color: preview.ink,
                              borderRadius: AppRadius.borderPill,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 8,
                            height: 4,
                            decoration: BoxDecoration(
                              color: preview.brand.withValues(alpha: 0.45),
                              borderRadius: AppRadius.borderPill,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      // Tiny card mockup
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: preview.surface,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: preview.line,
                              width: 0.75,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 24,
                                height: 3.5,
                                decoration: BoxDecoration(
                                  color: preview.ink.withValues(alpha: 0.72),
                                  borderRadius: AppRadius.borderPill,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Container(
                                width: 16,
                                height: 2.5,
                                decoration: BoxDecoration(
                                  color: preview.muted.withValues(alpha: 0.45),
                                  borderRadius: AppRadius.borderPill,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                height: 7,
                                decoration: BoxDecoration(
                                  color: preview.brand,
                                  borderRadius: AppRadius.borderPill,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: activePalette.brand,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: activePalette.surface,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        'check',
                        size: 10,
                        color: activePalette.onBrand,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              themeId.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.meta.copyWith(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? activePalette.brand : activePalette.inkSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
