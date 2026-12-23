import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/scam_spotter_data.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Interactive "Real or Scam?" 60-Second Trainer.
/// Plays a balanced 6-question round drawn offline from
/// [RescueAndTrainerData.spotterQuestions], reacts live with [BantayMascot],
/// explains each clue, and persists streak & accuracy stats via [onUpdateSettings].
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
  static const int _roundLength = 6;

  final math.Random _random = math.Random();
  late AppSettings _settings;
  late List<SpotterQuestion> _questions;
  late List<bool?> _results;

  int _roundNumber = 0;
  int _currentIndex = 0;
  int _roundScore = 0;
  int _currentStreak = 0;
  int _roundBestStreak = 0;
  bool? _selectedIsScam;
  bool _roundComplete = false;
  String? _lastFirstQuestionId;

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
    final scams = RescueAndTrainerData.spotterQuestions
        .where((q) => q.isScam)
        .toList()
      ..shuffle(_random);
    final legits = RescueAndTrainerData.spotterQuestions
        .where((q) => !q.isScam)
        .toList()
      ..shuffle(_random);

    final targetScams = math.min(_roundLength ~/ 2, scams.length);
    final targetLegits = math.min(_roundLength - targetScams, legits.length);

    final picked = <SpotterQuestion>[
      ...scams.take(targetScams),
      ...legits.take(targetLegits),
    ];

    if (picked.length < _roundLength) {
      final remaining = RescueAndTrainerData.spotterQuestions
          .where((q) => !picked.contains(q))
          .toList()
        ..shuffle(_random);
      picked.addAll(remaining.take(_roundLength - picked.length));
    }

    picked.shuffle(_random);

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

  BantayMood get _activeMascotMood {
    if (!_hasAnswered) return BantayMood.idle;
    if (_answeredCorrectly) return BantayMood.celebrate;
    return _currentQuestion.isScam ? BantayMood.danger : BantayMood.caution;
  }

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
      body: SafeArea(
        child: _roundComplete
            ? _buildSummaryView(context, palette, strings)
            : _buildQuizView(context, palette, strings),
      ),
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
    final stackControls = textScale >= 1.55;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final isLastQuestion = _currentIndex == _questions.length - 1;

    return Column(
      children: [
        // Top Bar: Close + 6-segment progress + Live Streak Pill
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _TopProgressHeader(
                results: _results,
                currentIndex: _currentIndex,
                currentStreak: _currentStreak,
                isTaglish: strings.isTaglish,
                hapticsEnabled: haptics,
                stackProgress: stackControls,
                onClose: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),

        // Scrollable Quiz Stage
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Live Bantay Guardian + Question Step Counter
                    Column(
                      children: [
                        if (_settings.showMascot) ...[
                          BantayMascot(
                            size: 92,
                            mood: _activeMascotMood,
                            hapticsEnabled: haptics,
                            semanticLabel: strings.isTaglish
                                ? 'Si Bantay sa Real or Scam quiz'
                                : 'Bantay reacting to your quiz answer',
                          ),
                          const SizedBox(height: 4),
                        ] else
                          const SizedBox(height: 10),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.tint,
                                borderRadius: AppRadius.borderPill,
                              ),
                              child: Text(
                                '${_currentIndex + 1} / ${_questions.length}',
                                style: AppTypography.monoSmall.copyWith(
                                  color: palette.inkSoft,
                                ),
                              ),
                            ),
                            Text(
                              _promptStatusText(strings),
                              textAlign: TextAlign.center,
                              style: AppTypography.meta.copyWith(
                                color: _hasAnswered
                                    ? (_answeredCorrectly
                                        ? palette.riskLow
                                        : palette.riskHigh)
                                    : palette.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // iMessage / SMS Style Message Card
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

                    // Decision Controls OR Animated Verdict Reveal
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
                              stackVertically: stackControls,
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
                                          : 'Next'),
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
        ),
      ],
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
            : 'Watch out — that one was a scam.')
        : (strings.isTaglish
            ? 'Safe pala — legit na notice ito.'
            : 'Safe to keep — that notice was legit.');
  }

  Widget _buildSummaryView(
    BuildContext context,
    AppPalette palette,
    AppStrings strings,
  ) {
    final haptics = _settings.hapticsEnabled;
    final passed = _roundScore >= 4;
    final perfect = _roundScore == _questions.length;
    final totalAnswered = _settings.quizTotalAnswered;
    final accuracyPct = totalAnswered > 0
        ? ((_settings.quizTotalCorrect / totalAnswered) * 100).round()
        : ((_roundScore / _questions.length) * 100).round();
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackStats = textScale >= 1.55;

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
          ? 'Malakas na ang bantay mo laban sa text scam.'
          : 'Your instincts are sharp against common PH text scams.';
    } else {
      headline =
          strings.isTaglish ? 'Magandang ensayo!' : 'Good practice!';
      subline = strings.isTaglish
          ? 'Mas madaling mahuli ang scam kapag laging sinusuri ang domain at OTP.'
          : 'Another quick round will lock in those domain and OTP red flags.';
    }

    return Column(
      children: [
        // Minimal top close row
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                children: [
                  _CircleCloseButton(
                    tooltip: strings.isTaglish ? 'Isara' : 'Close',
                    hapticsEnabled: haptics,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      strings.isTaglish ? 'Tapos na ang Round' : 'Round Complete',
                      style: AppTypography.label.copyWith(color: palette.muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StaggeredBlurReveal(
                      index: 0,
                      child: Column(
                        children: [
                          if (_settings.showMascot) ...[
                            BantayMascot(
                              size: 132,
                              mood: passed
                                  ? BantayMood.celebrate
                                  : BantayMood.caution,
                              hapticsEnabled: haptics,
                              semanticLabel: passed
                                  ? 'Bantay celebrating your quiz score'
                                  : 'Bantay encouraging another round',
                            ),
                            const SizedBox(height: 8),
                          ] else
                            const SizedBox(height: 16),
                          Text(
                            headline,
                            textAlign: TextAlign.center,
                            style: AppTypography.h1.copyWith(
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subline,
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMuted.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Score & Stats Card
                    StaggeredBlurReveal(
                      index: 1,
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
                            Text(
                              '$_roundScore / ${_questions.length}',
                              style: AppTypography.monoScore.copyWith(
                                fontSize: 38,
                                color: passed
                                    ? palette.brand
                                    : palette.riskMedium,
                              ),
                            ),
                            const SizedBox(height: 14),
                            // 6-question hit/miss strip
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: List.generate(_results.length, (i) {
                                final hit = _results[i] == true;
                                return Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: hit
                                        ? palette.riskLowTint
                                        : palette.riskHighTint,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: hit
                                          ? palette.riskLowBorder
                                          : palette.riskHighBorder,
                                      width: 1.2,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: PixelIcon(
                                    hit ? 'check' : 'x-circle',
                                    size: 14,
                                    color: hit
                                        ? palette.riskLow
                                        : palette.riskHigh,
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 18),
                            Divider(height: 1, color: palette.line),
                            const SizedBox(height: 16),
                            if (stackStats)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _SummaryStatTile(
                                    label: 'Best Streak',
                                    value: '${_settings.quizBestStreak}',
                                    iconName: 'zap',
                                    accent: palette.brand,
                                  ),
                                  const SizedBox(height: 10),
                                  _SummaryStatTile(
                                    label: strings.isTaglish
                                        ? 'Kabuuang Tama'
                                        : 'Accuracy',
                                    value: '$accuracyPct%',
                                    iconName: 'shield-check',
                                    accent: palette.ink,
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    child: _SummaryStatTile(
                                      label: 'Best Streak',
                                      value: '${_settings.quizBestStreak}',
                                      iconName: 'zap',
                                      accent: palette.brand,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _SummaryStatTile(
                                      label: strings.isTaglish
                                          ? 'Kabuuang Tama'
                                          : 'Accuracy',
                                      value: '$accuracyPct%',
                                      iconName: 'shield-check',
                                      accent: palette.ink,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    StaggeredBlurReveal(
                      index: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
        ),
      ],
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
    final palette = context.palette;

    final progressBar = Row(
      children: [
        for (var i = 0; i < results.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: AnimatedContainer(
              duration: AppDurations.selection,
              curve: Curves.easeOutCubic,
              height: 7,
              decoration: BoxDecoration(
                color: _segmentColor(palette, i),
                borderRadius: AppRadius.borderPill,
              ),
            ),
          ),
        ],
      ],
    );

    final streakPill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: currentStreak > 0 ? palette.brandTint : palette.tint,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: currentStreak > 0 ? palette.brandBorder : palette.line,
          width: palette.cardBorderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelIcon(
            'zap',
            size: 13,
            color: currentStreak > 0 ? palette.brand : palette.muted,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              'Streak $currentStreak',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.monoSmall.copyWith(
                color: currentStreak > 0 ? palette.brandDark : palette.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    final closeBtn = _CircleCloseButton(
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
          const SizedBox(height: 10),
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

  Color _segmentColor(AppPalette palette, int index) {
    final result = results[index];
    if (result == true) return palette.brand;
    if (result == false) return palette.riskHigh.withValues(alpha: 0.72);
    if (index == currentIndex) return palette.brand.withValues(alpha: 0.36);
    return palette.tintStrong;
  }
}

class _CircleCloseButton extends StatelessWidget {
  const _CircleCloseButton({
    required this.tooltip,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String tooltip;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Tooltip(
      message: tooltip,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        semanticLabel: tooltip,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: palette.surface,
            shape: BoxShape.circle,
            border: palette.showDefaultCardBorder
                ? Border.all(color: palette.line, width: palette.cardBorderWidth)
                : null,
            boxShadow: palette.cardShadows,
          ),
          alignment: Alignment.center,
          child: PixelIcon(
            'arrow-right',
            size: 18,
            color: palette.ink,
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      radius: AppRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Authentic SMS Header Row
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.tint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  'message-square',
                  size: 18,
                  color: palette.inkSoft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question.sender,
                      style: AppTypography.label.copyWith(
                        fontSize: 15,
                        color: palette.ink,
                      ),
                    ),
                    Text(
                      isTaglish ? 'SMS · Bagong mensahe' : 'SMS · Just now',
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: palette.line),
          const SizedBox(height: 14),

          // Incoming iMessage/SMS Bubble
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: palette.tint,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(6),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: palette.showDefaultCardBorder
                  ? Border.all(
                      color: palette.line,
                      width: palette.cardBorderWidth,
                    )
                  : null,
            ),
            child: Text(
              question.message,
              style: AppTypography.body.copyWith(
                fontSize: 16,
                height: 1.52,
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
    required this.stackVertically,
    required this.onPickLegit,
    required this.onPickScam,
  });

  final bool isTaglish;
  final bool hapticsEnabled;
  final bool stackVertically;
  final VoidCallback onPickLegit;
  final VoidCallback onPickScam;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final legitButton = _VerdictChoiceButton(
      label: 'Legit',
      iconName: 'shield-check',
      backgroundColor: palette.riskLowTint,
      borderColor: palette.riskLowBorder,
      foregroundColor: palette.riskLow,
      hapticsEnabled: hapticsEnabled,
      semanticLabel:
          isTaglish ? 'Piliin: Legit na mensahe' : 'Choose: Legit message',
      onPressed: onPickLegit,
    );

    final scamButton = _VerdictChoiceButton(
      label: 'Scam',
      iconName: 'shield-ban',
      backgroundColor: palette.riskHighTint,
      borderColor: palette.riskHighBorder,
      foregroundColor: palette.riskHigh,
      hapticsEnabled: hapticsEnabled,
      semanticLabel:
          isTaglish ? 'Piliin: Scam na mensahe' : 'Choose: Scam message',
      onPressed: onPickScam,
    );

    if (stackVertically) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          legitButton,
          const SizedBox(height: 10),
          scamButton,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: legitButton),
        const SizedBox(width: 12),
        Expanded(child: scamButton),
      ],
    );
  }
}

class _VerdictChoiceButton extends StatelessWidget {
  const _VerdictChoiceButton({
    required this.label,
    required this.iconName,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.hapticsEnabled,
    required this.semanticLabel,
    required this.onPressed,
  });

  final String label;
  final String iconName;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;
  final bool hapticsEnabled;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SpringButton(
      onPressed: onPressed,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      semanticLabel: semanticLabel,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: AppRadius.borderLg,
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PixelIcon(iconName, size: 20, color: foregroundColor),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.button.copyWith(
                  color: foregroundColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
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
    final accent = isCorrect ? palette.riskLow : palette.riskHigh;
    final fill = isCorrect ? palette.riskLowTint : palette.riskHighTint;
    final border = isCorrect ? palette.riskLowBorder : palette.riskHighBorder;

    final title = isCorrect
        ? (isTaglish ? 'Tama!' : 'Correct!')
        : (isTaglish ? 'Muntik na!' : 'Close call!');

    final verdictLine = question.isScam
        ? (isTaglish ? 'Scam ang mensaheng ito.' : 'This message is a scam.')
        : (isTaglish
            ? 'Lehitimo ang mensaheng ito.'
            : 'This message is legitimate.');

    final explanation =
        isTaglish ? question.reasonTaglish : question.reasonEn;

    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      radius: AppRadius.lg,
      color: fill,
      borderColor: border,
      borderWidth: 1.4,
      shadows: const [],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PixelIcon(
                      isCorrect ? 'check-circle' : 'alert-triangle',
                      size: 20,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        title,
                        style: AppTypography.h2.copyWith(color: accent),
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(color: border, width: 1),
                  ),
                  child: Text(
                    question.clueTag,
                    style: AppTypography.monoSmall.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            verdictLine,
            style: AppTypography.label.copyWith(color: palette.ink),
          ),
          const SizedBox(height: 4),
          Text(
            explanation,
            style: AppTypography.bodySoft.copyWith(
              fontSize: 14.5,
              height: 1.48,
              color: palette.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStatTile extends StatelessWidget {
  const _SummaryStatTile({
    required this.label,
    required this.value,
    required this.iconName,
    required this.accent,
  });

  final String label;
  final String value;
  final String iconName;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.tint,
        borderRadius: AppRadius.borderMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PixelIcon(iconName, size: 15, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.muted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.monoScore.copyWith(
              fontSize: 22,
              color: palette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
