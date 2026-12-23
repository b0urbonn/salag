// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/scam_spotter_data.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// 1-Tap Emergency Panic Rescue Kit for users who already clicked a scam link,
/// shared an OTP/MPIN, sent money, or installed a suspicious `.apk`.
///
/// Designed for calm, high-clarity triage: 1-tap scenario switcher, semantic
/// urgency hero with live segmented progress, interactive checkable action
/// checklist, and zero-permission quick dial + CICC/PNP-ACG report copy.
class EmergencyRescueScreen extends StatefulWidget {
  const EmergencyRescueScreen({
    super.key,
    required this.settings,
    required this.androidBridge,
    this.initialScenarioId,
    this.suspiciousDomain,
  });

  final AppSettings settings;
  final AndroidBridge androidBridge;
  final String? initialScenarioId;
  final String? suspiciousDomain;

  @override
  State<EmergencyRescueScreen> createState() => _EmergencyRescueScreenState();
}

class _EmergencyRescueScreenState extends State<EmergencyRescueScreen> {
  static const String _defaultScenarioId = 'shared_otp';

  late String _selectedScenarioId;
  final Map<String, Set<int>> _completedByScenario = <String, Set<int>>{};

  @override
  void initState() {
    super.initState();
    _selectedScenarioId = _resolveInitialScenarioId(widget.initialScenarioId);
  }

