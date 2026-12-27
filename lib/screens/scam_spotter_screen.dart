import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/scam_spotter_data.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Interactive "Real or Scam?" quick quiz trainer.
/// Opens with a full-bleed [GuardiaHeroCanopy] header band + per-question progress
/// pill + live streak badge, a crisp overlapping SMS/Call scenario card,
/// tactile decision controls, and two-tone [GuardiaVerdictHeader] answer reveals.
class ScamSpotterScreen extends StatefulWidget {
  const ScamSpotterScreen({
    super.key,
    required this.settings,
    required this.onUpdateSettings,
  });

  final AppSettings settings;
  final ValueChanged<AppSettings> onUpdateSettings;

  @override
  State<ScamSpotterScreen> createState() => _ScamSpotterScreenState();
}

class _ScamSpotterScreenState extends State<ScamSpotterScreen> {
  final math.Random _random = math.Random();
  late AppSettings _settings;
  late List<SpotterQuestion> _questions;
  late List<bool?> _results;

  int _selectedRoundLength = RescueAndTrainerData.spotterRoundLength;
  int _roundNumber = 0;
  int _currentIndex = 0;
  int _roundScore = 0;
  int _currentStreak = 0;
  int _roundBestStreak = 0;
  bool? _selectedIsScam;
  bool _roundComplete = false;
  String? _lastFirstQuestionId;

  int get _totalAvailableQuestions =>
      RescueAndTrainerData.spotterQuestions.length;

