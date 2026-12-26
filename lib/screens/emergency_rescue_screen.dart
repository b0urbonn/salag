// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/scam_spotter_data.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';

/// 1-Tap Emergency Panic Rescue Kit for 10 PH scam emergencies (OTP/MPIN,
/// sent money, clicked link, unknown APK, AnyDesk/remote access, shared ID/KYC,
/// hacked Facebook/Messenger, OLA harassment/sextortion, wrong-send AFASA trap,
/// and drained crypto wallet).
///
/// Designed for calm, high-clarity triage: a top Official Quick-Dial Hotlines
/// grid (CICC 1326, NTC 1682, PNP-ACG, NBI Cybercrime, GCash 2882, Maya) plus
/// 10 scenario cards where each opens a focused rescue sheet with a two-tone
/// [GuardiaVerdictHeader] urgency card, live segmented step progress, checkable
/// first-aid checklist, 1-tap hotlines, and a tailored incident report card.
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

  static const List<({String label, String sublabel, String dial})>
      _urgentHotlines = [
    (label: 'CICC 1326', sublabel: '24/7 Cybercrime', dial: '1326'),
    (label: 'NTC 1682', sublabel: 'Text/Call Scams', dial: '1682'),
    (label: 'PNP-ACG', sublabel: '(02) 8414-1560', dial: '0284141560'),
    (label: 'NBI Cybercrime', sublabel: '+63 2 8523 8231', dial: '0285238231'),
    (label: 'GCash', sublabel: 'Hotline 2882', dial: '2882'),
    (label: 'Maya', sublabel: '(02) 8845-7788', dial: '0288457788'),
  ];

  late String _selectedScenarioId;
  final Map<String, Set<int>> _completedByScenario = <String, Set<int>>{};

  @override
  void initState() {
    super.initState();
    _selectedScenarioId = _resolveInitialScenarioId(widget.initialScenarioId);
    // Deep links (e.g. Result Screen "Rescue Kit") jump straight into the kit.
    if (widget.initialScenarioId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openScenarioSheet(_activeScenario);
      });
    }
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
    _sheetSetState?.call(() {});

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
    _sheetSetState?.call(() {});
  }

  Future<void> _dialDirect(String dialNumber, bool isTaglish) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final opened = await widget.androidBridge.openDialer(dialNumber);
    if (!mounted || opened) return;

    await Clipboard.setData(ClipboardData(text: dialNumber));
    if (!mounted) return;
    _showSnackBar(
      isTaglish
          ? 'Hindi mabuksan ang dialer. Nakopya ang $dialNumber.'
          : 'Could not open dialer. Copied $dialNumber to clipboard.',
    );
  }

  Future<void> _handleCopyReportTemplate(
    RescueScenario scenario,
    bool isTaglish,
  ) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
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

  StateSetter? _sheetSetState;

  /// Pops out the full rescue kit for one scenario: urgency header,
  /// checkable first-aid steps, 1-tap hotlines, and report template.
  void _openScenarioSheet(RescueScenario scenario) {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            _sheetSetState = setSheetState;
            return Container(
              decoration: BoxDecoration(
                color: palette.canvas,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: palette.line,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ..._scenarioDetailChildren(scenario),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() => _sheetSetState = null);
  }

  /// Detail sections shown inside the scenario pop-out sheet.
  List<Widget> _scenarioDetailChildren(RescueScenario scenario) {
    final palette = context.palette;
    final isTaglish = _isTaglish(widget.settings);
    final haptics = widget.settings.hapticsEnabled;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final steps = isTaglish ? scenario.stepsTaglish : scenario.stepsEn;
    final completedSet = _completedSetFor(scenario.id);
    final completedCount =
        completedSet.where((i) => i < steps.length).length;
    final totalSteps = steps.length;
    final completedAll = totalSteps > 0 && completedCount == totalSteps;

    final isMedium = _isMediumUrgency(scenario);
    final Color bannerAccent;
    final Color bannerBorder;
    final String bannerIcon;

    if (completedAll) {
      bannerAccent = palette.riskLow;
      bannerBorder = palette.riskLowBorder;
      bannerIcon = 'shield-check';
    } else if (isMedium) {
      bannerAccent = palette.riskMedium;
      bannerBorder = palette.riskMediumBorder;
      bannerIcon = 'shield-alert';
    } else {
      bannerAccent = palette.riskHigh;
      bannerBorder = palette.riskHighBorder;
      bannerIcon = 'alert-triangle';
    }

    final onBrandInk = palette.onBrand;
    final onDangerInk = palette.isDark ? palette.canvas : palette.surface;
    final cleanDomain = _cleanSuspiciousDomain;
    final reportPreview = RescueAndTrainerData.buildIncidentReportTemplate(
      scenario: scenario,
      suspiciousDomain: cleanDomain,
    );

    return [
      // Urgency hero card + live segmented progress meter
      SurfaceCard(
        padding: EdgeInsets.zero,
        radius: AppRadius.xl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GuardiaVerdictHeader(
              color: bannerAccent,
              eyebrow: isTaglish ? scenario.urgencyTaglish : scenario.urgencyEn,
              title: isTaglish ? scenario.titleTaglish : scenario.titleEn,
              iconName: bannerIcon,
              topRadius: AppRadius.xl,
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTaglish ? scenario.subtitleTaglish : scenario.subtitleEn,
                    style: AppTypography.bodySoft.copyWith(
                      fontSize: 14.5,
                      color: palette.inkSoft,
                    ),
                  ),
                  if (cleanDomain != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceMuted,
                        borderRadius: AppRadius.borderSm,
                        border: Border.all(
                          color: bannerBorder.withValues(alpha: 0.7),
                          width: 0.75,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: PixelIcon(
                              'link',
                              size: 14,
                              color: bannerAccent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTaglish
                                      ? 'Naka-attach sa report'
                                      : 'Attached to incident report',
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 11.5,
                                    color: palette.muted,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  cleanDomain,
                                  style: AppTypography.monoSmall.copyWith(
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
                  const SizedBox(height: 14),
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
          ],
        ),
      ),
      const SizedBox(height: 20),

      // Interactive checkable first-aid checklist
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EditorialSectionHeader(
            title:
                isTaglish ? 'GAWIN NANG SUNOD-SUNOD' : 'DO THESE STEPS IN ORDER',
            countLabel: '$completedCount/$totalSteps',
            leadingIcon: 'list-checks',
            actionLabel:
                completedCount > 0 ? (isTaglish ? 'Ulitin' : 'Reset') : null,
            onAction: completedCount > 0
                ? () => _resetCurrentScenario(scenario)
                : null,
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
                      Divider(height: 1, indent: 60, color: palette.line),
                    _ChecklistStepRow(
                      stepNumber: i + 1,
                      text: steps[i],
                      checked: completedSet.contains(i),
                      isTaglish: isTaglish,
                      onBrandInk: onBrandInk,
                      disableAnimations: disableAnimations,
                      onTap: () => _toggleStep(scenario, i, totalSteps),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      _buildReassuranceBanner(
        palette: palette,
        completedAll: completedAll,
        isTaglish: isTaglish,
        disableAnimations: disableAnimations,
      ),
      const SizedBox(height: 20),

      // Urgent 1-tap hotlines card
      SurfaceCard(
        padding: const EdgeInsets.all(18),
        radius: AppRadius.lg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const EditorialSectionHeader(
              title: '1-TAP EMERGENCY HOTLINES',
              leadingIcon: 'phone-call',
            ),
            const SizedBox(height: 8),
            Text(
              isTaglish
                  ? 'Direktang buksan sa phone dialer — walang call permission na kailangan.'
                  : 'Opens your phone dialer safely — zero call permissions required.',
              style: AppTypography.bodyMuted.copyWith(
                fontSize: 13.8,
                color: palette.muted,
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: scenario.quickDialLabel,
              leadingIcon: 'phone-call',
              backgroundColor: palette.riskHigh,
              foregroundColor: onDangerInk,
              onPressed: () => _dialDirect(scenario.quickDialNumber, isTaglish),
            ),
            const SizedBox(height: 12),
            _buildHotlinesGrid(
              isTaglish: isTaglish,
              haptics: haptics,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),

      // Copyable incident report card
      SurfaceCard(
        padding: const EdgeInsets.all(18),
        radius: AppRadius.lg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const EditorialSectionHeader(
              title: 'INCIDENT REPORT TEMPLATE',
              leadingIcon: 'clipboard-copy',
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: palette.surfaceMuted,
                borderRadius: AppRadius.borderMd,
                border: Border.all(color: palette.line, width: 0.75),
              ),
              child: Text(
                reportPreview,
                maxLines: 9,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.monoSmall.copyWith(
                  fontSize: 11.5,
                  height: 1.48,
                  color: palette.inkSoft,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SecondaryButton(
              label: isTaglish
                  ? 'Kopyahin ang Report'
                  : 'Copy Report Template',
              leadingIcon: 'clipboard-copy',
              onPressed: () => _handleCopyReportTemplate(scenario, isTaglish),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: PixelIcon('wifi-off', size: 14, color: palette.muted),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isTaglish
                        ? '100% offline — walang call permission at walang umaalis na data sa phone mo.'
                        : '100% offline — zero call permissions; nothing leaves your device.',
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
    ];
  }

  Widget _buildHotlinesGrid({
    required bool isTaglish,
    required bool haptics,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackButtons =
            MediaQuery.textScalerOf(context).scale(16) / 16.0 >= 1.45 ||
                constraints.maxWidth < 310;
        if (stackButtons) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _urgentHotlines.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _QuickHotlineTile(
                  label: _urgentHotlines[i].label,
                  sublabel: _urgentHotlines[i].sublabel,
                  hapticsEnabled: haptics,
                  onTap: () => _dialDirect(_urgentHotlines[i].dial, isTaglish),
                ),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < _urgentHotlines.length; i += 2) ...[
              if (i > 0) const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _QuickHotlineTile(
                      label: _urgentHotlines[i].label,
                      sublabel: _urgentHotlines[i].sublabel,
                      hapticsEnabled: haptics,
                      onTap: () =>
                          _dialDirect(_urgentHotlines[i].dial, isTaglish),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (i + 1 < _urgentHotlines.length)
                    Expanded(
                      child: _QuickHotlineTile(
                        label: _urgentHotlines[i + 1].label,
                        sublabel: _urgentHotlines[i + 1].sublabel,
                        hapticsEnabled: haptics,
                        onTap: () =>
                            _dialDirect(_urgentHotlines[i + 1].dial, isTaglish),
                      ),
                    )
                  else
                    const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTaglish = _isTaglish(widget.settings);
    final haptics = widget.settings.hapticsEnabled;
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;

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
                        // Official Quick-Dial Hotlines Grid (6 verified agencies/wallets)
                        SurfaceCard(
                          padding: const EdgeInsets.all(16),
                          radius: AppRadius.lg,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              EditorialSectionHeader(
                                title: isTaglish
                                    ? 'OPISYAL NA QUICK-DIAL HOTLINES'
                                    : 'OFFICIAL QUICK-DIAL HOTLINES',
                                countLabel: '${_urgentHotlines.length}',
                                leadingIcon: 'phone-call',
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isTaglish
                                    ? '1-tap papuntang dialer — walang call permission at 100% offline.'
                                    : '1-tap phone dialer — zero call permissions, 100% offline.',
                                style: AppTypography.meta.copyWith(
                                  fontSize: 12.5,
                                  color: palette.muted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildHotlinesGrid(
                                isTaglish: isTaglish,
                                haptics: haptics,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // 10 PH Panic Scenarios Picker
                        EditorialSectionHeader(
                          title: isTaglish
                              ? 'ANO ANG NANGYARI?'
                              : 'WHAT HAPPENED?',
                          countLabel:
                              '${RescueAndTrainerData.rescueScenarios.length}',
                          leadingIcon: 'shield-alert',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isTaglish
                              ? 'Pumili kung ano ang nangyari — bawat card ay may step-by-step checklist, 1-tap hotline, at report template.'
                              : 'Pick what happened — each card opens a step-by-step checklist, 1-tap hotlines, and a tailored report template.',
                          style: AppTypography.bodyMuted.copyWith(
                            fontSize: 13.8,
                            height: 1.45,
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (var i = 0;
                            i < RescueAndTrainerData.rescueScenarios.length;
                            i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _RescueScenarioCard(
                            scenario: RescueAndTrainerData.rescueScenarios[i],
                            steps: (isTaglish
                                    ? RescueAndTrainerData
                                        .rescueScenarios[i].stepsTaglish
                                    : RescueAndTrainerData
                                        .rescueScenarios[i].stepsEn)
                                .length,
                            completedCount: _completedSetFor(
                              RescueAndTrainerData.rescueScenarios[i].id,
                            ).length,
                            isTaglish: isTaglish,
                            hapticsEnabled: haptics,
                            onTap: () => _openScenarioSheet(
                              RescueAndTrainerData.rescueScenarios[i],
                            ),
                          ),
                        ],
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
                    width: 0.9,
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
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppRadius.borderPill,
            border: Border.all(
              color: palette.showDefaultCardBorder
                  ? palette.line
                  : palette.line.withValues(alpha: 0.8),
              width: palette.showDefaultCardBorder
                  ? palette.cardBorderWidth
                  : 0.75,
            ),
            boxShadow: palette.cardShadows,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelIcon(
                'arrow-right',
                size: 17,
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
                    fontSize: 14,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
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
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: compactHeader
              ? Row(
                  children: [
                    Flexible(flex: 2, child: backButton),
                    const SizedBox(width: 8),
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

class _QuickHotlineTile extends StatelessWidget {
  const _QuickHotlineTile({
    required this.label,
    required this.sublabel,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String label;
  final String sublabel;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderMd,
      semanticLabel: 'Call $label ($sublabel)',
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: palette.surfaceMuted,
          borderRadius: AppRadius.borderMd,
          border: Border.all(
            color: palette.line,
            width: 0.75,
          ),
        ),
        child: Row(
          children: [
            const TintedIconBadge(
              iconName: 'phone-call',
              size: 32,
              tone: GuardiaTone.brand,
              radius: 9,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 13.5,
                      color: palette.ink,
                    ),
                  ),
                  Text(
                    sublabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 11,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact scenario picker card — tap pops out the full rescue kit sheet.
class _RescueScenarioCard extends StatelessWidget {
  const _RescueScenarioCard({
    required this.scenario,
    required this.steps,
    required this.completedCount,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final RescueScenario scenario;
  final int steps;
  final int completedCount;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final completedAll = steps > 0 && completedCount >= steps;
    final tone = completedAll
        ? GuardiaTone.success
        : scenario.id == 'clicked_link'
            ? GuardiaTone.warning
            : GuardiaTone.danger;
    final title = isTaglish ? scenario.titleTaglish : scenario.titleEn;
    final subtitle = isTaglish ? scenario.subtitleTaglish : scenario.subtitleEn;
    final urgency =
        isTaglish ? scenario.urgencyTaglish : scenario.urgencyEn;

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      semanticLabel: '$title. $subtitle',
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        radius: AppRadius.lg,
        child: Row(
          children: [
            TintedIconBadge(
              iconName: scenario.iconName,
              size: 40,
              iconSize: 18,
              radius: 12,
              tone: tone,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 14.5,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: tone == GuardiaTone.success
                              ? palette.riskLowTint
                              : tone == GuardiaTone.warning
                                  ? palette.riskMediumTint
                                  : palette.riskHighTint,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Text(
                          completedAll
                              ? (isTaglish ? 'TAPOS NA' : 'DONE')
                              : urgency,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.monoSmall.copyWith(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: tone == GuardiaTone.success
                                ? palette.riskLow
                                : tone == GuardiaTone.warning
                                    ? palette.riskMedium
                                    : palette.riskHigh,
                          ),
                        ),
                      ),
                      if (!completedAll && completedCount > 0)
                        Text(
                          '$completedCount/$steps',
                          style: AppTypography.monoSmall.copyWith(
                            fontSize: 11,
                            color: palette.muted,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PixelIcon(
              completedAll ? 'check-circle' : 'chevron-right',
              size: 17,
              color: completedAll ? palette.riskLow : palette.muted,
            ),
          ],
        ),
      ),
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
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.surfaceMuted,
          borderRadius: AppRadius.borderMd,
        ),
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
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 12,
                      color: completedAll ? palette.riskLow : palette.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${totalSteps == 0 ? 0 : ((completedCount / totalSteps) * 100).round()}%',
                  style: AppTypography.monoSmall.copyWith(
                    color: completedAll ? palette.riskLow : trackAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: List.generate(totalSteps, (index) {
                final isFilled = index < completedCount;
                final isNext = index == completedCount && !completedAll;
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
                      height: 7.5,
                      decoration: BoxDecoration(
                        color: isFilled
                            ? palette.brand
                            : (isNext
                                ? trackAccent.withValues(alpha: 0.42)
                                : trackAccent.withValues(alpha: 0.16)),
                        borderRadius: AppRadius.borderPill,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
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
                    alpha: palette.isDark ? 0.32 : 0.42,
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
                    color: checked ? palette.brand : palette.surfaceMuted,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: checked ? palette.brand : palette.lineStrong,
                      width: 1.4,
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
                            '0$stepNumber',
                            key: ValueKey('step-$stepNumber'),
                            textScaler: MediaQuery.textScalerOf(context).clamp(
                              minScaleFactor: 1.0,
                              maxScaleFactor: 1.25,
                            ),
                            style: AppTypography.monoSmall.copyWith(
                              fontSize: 10.5,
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