  @override
  void didUpdateWidget(covariant EmergencyRescueScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialScenarioId != oldWidget.initialScenarioId &&
        widget.initialScenarioId != null) {
      final resolved = _resolveInitialScenarioId(widget.initialScenarioId);
      if (resolved != _selectedScenarioId) {
        _selectedScenarioId = resolved;
      }
    }
  }

  String _resolveInitialScenarioId(String? candidate) {
    final scenarios = RescueAndTrainerData.rescueScenarios;
    if (candidate != null && scenarios.any((s) => s.id == candidate)) {
      return candidate;
    }
    if (scenarios.any((s) => s.id == _defaultScenarioId)) {
      return _defaultScenarioId;
    }
    return scenarios.first.id;
  }

  RescueScenario get _activeScenario {
    return RescueAndTrainerData.rescueScenarios.firstWhere(
      (s) => s.id == _selectedScenarioId,
      orElse: () => RescueAndTrainerData.rescueScenarios.first,
    );
  }

  Set<int> _completedSetFor(String scenarioId) {
    return _completedByScenario.putIfAbsent(scenarioId, () => <int>{});
  }

  bool _isTaglish(AppSettings settings) =>
      settings.language == AppLanguage.taglish;

  bool _isMediumUrgency(RescueScenario scenario) =>
      scenario.id == 'clicked_link';

  String? get _cleanSuspiciousDomain {
    final trimmed = widget.suspiciousDomain?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  String _shortPillLabel(RescueScenario scenario, bool isTaglish) {
    return switch (scenario.id) {
      'shared_otp' => isTaglish ? 'OTP / MPIN' : 'Entered OTP',
      'sent_money' => isTaglish ? 'Nagpadala ng Pera' : 'Sent Money',
      'clicked_link' => isTaglish ? 'Na-click ang Link' : 'Clicked Link',
      'installed_apk' => isTaglish ? 'Unknown App' : 'Unknown App',
      _ => isTaglish ? scenario.titleTaglish : scenario.titleEn,
    };
  }

  void _selectScenario(String scenarioId) {
    if (_selectedScenarioId == scenarioId) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() => _selectedScenarioId = scenarioId);
  }

  void _toggleStep(RescueScenario scenario, int index, int totalSteps) {
    final completed = _completedSetFor(scenario.id);
    final wasCompleted = completed.contains(index);
    setState(() {
      if (wasCompleted) {
        completed.remove(index);
      } else {
        completed.add(index);
      }
    });

    if (widget.settings.hapticsEnabled) {
      if (!wasCompleted && completed.length == totalSteps) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    }
  }

  void _resetCurrentScenario(RescueScenario scenario) {
    final completed = _completedByScenario[scenario.id];
    if (completed == null || completed.isEmpty) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() => completed.clear());
  }

  Future<void> _handleQuickDial(RescueScenario scenario, bool isTaglish) async {
    final opened = await widget.androidBridge.openDialer(
      scenario.quickDialNumber,
    );
    if (!mounted || opened) return;

    await Clipboard.setData(ClipboardData(text: scenario.quickDialNumber));
    if (!mounted) return;
    _showSnackBar(
      isTaglish
          ? 'Hindi mabuksan ang dialer. Nakopya ang ${scenario.quickDialNumber}.'
          : 'Could not open dialer. Copied ${scenario.quickDialNumber} to clipboard.',
    );
  }

  Future<void> _handleCopyReportTemplate(
    RescueScenario scenario,
    bool isTaglish,
  ) async {
    final report = RescueAndTrainerData.buildIncidentReportTemplate(
      scenario: scenario,
      suspiciousDomain: _cleanSuspiciousDomain,
    );
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    _showSnackBar(
      isTaglish
          ? 'Nakopya na ang report template — handa nang ipadala sa CICC 1326 o PNP-ACG.'
          : 'Report template copied — ready to send to CICC 1326 or PNP-ACG.',
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTaglish = _isTaglish(widget.settings);
    final haptics = widget.settings.hapticsEnabled;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;

    final scenario = _activeScenario;
    final steps = isTaglish ? scenario.stepsTaglish : scenario.stepsEn;
    final completedSet = _completedSetFor(scenario.id);
    final completedCount = completedSet.where((i) => i < steps.length).length;
    final totalSteps = steps.length;
    final completedAll = totalSteps > 0 && completedCount == totalSteps;

    final isMedium = _isMediumUrgency(scenario);
    final Color bannerTint;
    final Color bannerBorder;
    final Color bannerAccent;
    final String bannerIcon;

    if (completedAll) {
      bannerTint = palette.riskLowTint;
      bannerBorder = palette.riskLowBorder;
      bannerAccent = palette.riskLow;
      bannerIcon = 'shield-check';
    } else if (isMedium) {
      bannerTint = palette.riskMediumTint;
      bannerBorder = palette.riskMediumBorder;
      bannerAccent = palette.riskMedium;
      bannerIcon = 'shield-alert';
    } else {
      bannerTint = palette.riskHighTint;
      bannerBorder = palette.riskHighBorder;
      bannerAccent = palette.riskHigh;
      bannerIcon = 'alert-triangle';
    }

    final onBrandInk = palette.isDark ? palette.canvas : palette.surface;
    final onDangerInk = palette.isDark ? palette.canvas : palette.surface;
    final cleanDomain = _cleanSuspiciousDomain;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(
              context: context,
              palette: palette,
              isTaglish: isTaglish,
              haptics: haptics,
              compactHeader: textScale > 1.25,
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
                        // 1. 1-Tap Scenario Selector
                        StaggeredBlurReveal(
                          index: 0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (isTaglish
                                        ? 'ANO ANG NANGYARI?'
                                        : 'WHAT HAPPENED?')
                                    .toUpperCase(),
                                style: AppTypography.eyebrow.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _ScenarioSelectorPills(
                                scenarios: RescueAndTrainerData.rescueScenarios,
                                selectedId: scenario.id,
                                completedByScenario: _completedByScenario,
                                isTaglish: isTaglish,
                                haptics: haptics,
                                labelBuilder: (s) =>
                                    _shortPillLabel(s, isTaglish),
                                onSelect: _selectScenario,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. Calming Urgency Hero Banner + Live Segmented Progress
                        StaggeredBlurReveal(
                          index: 1,
                          child: SurfaceCard(
                            color: bannerTint,
                            noBorder: !palette.showDefaultCardBorder,
                            borderColor: palette.showDefaultCardBorder
                                ? bannerBorder
                                : null,
                            radius: AppRadius.xl,
                            padding: const EdgeInsets.all(20),
                            shadows: const [],
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 1,
                                                ),
                                                child: PixelIcon(
                                                  bannerIcon,
                                                  size: 14,
                                                  color: bannerAccent,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  isTaglish
                                                      ? scenario.urgencyTaglish
                                                      : scenario.urgencyEn,
                                                  style: AppTypography.eyebrow
                                                      .copyWith(
                                                    color: bannerAccent,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            isTaglish
                                                ? scenario.titleTaglish
                                                : scenario.titleEn,
                                            style: AppTypography.h2.copyWith(
                                              fontSize: 20,
                                              color: palette.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            isTaglish
                                                ? scenario.subtitleTaglish
                                                : scenario.subtitleEn,
                                            style:
                                                AppTypography.bodySoft.copyWith(
                                              fontSize: 14.5,
                                              color: palette.inkSoft,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (widget.settings.showMascot) ...[
                                      const SizedBox(width: 12),
                                      BantayMascot(
                                        size: 68,
                                        mood: completedAll
                                            ? BantayMood.calm
                                            : BantayMood.caution,
                                        interactive: true,
                                        hapticsEnabled: haptics,
                                        semanticLabel: completedAll
                                            ? (isTaglish
                                                ? 'Kalmado na si Bantay'
                                                : 'Bantay is calm')
                                            : (isTaglish
                                                ? 'Nakabantay si Bantay'
                                                : 'Bantay is guiding your rescue steps'),
                                      ),
                                    ],
                                  ],
                                ),

                                if (cleanDomain != null) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.surface.withValues(
                                        alpha: palette.isDark ? 0.55 : 0.78,
                                      ),
                                      borderRadius: AppRadius.borderSm,
                                      border: Border.all(
                                        color: bannerBorder,
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: PixelIcon(
                                            'link',
                                            size: 14,
                                            color: bannerAccent,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                isTaglish
                                                    ? 'Naka-attach sa report'
                                                    : 'Attached to incident report',
                                                style: AppTypography.meta
                                                    .copyWith(
                                                  fontSize: 11.5,
                                                  color: palette.muted,
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                cleanDomain,
                                                style: AppTypography.monoSmall
                                                    .copyWith(
                                                  color: palette.ink,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 16),

                                // Live Segmented Progress Bar
                                _RescueProgressBar(
                                  completedCount: completedCount,
                                  totalSteps: totalSteps,
                                  completedAll: completedAll,
                                  trackAccent: bannerAccent,
                                  isTaglish: isTaglish,
                                  disableAnimations: disableAnimations,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // 3. Interactive Checkable Action Checklist
                        StaggeredBlurReveal(
                          index: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Text(
                                      isTaglish
                                          ? 'Gawin nang sunod-sunod'
                                          : 'Do these steps in order',
                                      style: AppTypography.h2.copyWith(
                                        color: palette.ink,
                                      ),
                                    ),
                                  ),
                                  if (completedCount > 0) ...[
                                    const SizedBox(width: 8),
                                    SpringButton(
                                      onPressed: () =>
                                          _resetCurrentScenario(scenario),
                                      haptic: haptics,
                                      borderRadius: AppRadius.borderPill,
                                      semanticLabel: isTaglish
                                          ? 'Ulitin ang checklist'
                                          : 'Reset checklist',
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 44,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              PixelIcon(
                                                'refresh-cw',
                                                size: 14,
                                                color: palette.muted,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                isTaglish ? 'Ulitin' : 'Reset',
                                                style: AppTypography.meta
                                                    .copyWith(
                                                  color: palette.muted,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              SurfaceCard(
                                padding: EdgeInsets.zero,
                                radius: AppRadius.lg,
                                child: ClipRRect(
                                  borderRadius: AppRadius.borderLg,
                                  child: Column(
                                    children: [
                                      for (var i = 0; i < steps.length; i++) ...[
                                        if (i > 0)
                                          Divider(
                                            height: 1,
                                            indent: 60,
                                            color: palette.line,
                                          ),
                                        _ChecklistStepRow(
                                          stepNumber: i + 1,
                                          text: steps[i],
                                          checked: completedSet.contains(i),
                                          isTaglish: isTaglish,
                                          onBrandInk: onBrandInk,
                                          disableAnimations: disableAnimations,
                                          onTap: () => _toggleStep(
                                            scenario,
                                            i,
                                            totalSteps,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Calm green reassurance pill when all steps are checked
                        _buildReassuranceBanner(
                          palette: palette,
                          completedAll: completedAll,
                          isTaglish: isTaglish,
                          disableAnimations: disableAnimations,
                        ),
                        const SizedBox(height: 20),

                        // 4. One-Tap Action Tools Card
                        StaggeredBlurReveal(
                          index: 3,
                          child: SurfaceCard(
                            padding: const EdgeInsets.all(18),
                            radius: AppRadius.lg,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  (isTaglish
                                          ? 'MABILIS NA TULONG'
                                          : 'ONE-TAP ACTION TOOLS')
                                      .toUpperCase(),
                                  style: AppTypography.eyebrow.copyWith(
                                    color: palette.muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isTaglish
                                      ? 'Direktang hotline at nakahandang cybercrime report para mabilis ma-aksyunan.'
                                      : 'Call the official hotline directly or copy a ready-to-file incident report.',
                                  style: AppTypography.bodyMuted.copyWith(
                                    fontSize: 14,
                                    color: palette.muted,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                PrimaryButton(
                                  label: scenario.quickDialLabel,
                                  leadingIcon: 'phone-call',
                                  backgroundColor: palette.riskHigh,
                                  foregroundColor: onDangerInk,
                                  onPressed: () =>
                                      _handleQuickDial(scenario, isTaglish),
                                ),
                                const SizedBox(height: 10),
                                SecondaryButton(
                                  label: isTaglish
                                      ? 'Kopyahin ang Report Template'
                                      : 'Copy CICC / PNP-ACG Report Template',
                                  leadingIcon: 'clipboard-copy',
                                  onPressed: () => _handleCopyReportTemplate(
                                    scenario,
                                    isTaglish,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: PixelIcon(
                                        'wifi-off',
                                        size: 14,
                                        color: palette.muted,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        isTaglish
                                            ? '100% offline — walang call permission at walang umaalis na data sa phone mo.'
                                            : '100% offline — zero call permissions; opens your phone dialer safely.',
                                        style: AppTypography.meta.copyWith(
                                          fontSize: 12.5,
                                          color: palette.muted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReassuranceBanner({
    required AppPalette palette,
    required bool completedAll,
    required bool isTaglish,
    required bool disableAnimations,
  }) {
    final content = completedAll
        ? Padding(
            key: const ValueKey('rescue-reassurance-visible'),
            padding: const EdgeInsets.only(top: 14),
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: palette.riskLowTint,
                  borderRadius: AppRadius.borderLg,
                  border: Border.all(
                    color: palette.riskLowBorder,
                    width: palette.cardBorderWidth,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: PixelIcon(
                        'shield-check',
                        size: 19,
                        color: palette.riskLow,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isTaglish
                            ? 'Ayos! Bantayan pa rin ang account mo sa susunod na 24 oras.'
                            : 'Great job staying calm — monitor your account closely.',
                        style: AppTypography.label.copyWith(
                          color: palette.ink,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : const SizedBox.shrink(key: ValueKey('rescue-reassurance-hidden'));

    if (disableAnimations) {
      return content;
    }

    return AnimatedSize(
      duration: AppDurations.nav,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: AppDurations.nav,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: content,
      ),
    );
  }

  Widget _buildTopBar({
    required BuildContext context,
    required AppPalette palette,
    required bool isTaglish,
    required bool haptics,
    required bool compactHeader,
  }) {
    final backLabel = isTaglish ? 'Bumalik' : 'Back';
    final titleLabel = isTaglish ? 'Agarang Tulong' : 'Emergency Rescue';

    final backButton = Align(
      alignment: Alignment.centerLeft,
      child: SpringButton(
        onPressed: () => Navigator.of(context).maybePop(),
        haptic: haptics,
        borderRadius: AppRadius.borderPill,
        semanticLabel: backLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixelIcon(
                  'arrow-right',
                  size: 18,
                  color: palette.ink,
                  flipX: true,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    backLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 14.5,
                      color: palette.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final titleWidget = Text(
      titleLabel,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTypography.title.copyWith(
        fontSize: 17,
        color: palette.ink,
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: compactHeader
              ? Row(
                  children: [
                    Flexible(flex: 2, child: backButton),
                    const SizedBox(width: 6),
                    Expanded(flex: 3, child: titleWidget),
                  ],
                )
              : Row(
                  children: [
                    Expanded(flex: 3, child: backButton),
                    Expanded(flex: 5, child: titleWidget),
                    const Expanded(flex: 3, child: SizedBox.shrink()),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ScenarioSelectorPills extends StatelessWidget {
  const _ScenarioSelectorPills({
    required this.scenarios,
    required this.selectedId,
    required this.completedByScenario,
    required this.isTaglish,
    required this.haptics,
    required this.labelBuilder,
    required this.onSelect,
  });

  final List<RescueScenario> scenarios;
  final String selectedId;
  final Map<String, Set<int>> completedByScenario;
  final bool isTaglish;
  final bool haptics;
  final String Function(RescueScenario) labelBuilder;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: scenarios.map((scenario) {
        final isSelected = scenario.id == selectedId;
        final steps = isTaglish ? scenario.stepsTaglish : scenario.stepsEn;
        final doneCount = (completedByScenario[scenario.id] ?? const <int>{})
            .where((i) => i < steps.length)
            .length;
        final isDone = steps.isNotEmpty && doneCount >= steps.length;

        final Color fill = isSelected ? palette.ctaFill : palette.surface;
        final Color fg = isSelected ? palette.ctaInk : palette.ink;
        final Color iconColor = isSelected
            ? palette.ctaInk
            : (isDone ? palette.brand : palette.muted);
        final Color borderColor = isSelected
            ? palette.ctaFill
            : (palette.showDefaultCardBorder
                ? palette.lineStrong
                : palette.line);

        return Semantics(
          selected: isSelected,
          button: true,
          label: isTaglish ? scenario.titleTaglish : scenario.titleEn,
          child: SpringButton(
            onPressed: () => onSelect(scenario.id),
            haptic: haptics,
            borderRadius: AppRadius.borderPill,
            child: AnimatedContainer(
              duration: AppDurations.selection,
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: AppRadius.borderPill,
                border: Border.all(
                  color: borderColor,
                  width: palette.cardBorderWidth,
                ),
                boxShadow: isSelected ? const [] : palette.cardShadows,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PixelIcon(
                    isDone ? 'check-circle' : scenario.iconName,
                    size: 16,
                    color: iconColor,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      labelBuilder(scenario),
                      style: AppTypography.label.copyWith(
                        fontSize: 13.5,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _RescueProgressBar extends StatelessWidget {
  const _RescueProgressBar({
    required this.completedCount,
    required this.totalSteps,
    required this.completedAll,
    required this.trackAccent,
    required this.isTaglish,
    required this.disableAnimations,
  });

  final int completedCount;
  final int totalSteps;
  final bool completedAll;
  final Color trackAccent;
  final bool isTaglish;
  final bool disableAnimations;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final progressLabel = isTaglish
        ? '$completedCount sa $totalSteps hakbang tapos na'
        : '$completedCount of $totalSteps steps done';

    return Semantics(
      label: progressLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  progressLabel,
                  style: AppTypography.label.copyWith(
                    fontSize: 13.5,
                    color: completedAll ? palette.brand : palette.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$completedCount/$totalSteps',
                style: AppTypography.monoSmall.copyWith(
                  color: completedAll ? palette.brand : trackAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: List.generate(totalSteps, (index) {
              final isFilled = index < completedCount;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index < totalSteps - 1 ? 6 : 0,
                  ),
                  child: AnimatedContainer(
                    duration: disableAnimations
                        ? Duration.zero
                        : AppDurations.selection,
                    curve: Curves.easeOutCubic,
                    height: 7,
                    decoration: BoxDecoration(
                      color: isFilled
                          ? palette.brand
                          : trackAccent.withValues(alpha: 0.2),
                      borderRadius: AppRadius.borderPill,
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

class _ChecklistStepRow extends StatelessWidget {
  const _ChecklistStepRow({
    required this.stepNumber,
    required this.text,
    required this.checked,
    required this.isTaglish,
    required this.onBrandInk,
    required this.disableAnimations,
    required this.onTap,
  });

  final int stepNumber;
  final String text;
  final bool checked;
  final bool isTaglish;
  final Color onBrandInk;
  final bool disableAnimations;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final animDuration =
        disableAnimations ? Duration.zero : AppDurations.selection;

    return Semantics(
      checked: checked,
      button: true,
      label: isTaglish ? 'Hakbang $stepNumber: $text' : 'Step $stepNumber: $text',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          focusColor: palette.brandTint,
          child: AnimatedContainer(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 56),
            color: checked
                ? palette.brandTint.withValues(
                    alpha: palette.isDark ? 0.34 : 0.45,
                  )
                : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: animDuration,
                  curve: Curves.easeOutCubic,
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: checked ? palette.brand : palette.tint,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: checked ? palette.brand : palette.lineStrong,
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: AnimatedSwitcher(
                    duration: animDuration,
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: checked
                        ? PixelIcon(
                            'check',
                            key: const ValueKey('checked'),
                            size: 15,
                            color: onBrandInk,
                          )
                        : Text(
                            '$stepNumber',
                            key: ValueKey('step-$stepNumber'),
                            textScaler: MediaQuery.textScalerOf(context).clamp(
                              minScaleFactor: 1.0,
                              maxScaleFactor: 1.3,
                            ),
                            style: AppTypography.monoSmall.copyWith(
                              color: palette.inkSoft,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: AnimatedOpacity(
                      duration: animDuration,
                      opacity: checked ? 0.56 : 1.0,
                      child: Text(
                        text,
                        style: AppTypography.bodySoft.copyWith(
                          color: checked ? palette.muted : palette.ink,
                          decoration: checked
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          decorationColor: palette.muted,
                        ),
                      ),
                    ),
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