  List<int> get _roundLengthOptions => [
    RescueAndTrainerData.spotterRoundLength,
    15,
    _totalAvailableQuestions,
  ];

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
    _startNewRound(initial: true);
  }

  @override
  void didUpdateWidget(covariant ScamSpotterScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final quizChangedExternally =
        widget.settings.quizTotalAnswered !=
            oldWidget.settings.quizTotalAnswered ||
        widget.settings.quizTotalCorrect !=
            oldWidget.settings.quizTotalCorrect ||
        widget.settings.quizBestStreak != oldWidget.settings.quizBestStreak;
    _settings = widget.settings.copyWith(
      quizBestStreak: quizChangedExternally
          ? widget.settings.quizBestStreak
          : _settings.quizBestStreak,
      quizTotalAnswered: quizChangedExternally
          ? widget.settings.quizTotalAnswered
          : _settings.quizTotalAnswered,
      quizTotalCorrect: quizChangedExternally
          ? widget.settings.quizTotalCorrect
          : _settings.quizTotalCorrect,
    );
  }

  List<SpotterQuestion> _buildBalancedRound() {
    final all = RescueAndTrainerData.spotterQuestions;
    final targetLength = math.min(_selectedRoundLength, all.length);

    final List<SpotterQuestion> picked;
    if (targetLength >= all.length) {
      picked = List<SpotterQuestion>.of(all)..shuffle(_random);
    } else {
      final scams = all.where((q) => q.isScam).toList()..shuffle(_random);
      final legits = all.where((q) => !q.isScam).toList()..shuffle(_random);

      final targetScams = math.min(targetLength ~/ 2, scams.length);
      final targetLegits = math.min(targetLength - targetScams, legits.length);

      picked = <SpotterQuestion>[
        ...scams.take(targetScams),
        ...legits.take(targetLegits),
      ];

      if (picked.length < targetLength) {
        final remaining = all.where((q) => !picked.contains(q)).toList()
          ..shuffle(_random);
        picked.addAll(remaining.take(targetLength - picked.length));
      }

      picked.shuffle(_random);
    }

    if (picked.length > 1 &&
        _lastFirstQuestionId != null &&
        picked.first.id == _lastFirstQuestionId) {
      final swapIndex = 1 + _random.nextInt(picked.length - 1);
      final temp = picked[0];
      picked[0] = picked[swapIndex];
      picked[swapIndex] = temp;
    }

    if (picked.isNotEmpty) {
      _lastFirstQuestionId = picked.first.id;
    }

    return picked;
  }

  void _selectRoundLength(int length) {
    if (length == _selectedRoundLength && !_roundComplete) return;
    _selectedRoundLength = length;
    _startNewRound();
  }

  void _startNewRound({bool initial = false}) {
    final nextQuestions = _buildBalancedRound();
    void resetState() {
      _roundNumber += 1;
      _questions = nextQuestions;
      _results = List<bool?>.filled(nextQuestions.length, null);
      _currentIndex = 0;
      _roundScore = 0;
      _currentStreak = 0;
      _roundBestStreak = 0;
      _selectedIsScam = null;
      _roundComplete = false;
    }

    if (initial) {
      resetState();
    } else {
      if (_settings.hapticsEnabled) {
        HapticFeedback.lightImpact();
      }
      setState(resetState);
    }
  }

  SpotterQuestion get _currentQuestion => _questions[_currentIndex];

  bool get _hasAnswered => _selectedIsScam != null;

  bool get _answeredCorrectly =>
      _selectedIsScam != null && _selectedIsScam == _currentQuestion.isScam;

  void _submitAnswer(bool guessedScam) {
    if (_hasAnswered || _roundComplete) return;

    final isCorrect = guessedScam == _currentQuestion.isScam;
    if (_settings.hapticsEnabled) {
      if (isCorrect) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    }

    final nextStreak = isCorrect ? _currentStreak + 1 : 0;
    final nextRoundBest = math.max(_roundBestStreak, nextStreak);
    final nextBestStreak = math.max(_settings.quizBestStreak, nextStreak);
    final updatedSettings = _settings.copyWith(
      quizBestStreak: nextBestStreak,
      quizTotalAnswered: _settings.quizTotalAnswered + 1,
      quizTotalCorrect: _settings.quizTotalCorrect + (isCorrect ? 1 : 0),
    );

    setState(() {
      _selectedIsScam = guessedScam;
      _results[_currentIndex] = isCorrect;
      if (isCorrect) _roundScore += 1;
      _currentStreak = nextStreak;
      _roundBestStreak = nextRoundBest;
      _settings = updatedSettings;
    });

    widget.onUpdateSettings(updatedSettings);
  }

  void _handleNext() {
    if (!_hasAnswered) return;
    if (_settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    if (_currentIndex + 1 >= _questions.length) {
      setState(() => _roundComplete = true);
      return;
    }
    setState(() {
      _currentIndex += 1;
      _selectedIsScam = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(_settings.language);

    return Scaffold(
      backgroundColor: palette.canvas,
      body: _roundComplete
          ? _buildSummaryView(context, palette, strings)
          : _buildQuizView(context, palette, strings),
    );
  }

  Widget _buildQuizView(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final question = _currentQuestion;
    final haptics = _settings.hapticsEnabled;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackControls = textScale >= 1.5;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final isLastQuestion = _currentIndex == _questions.length - 1;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Full-Bleed Canopy Header + Progress Bar + Streak
          GuardiaHeroCanopy(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            bottomRadius: 28,
            radarCenter: const Alignment(0.85, -0.25),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TopProgressHeader(
                      results: _results,
                      currentIndex: _currentIndex,
                      currentStreak: _currentStreak,
                      isTaglish: strings.isTaglish,
                      hapticsEnabled: haptics,
                      stackProgress: stackControls,
                      onClose: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(height: 14),
                    _RoundLengthPicker(
                      options: _roundLengthOptions,
                      selectedLength: _selectedRoundLength,
                      totalAvailable: _totalAvailableQuestions,
                      isTaglish: strings.isTaglish,
                      hapticsEnabled: haptics,
                      inverted: true,
                      onSelect: _selectRoundLength,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${strings.isTaglish ? 'SCENARIO' : 'ROUND'} ${_currentIndex + 1} / ${_questions.length}',
                                style: AppTypography.monoSmall.copyWith(
                                  fontSize: 11,
                                  color: GuardiaHeroCanopy.inkMuted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _promptStatusText(strings),
                                style: AppTypography.h2.copyWith(
                                  fontSize: 20,
                                  color: GuardiaHeroCanopy.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main Quiz Stage on Clean Tinted Canvas
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Realistic Incoming SMS / Video Call Scenario Card
                    AnimatedSwitcher(
                      duration: reducedMotion
                          ? Duration.zero
                          : AppDurations.pageTransition,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) {
                        if (reducedMotion) return child;
                        return FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.03, 0),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        );
                      },
                      child: _SmsPreviewCard(
                        key: ValueKey('q_${_roundNumber}_${question.id}'),
                        question: question,
                        isTaglish: strings.isTaglish,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Tactile Decision Controls OR Two-Tone Verdict Reveal
                    AnimatedSwitcher(
                      duration: reducedMotion
                          ? Duration.zero
                          : AppDurations.nav,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: !_hasAnswered
                          ? _DecisionButtonGroup(
                              key: ValueKey(
                                'choices_${_roundNumber}_${question.id}',
                              ),
                              isTaglish: strings.isTaglish,
                              hapticsEnabled: haptics,
                              onPickLegit: () => _submitAnswer(false),
                              onPickScam: () => _submitAnswer(true),
                            )
                          : Column(
                              key: ValueKey(
                                'verdict_${_roundNumber}_${question.id}',
                              ),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _VerdictFeedbackCard(
                                  question: question,
                                  isCorrect: _answeredCorrectly,
                                  isTaglish: strings.isTaglish,
                                ),
                                const SizedBox(height: 14),
                                PrimaryButton(
                                  label: isLastQuestion
                                      ? (strings.isTaglish
                                            ? 'Tingnan ang Score'
                                            : 'See Score')
                                      : (strings.isTaglish
                                            ? 'Susunod'
                                            : 'Next Scenario'),
                                  trailingIcon: 'arrow-right',
                                  onPressed: _handleNext,
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _promptStatusText(AppStrings strings) {
    if (!_hasAnswered) {
      return strings.isTaglish
          ? 'Legit ba ito o PH scam?'
          : 'Real notice or PH scam?';
    }
    if (_answeredCorrectly) {
      return strings.isTaglish
          ? 'Galing! Nahuli mo agad.'
          : 'Nice catch — sharp eye!';
    }
    return _currentQuestion.isScam
        ? (strings.isTaglish
              ? 'Ingat — scam pala ito.'
              : 'Watch out — that was a scam.')
        : (strings.isTaglish
              ? 'Safe pala — legit ito.'
              : 'Safe — that notice was legit.');
  }

  Widget _buildSummaryView(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final haptics = _settings.hapticsEnabled;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final passed =
        _questions.isNotEmpty && (_roundScore / _questions.length) >= 0.7;
    final perfect = _roundScore == _questions.length;
    final totalAnswered = _settings.quizTotalAnswered;
    final roundPct = _questions.isEmpty
        ? 0
        : ((_roundScore / _questions.length) * 100).round();
    final accuracyPct = totalAnswered > 0
        ? ((_settings.quizTotalCorrect / totalAnswered) * 100).round()
        : roundPct;
    final missedItems = <({int index, SpotterQuestion question})>[
      for (var i = 0; i < _questions.length; i++)
        if (_results[i] == false) (index: i, question: _questions[i]),
    ];

    final String headline;
    final String subline;
    if (perfect) {
      headline = strings.isTaglish
          ? 'Ang talas ng mata mo!'
          : 'Sharp scam radar!';
      subline = strings.isTaglish
          ? 'Perpekto! Nakuha mo lahat ng text nang walang palya.'
          : 'Perfect round — you spotted every single clue.';
    } else if (passed) {
      headline = strings.isTaglish ? 'Magaling!' : 'Great eye!';
      subline = strings.isTaglish
          ? 'Malakas na ang bantay mo laban sa text at call scams.'
          : 'Your instincts are sharp against common PH text and call scams.';
    } else {
      headline = strings.isTaglish ? 'Magandang ensayo!' : 'Good practice!';
      subline = strings.isTaglish
          ? 'Mas madaling mahuli ang scam kapag laging sinusuri ang domain at OTP.'
          : 'Another quick round will lock in those domain and OTP red flags.';
    }

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Full-Bleed Celebration Canopy
          GuardiaHeroCanopy(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            bottomRadius: 28,
            radarCenter: const Alignment(0.0, -0.1),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _CanopyCloseButton(
                          tooltip: strings.isTaglish ? 'Isara' : 'Close',
                          hapticsEnabled: haptics,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            strings.isTaglish
                                ? 'Tapos na ang Round'
                                : 'Round Complete',
                            style: AppTypography.label.copyWith(
                              color: GuardiaHeroCanopy.inkMuted,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ProtectionStatusPill(
                          label: perfect
                              ? (strings.isTaglish ? 'Perpekto' : 'Perfect')
                              : (passed
                                    ? (strings.isTaglish ? 'Pasado' : 'Passed')
                                    : (strings.isTaglish
                                          ? 'Ensayo'
                                          : 'Practice')),
                          iconName: passed ? 'shield-check' : 'zap',
                          inverted: true,
                          showDot: false,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: GuardiaHeroCanopy.glassFill,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: GuardiaHeroCanopy.glassBorder,
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: PixelIcon(
                        passed ? 'shield-check' : 'zap',
                        size: 34,
                        color: GuardiaHeroCanopy.ink,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      headline,
                      textAlign: TextAlign.center,
                      style: AppTypography.h1.copyWith(
                        color: GuardiaHeroCanopy.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subline,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMuted.copyWith(
                        fontSize: 14,
                        color: GuardiaHeroCanopy.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Score Breakdown & Actions
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StaggeredBlurReveal(
                      index: 0,
                      child: SurfaceCard(
                        padding: const EdgeInsets.all(20),
                        radius: AppRadius.xl,
                        child: Column(
                          children: [
                            Text(
                              strings.isTaglish
                                  ? 'SCORE MO SA ROUND'
                                  : 'ROUND SCORE',
                              style: AppTypography.eyebrow.copyWith(
                                color: palette.muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            disableAnimations
                                ? Text(
                                    '$_roundScore / ${_questions.length}',
                                    style: AppTypography.monoScore.copyWith(
                                      fontSize: 40,
                                      color: passed
                                          ? palette.brand
                                          : palette.riskMedium,
                                    ),
                                  )
                                : TweenAnimationBuilder<double>(
                                    tween: Tween<double>(
                                      begin: 0,
                                      end: _roundScore.toDouble(),
                                    ),
                                    duration: AppDurations.countUp,
                                    curve: Curves.easeOutCubic,
                                    builder: (context, val, _) => Text(
                                      '${val.round()} / ${_questions.length}',
                                      style: AppTypography.monoScore.copyWith(
                                        fontSize: 40,
                                        color: passed
                                            ? palette.brand
                                            : palette.riskMedium,
                                      ),
                                    ),
                                  ),
                            const SizedBox(height: 14),
                            // per-question hit/miss strip (wraps cleanly for 15/All or 200% font)
                            if (_results.length <= 10 && textScale < 1.5)
                              Row(
                                children: List.generate(_results.length, (i) {
                                  final hit = _results[i] == true;
                                  return Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        right: i < _results.length - 1 ? 5 : 0,
                                      ),
                                      child: Container(
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: hit
                                              ? palette.riskLowTint
                                              : palette.riskHighTint,
                                          borderRadius: AppRadius.borderPill,
                                          border: Border.all(
                                            color: hit
                                                ? palette.riskLowBorder
                                                : palette.riskHighBorder,
                                            width: 0.9,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: PixelIcon(
                                          hit ? 'check' : 'x-circle',
                                          size: 13,
                                          color: hit
                                              ? palette.riskLow
                                              : palette.riskHigh,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              )
                            else
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                alignment: WrapAlignment.center,
                                children: List.generate(_results.length, (i) {
                                  final hit = _results[i] == true;
                                  return Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: hit
                                          ? palette.riskLowTint
                                          : palette.riskHighTint,
                                      borderRadius: AppRadius.borderPill,
                                      border: Border.all(
                                        color: hit
                                            ? palette.riskLowBorder
                                            : palette.riskHighBorder,
                                        width: 0.85,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: PixelIcon(
                                      hit ? 'check' : 'x-circle',
                                      size: 12,
                                      color: hit
                                          ? palette.riskLow
                                          : palette.riskHigh,
                                    ),
                                  );
                                }),
                              ),
                            const SizedBox(height: 18),
                            BentoMetricStrip(
                              tinted: true,
                              radius: AppRadius.md,
                              items: [
                                BentoMetricItem(
                                  label: strings.isTaglish
                                      ? 'Round'
                                      : 'This Round',
                                  value: '$roundPct%',
                                  numericValue: roundPct,
                                  valueSuffix: '%',
                                  tone: passed
                                      ? GuardiaTone.success
                                      : GuardiaTone.warning,
                                ),
                                BentoMetricItem(
                                  label: 'Best Streak',
                                  value: '${_settings.quizBestStreak}',
                                  numericValue: _settings.quizBestStreak,
                                  tone: GuardiaTone.brand,
                                ),
                                BentoMetricItem(
                                  label: strings.isTaglish
                                      ? 'Kabuuang Tama'
                                      : 'Accuracy',
                                  value: '$accuracyPct%',
                                  numericValue: accuracyPct,
                                  valueSuffix: '%',
                                  tone: GuardiaTone.neutral,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Missed Questions Review OR Perfect Score Celebration
                    StaggeredBlurReveal(
                      index: 1,
                      child: missedItems.isEmpty
                          ? SurfaceCard(
                              padding: const EdgeInsets.all(18),
                              radius: AppRadius.lg,
                              borderColor: palette.riskLowBorder,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const TintedIconBadge(
                                    iconName: 'shield-check',
                                    size: 42,
                                    iconSize: 20,
                                    radius: 12,
                                    tone: GuardiaTone.success,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          strings.isTaglish
                                              ? 'Zero mali — ang talas ng mata mo!'
                                              : 'Zero mistakes — sharp eyes!',
                                          style: AppTypography.title.copyWith(
                                            fontSize: 15.5,
                                            color: palette.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          strings.isTaglish
                                              ? 'Nahuli mo lahat ng scam clue at lehitimong mensahe sa round na ito.'
                                              : 'You spotted every scam clue and safe notice without a single miss.',
                                          style: AppTypography.bodyMuted
                                              .copyWith(
                                                fontSize: 13.5,
                                                height: 1.45,
                                                color: palette.muted,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                EditorialSectionHeader(
                                  title: strings.isTaglish
                                      ? 'BALIKAN ANG MGA MALI'
                                      : 'REVIEW MISSED QUESTIONS',
                                  countLabel: '${missedItems.length}',
                                  leadingIcon: 'alert-triangle',
                                ),
                                const SizedBox(height: 10),
                                for (
                                  var i = 0;
                                  i < missedItems.length;
                                  i++
                                ) ...[
                                  if (i > 0) const SizedBox(height: 10),
                                  _MissedQuestionCard(
                                    questionNumber: missedItems[i].index + 1,
                                    question: missedItems[i].question,
                                    isTaglish: strings.isTaglish,
                                  ),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 18),

                    // Round Length Picker + Replay Actions
                    StaggeredBlurReveal(
                      index: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SurfaceCard(
                            padding: const EdgeInsets.all(14),
                            radius: AppRadius.lg,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.isTaglish
                                      ? 'HABA NG SUSUNOD NA ROUND'
                                      : 'NEXT ROUND LENGTH',
                                  style: AppTypography.eyebrow.copyWith(
                                    fontSize: 10.5,
                                    color: palette.muted,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _RoundLengthPicker(
                                  options: _roundLengthOptions,
                                  selectedLength: _selectedRoundLength,
                                  totalAvailable: _totalAvailableQuestions,
                                  isTaglish: strings.isTaglish,
                                  hapticsEnabled: haptics,
                                  inverted: false,
                                  onSelect: (length) {
                                    setState(
                                      () => _selectedRoundLength = length,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          PrimaryButton(
                            label: strings.isTaglish
                                ? 'Maglaro Ulit'
                                : 'Play Another Round',
                            leadingIcon: 'refresh-cw',
                            onPressed: _startNewRound,
                          ),
                          const SizedBox(height: 10),
                          SecondaryButton(
                            label: strings.isTaglish ? 'Tapos na' : 'Done',
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopProgressHeader extends StatelessWidget {
  const _TopProgressHeader({
    required this.results,
    required this.currentIndex,
    required this.currentStreak,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.stackProgress,
    required this.onClose,
  });

  final List<bool?> results;
  final int currentIndex;
  final int currentStreak;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool stackProgress;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final answeredCount = results.where((r) => r != null).length;
    final progressFraction = results.isEmpty
        ? 0.0
        : ((currentIndex + (results[currentIndex] != null ? 1 : 0)) /
                  results.length)
              .clamp(0.0, 1.0);

    final Widget progressBar;
    if (results.length <= 15) {
      final gap = results.length > 10 ? 3.0 : 5.0;
      progressBar = Row(
        children: [
          for (var i = 0; i < results.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(
              child: AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : AppDurations.selection,
                curve: Curves.easeOutCubic,
                height: i == currentIndex && results[i] == null ? 7.5 : 6,
                decoration: BoxDecoration(
                  color: _segmentColor(i),
                  borderRadius: AppRadius.borderPill,
                ),
              ),
            ),
          ],
        ],
      );
    } else {
      progressBar = ClipRRect(
        borderRadius: AppRadius.borderPill,
        child: Container(
          height: 7,
          color: Colors.white.withValues(alpha: 0.22),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: math.max(
              progressFraction,
              answeredCount == 0 ? 1 / results.length : progressFraction,
            ),
            child: AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : AppDurations.selection,
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.borderPill,
              ),
            ),
          ),
        ),
      );
    }

    final streakPill = ProtectionStatusPill(
      label: 'Streak $currentStreak',
      iconName: 'zap',
      inverted: true,
      showDot: false,
      compact: true,
    );

    final closeBtn = _CanopyCloseButton(
      tooltip: isTaglish ? 'Isara' : 'Close',
      hapticsEnabled: hapticsEnabled,
      onTap: onClose,
    );

    if (stackProgress) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              closeBtn,
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: streakPill,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          progressBar,
        ],
      );
    }

    return Row(
      children: [
        closeBtn,
        const SizedBox(width: 12),
        Expanded(child: progressBar),
        const SizedBox(width: 12),
        Flexible(flex: 0, child: streakPill),
      ],
    );
  }

  Color _segmentColor(int index) {
    final result = results[index];
    if (result == true) return Colors.white;
    if (result == false) return const Color(0xFFFF8A8A);
    if (index == currentIndex) return Colors.white.withValues(alpha: 0.72);
    return Colors.white.withValues(alpha: 0.24);
  }
}

class _CanopyCloseButton extends StatelessWidget {
  const _CanopyCloseButton({
    required this.tooltip,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String tooltip;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        semanticLabel: tooltip,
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
    );
  }
}

class _SmsPreviewCard extends StatelessWidget {
  const _SmsPreviewCard({
    super.key,
    required this.question,
    required this.isTaglish,
  });

  final SpotterQuestion question;
  final bool isTaglish;

  bool get _isVideoScenario =>
      question.sender.toLowerCase().contains('video') ||
      question.message.startsWith('[Video call');

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isVideo = _isVideoScenario;

    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      radius: AppRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Realistic Incoming SMS / Call Header
          Row(
            children: [
              TintedIconBadge(
                iconName: isVideo ? 'video' : 'message-square',
                size: 38,
                tone: isVideo ? GuardiaTone.brand : GuardiaTone.neutral,
                circular: true,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question.sender,
                      style: AppTypography.label.copyWith(
                        fontSize: 15.5,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      isVideo
                          ? (isTaglish
                                ? 'Video Call · Incoming'
                                : 'Video Call · Live incoming')
                          : (isTaglish
                                ? 'SMS · Bagong mensahe'
                                : 'SMS · Incoming message'),
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: ProtectionStatusPill(
                  label: isVideo ? 'CALL' : 'SMS',
                  tone: isVideo ? GuardiaTone.brand : GuardiaTone.neutral,
                  showDot: isVideo,
                  pulsing: false,
                  compact: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: palette.line),
          const SizedBox(height: 14),

          // Incoming Message / Call Transcript Bubble
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(6),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
            ),
            child: Text(
              question.message,
              style: AppTypography.body.copyWith(
                fontSize: 16,
                height: 1.54,
                color: palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DecisionButtonGroup extends StatelessWidget {
  const _DecisionButtonGroup({
    super.key,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onPickLegit,
    required this.onPickScam,
  });

  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onPickLegit;
  final VoidCallback onPickScam;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _VerdictChoiceButton(
          label: isTaglish ? 'Totoo / Legit' : 'Real / Legit',
          caption: isTaglish
              ? 'Ligtas na notice o normal na chat'
              : 'Safe notice or ordinary message',
          iconName: 'shield-check',
          tone: GuardiaTone.success,
          backgroundColor: palette.riskLowTint,
          borderColor: palette.riskLowBorder,
          foregroundColor: palette.riskLow,
          hapticsEnabled: hapticsEnabled,
          semanticLabel: isTaglish
              ? 'Piliin: Legit na mensahe'
              : 'Choose: Real or Legit',
          onPressed: onPickLegit,
        ),
        const SizedBox(height: 10),
        _VerdictChoiceButton(
          label: isTaglish ? 'Scam / Peke' : 'Scam / Fake',
          caption: isTaglish
              ? 'May red flags, pekeng link, o modus'
              : 'Red flags, fake domain, or trap',
          iconName: 'shield-ban',
          tone: GuardiaTone.danger,
          backgroundColor: palette.riskHighTint,
          borderColor: palette.riskHighBorder,
          foregroundColor: palette.riskHigh,
          hapticsEnabled: hapticsEnabled,
          semanticLabel: isTaglish
              ? 'Piliin: Scam na mensahe'
              : 'Choose: Scam message',
          onPressed: onPickScam,
        ),
      ],
    );
  }
}

class _VerdictChoiceButton extends StatelessWidget {
  const _VerdictChoiceButton({
    required this.label,
    required this.caption,
    required this.iconName,
    required this.tone,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.hapticsEnabled,
    required this.semanticLabel,
    required this.onPressed,
  });

  final String label;
  final String caption;
  final String iconName;
  final GuardiaTone tone;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final bool hapticsEnabled;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SpringButton(
      onPressed: onPressed,
      haptic: hapticsEnabled,
      scaleDown: 0.97,
      borderRadius: AppRadius.borderLg,
      semanticLabel: semanticLabel,
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: AppRadius.borderLg,
          border: Border.all(color: borderColor, width: 1.25),
        ),
        child: Row(
          children: [
            TintedIconBadge(
              iconName: iconName,
              size: 36,
              radius: 10,
              tone: tone,
              backgroundColor: palette.surface.withValues(
                alpha: palette.isDark ? 0.25 : 0.92,
              ),
              iconColor: foregroundColor,
              borderColor: borderColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: AppTypography.button.copyWith(
                      color: foregroundColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PixelIcon('chevron-right', size: 17, color: foregroundColor),
          ],
        ),
      ),
    );
  }
}

class _VerdictFeedbackCard extends StatelessWidget {
  const _VerdictFeedbackCard({
    required this.question,
    required this.isCorrect,
    required this.isTaglish,
  });

  final SpotterQuestion question;
  final bool isCorrect;
  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final Color bannerColor;
    final String bannerTitle;
    final String bannerIcon;

    if (isCorrect && question.isScam) {
      bannerColor = palette.riskLow;
      bannerTitle = isTaglish
          ? 'Nahuli mo — Scam ito'
          : 'Spot On — That\'s a Scam';
      bannerIcon = 'check-circle';
    } else if (isCorrect && !question.isScam) {
      bannerColor = palette.riskLow;
      bannerTitle = isTaglish ? 'Tama — Ligtas ito' : 'Good Eye — Safe Message';
      bannerIcon = 'shield-check';
    } else if (!isCorrect && question.isScam) {
      bannerColor = palette.riskHigh;
      bannerTitle = isTaglish
          ? 'Ingat — Scam pala ito'
          : 'Watch Out — That\'s a Scam';
      bannerIcon = 'shield-ban';
    } else {
      bannerColor = palette.riskMedium;
      bannerTitle = isTaglish
          ? 'Safe pala — Legit ito'
          : 'Actually Safe — Legit Notice';
      bannerIcon = 'alert-triangle';
    }

    final clueHeading = question.isScam
        ? (isTaglish ? 'BAKIT SCAM (RED FLAGS)' : 'WHY IT\'S A SCAM')
        : (isTaglish ? 'BAKIT LIGTAS (SAFE SIGNALS)' : 'WHY IT\'S SAFE');

    final explanation = isTaglish ? question.reasonTaglish : question.reasonEn;

    return SurfaceCard(
      padding: EdgeInsets.zero,
      radius: AppRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GuardiaVerdictHeader(
            color: bannerColor,
            eyebrow: question.clueTag,
            title: bannerTitle,
            iconName: bannerIcon,
            topRadius: AppRadius.xl,
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  clueHeading,
                  style: AppTypography.eyebrow.copyWith(
                    fontSize: 10.5,
                    color: palette.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  explanation,
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 14.5,
                    height: 1.5,
                    color: palette.ink,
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

class _RoundLengthPicker extends StatelessWidget {
  const _RoundLengthPicker({
    required this.options,
    required this.selectedLength,
    required this.totalAvailable,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.inverted,
    required this.onSelect,
  });

  final List<int> options;
  final int selectedLength;
  final int totalAvailable;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool inverted;
  final ValueChanged<int> onSelect;

  String _labelFor(int length) {
    if (length >= totalAvailable) {
      return isTaglish ? 'Lahat ($totalAvailable)' : 'All ($totalAvailable)';
    }
    return isTaglish ? '$length tanong' : '$length cards';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final length in options)
          Semantics(
            button: true,
            selected: selectedLength == length,
            label: _labelFor(length),
            child: SpringButton(
              onPressed: () => onSelect(length),
              haptic: hapticsEnabled,
              borderRadius: AppRadius.borderPill,
              child: AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : AppDurations.selection,
                curve: Curves.easeOutCubic,
                constraints: const BoxConstraints(minHeight: 34),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: selectedLength == length
                      ? (inverted ? Colors.white : palette.ctaFill)
                      : (inverted
                            ? GuardiaHeroCanopy.glassFill
                            : palette.surfaceMuted),
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: selectedLength == length
                        ? (inverted ? Colors.white : palette.ctaFill)
                        : (inverted
                              ? GuardiaHeroCanopy.glassBorder
                              : palette.line),
                    width: 0.85,
                  ),
                ),
                child: Text(
                  _labelFor(length),
                  style: AppTypography.label.copyWith(
                    fontSize: 12.5,
                    color: selectedLength == length
                        ? (inverted ? const Color(0xFF0A1512) : palette.ctaInk)
                        : (inverted ? GuardiaHeroCanopy.ink : palette.ink),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MissedQuestionCard extends StatelessWidget {
  const _MissedQuestionCard({
    required this.questionNumber,
    required this.question,
    required this.isTaglish,
  });

  final int questionNumber;
  final SpotterQuestion question;
  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isScam = question.isScam;
    final badgeFill = isScam ? palette.riskHighTint : palette.riskLowTint;
    final badgeBorder = isScam ? palette.riskHighBorder : palette.riskLowBorder;
    final badgeInk = isScam ? palette.riskHigh : palette.riskLow;
    final verdictLabel = isScam
        ? (isTaglish ? 'SCAM / PEKE' : 'SCAM')
        : (isTaglish ? 'TOTOO / LEGIT' : 'REAL / LEGIT');

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceMuted,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  '#$questionNumber',
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.muted,
                  ),
                ),
              ),
              Text(
                question.sender,
                style: AppTypography.label.copyWith(
                  fontSize: 14,
                  color: palette.ink,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: badgeFill,
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(color: badgeBorder, width: 0.75),
                ),
                child: Text(
                  verdictLabel,
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: badgeInk,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceMuted,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  question.clueTag,
                  style: AppTypography.meta.copyWith(
                    fontSize: 11,
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: AppRadius.borderMd,
            ),
            child: Text(
              question.message,
              style: AppTypography.bodySoft.copyWith(
                fontSize: 13.5,
                height: 1.45,
                color: palette.ink,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isTaglish ? question.reasonTaglish : question.reasonEn,
            style: AppTypography.bodyMuted.copyWith(
              fontSize: 13.5,
              height: 1.48,
              color: palette.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}
