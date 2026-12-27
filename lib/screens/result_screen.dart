// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/card/warning_card_renderer.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/link_xray.dart';
import '../theme/app_tokens.dart';
import '../widgets/big_text_toggle_pill.dart';
import '../widgets/link_xray_card.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/segmented_risk_meter.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

/// Flagship Verdict Screen featuring a bold two-tone [GuardiaVerdictHeader]
/// card joined seamlessly to clean white/surface guidance, inline suspicious
/// phrase & URL highlighting, Link X-Ray, red flags, and numbered action steps.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.initialResult,
    required this.settings,
    required this.onToggleBigText,
    required this.onToggleImpersonation,
    required this.warningCardRenderer,
    required this.androidBridge,
    required this.onCheckAnother,
    this.onOpenEmergencyRescue,
    this.onAskAiToExplain,
  });

  final AnalysisResult initialResult;
  final AppSettings settings;
  final VoidCallback onToggleBigText;
  final Future<AnalysisResult> Function(
    AnalysisResult current,
    bool impersonationConfirmed,
  )
  onToggleImpersonation;
  final WarningCardRenderer warningCardRenderer;
  final AndroidBridge androidBridge;
  final VoidCallback onCheckAnother;
  final void Function({String? scenarioId, String? suspiciousDomain})?
  onOpenEmergencyRescue;
  final ValueChanged<AnalysisResult>? onAskAiToExplain;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late AnalysisResult _result;
  bool _textExpanded = false;
  bool _isReanalyzing = false;
  bool _isSharingCard = false;

  @override
  void initState() {
    super.initState();
    _result = widget.initialResult;
  }

  @override
  void didUpdateWidget(covariant ResultScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialResult.id != oldWidget.initialResult.id) {
      _result = widget.initialResult;
      _textExpanded = false;
    }
  }

  Future<void> _handleImpersonationToggle(bool confirmed) async {
    if (_isReanalyzing) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() => _isReanalyzing = true);
    try {
      final updated = await widget.onToggleImpersonation(_result, confirmed);
      if (!mounted) return;
      setState(() {
        _result = updated;
        _isReanalyzing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isReanalyzing = false);
    }
  }

  Future<void> _shareWarningCard() async {
    if (_isSharingCard) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    final isTl = widget.settings.language == AppLanguage.taglish;
    setState(() => _isSharingCard = true);
    try {
      final payload = WarningCardPayload.fromResult(_result);
      final pngBytes = await widget.warningCardRenderer.renderPng(payload);
      final caption = isTl
          ? 'Babala mula sa Guardia (Walang personal data): ${payload.primaryWarning}'
          : 'Guardia Warning Card (Zero personal data): ${payload.primaryWarning}';
      final shared = await widget.androidBridge.shareWarningCardPng(
        pngBytes: pngBytes,
        captionText: caption,
      );
      if (!mounted) return;
      if (!shared) {
        showGuardiaSnackBar(
          context,
          SnackBar(
            content: Text(
              isTl
                  ? 'Hindi mabuksan ang Android share sheet ngayon.'
                  : 'Could not open the share sheet right now.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      showGuardiaSnackBar(
        context,
        SnackBar(
          content: Text(
            isTl
                ? 'Hindi nagawa ang Warning Card. Subukan ulit.'
                : 'Could not create the Warning Card. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSharingCard = false);
      }
    }
  }

  String _recommendedRescueScenarioId() {
    final ruleIds = _result.flags.map((f) => f.ruleId).toSet();
    if (ruleIds.contains('malicious_apk_link')) return 'installed_apk';
    if (ruleIds.contains('otp_request')) return 'shared_otp';
    final hasLinkFlag =
        _result.detectedUrls.isNotEmpty ||
        ruleIds.contains('fake_domain') ||
        ruleIds.contains('shortened_link') ||
        ruleIds.contains('parcel_fee_link') ||
        ruleIds.contains('financial_link_context');
    if (hasLinkFlag) return 'clicked_link';
    return 'sent_money';
  }

  String? _firstDefangedDomain() {
    if (_result.detectedUrls.isEmpty) return null;
    final host = LinkXray.inspect(_result.detectedUrls.first).defangedHost;
    return host.isEmpty ? null : host;
  }

  List<String> _effectiveActionSteps(AppStrings strings) {
    if (_result.actionSteps.isNotEmpty) return _result.actionSteps;
    if (strings.isTaglish) {
      return const [
        'Huwag mag-click ng kahina-hinalang link at huwag ibigay ang OTP o PIN.',
        'I-verify muna sa opisyal na app o hotline bago mag-reply o magbayad.',
      ];
    }
    return const [
      'Do not tap suspicious links or share your OTP, MPIN, or password.',
      'Verify directly in the official app or hotline before replying or paying.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final appPalette = context.palette;
    final riskPalette = RiskPalette.of(_result.riskLevel, appPalette);
    final strings = AppStrings.of(widget.settings.language);
    final haptics = widget.settings.hapticsEnabled;
    final isTruncated = _result.originalText.trim().length > 120;
    final displayedMessage = _textExpanded
        ? _result.originalText.trim()
        : _result.previewSnippet;
    final highlightResult = _result.riskLevel != RiskLevel.low
        ? _MessageHighlighter.highlight(
            text: displayedMessage,
            detectedUrls: _result.detectedUrls,
            flags: _result.flags,
            palette: appPalette,
            riskPalette: riskPalette,
          )
        : null;
    final steps = _effectiveActionSteps(strings);
    final summaryFlags = _result.flags.take(3).toList(growable: false);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: appPalette.isDark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: appPalette.isDark
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: appPalette.canvas,
        body: SafeArea(
          child: Column(
            children: [
              // Clean minimal header with dead-center title (200%-font-scale safe)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 16, 6),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          IgnorePointer(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 96,
                              ),
                              child: Text(
                                strings.resultTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: AppTypography.title.copyWith(
                                  fontSize: 17,
                                  color: appPalette.ink,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            child: SpringButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              haptic: haptics,
                              borderRadius: AppRadius.borderPill,
                              semanticLabel: strings.back,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                  minWidth: 48,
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
                                        'arrow-right',
                                        size: 18,
                                        color: appPalette.ink,
                                        flipX: true,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        strings.back,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.label.copyWith(
                                          fontSize: 14.5,
                                          color: appPalette.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            child: BigTextTogglePill(
                              enabled: widget.settings.bigTextMode,
                              onPressed: widget.onToggleBigText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Scrollable Result Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Bold Two-Tone Verdict Card
                          StaggeredBlurReveal(
                            index: 0,
                            child: SurfaceCard(
                              padding: EdgeInsets.zero,
                              radius: AppRadius.xl,
                              elevated: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  GuardiaVerdictHeader(
                                    color: riskPalette.accent,
                                    eyebrow: strings.riskEyebrow(
                                      _result.riskLevel,
                                    ),
                                    title: strings.riskTitle(_result.riskLevel),
                                    scoreLabel: '${_result.score} / 100',
                                    iconName: riskPalette.iconName,
                                    topRadius: AppRadius.xl,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SegmentedRiskMeter(
                                          score: _result.score,
                                          riskLevel: _result.riskLevel,
                                        ),
                                        const SizedBox(height: 14),
                                        Text(
                                          strings.riskSummary(
                                            _result.riskLevel,
                                          ),
                                          style: AppTypography.bodySoft
                                              .copyWith(color: appPalette.ink),
                                        ),

                                        // Compact Detected Signal Summary Chips
                                        if (summaryFlags.isNotEmpty) ...[
                                          const SizedBox(height: 12),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: summaryFlags
                                                .map(
                                                  (flag) => Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 9,
                                                          vertical: 5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: riskPalette.tint,
                                                      borderRadius:
                                                          AppRadius.borderPill,
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        PixelIcon(
                                                          flag.iconName,
                                                          size: 12,
                                                          color: riskPalette
                                                              .accent,
                                                        ),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Flexible(
                                                          child: Text(
                                                            flag.title,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: AppTypography
                                                                .meta
                                                                .copyWith(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color:
                                                                      appPalette
                                                                          .ink,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                )
                                                .toList(growable: false),
                                          ),
                                        ],
                                        const SizedBox(height: 14),
                                        Divider(
                                          height: 1,
                                          color: appPalette.line,
                                        ),
                                        const SizedBox(height: 11),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 2,
                                              ),
                                              child: PixelIcon(
                                                'info',
                                                size: 14,
                                                color: appPalette.muted,
                                              ),
                                            ),
                                            const SizedBox(width: 7),
                                            Expanded(
                                              child: Text(
                                                strings.secondOpinionNotice,
                                                style: AppTypography.meta
                                                    .copyWith(
                                                      fontSize: 12.5,
                                                      color: appPalette.muted,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // 2. Checked Message Card with Inline Suspicious Phrase & URL Highlighter
                          StaggeredBlurReveal(
                            index: 1,
                            child: SurfaceCard(
                              padding: const EdgeInsets.all(18),
                              radius: AppRadius.lg,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: EditorialSectionHeader(
                                          title: strings.checkedTextLabel,
                                          leadingIcon: 'message-square',
                                        ),
                                      ),
                                      if (_result.source == 'share')
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: appPalette.brandTint,
                                            borderRadius: AppRadius.borderPill,
                                          ),
                                          child: Text(
                                            strings.fromShareChip,
                                            style: AppTypography.meta.copyWith(
                                              fontSize: 12,
                                              color: appPalette.isDark
                                                  ? appPalette.brandLight
                                                  : appPalette.brandDark,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  InkWell(
                                    onTap: isTruncated
                                        ? () => setState(
                                            () =>
                                                _textExpanded = !_textExpanded,
                                          )
                                        : null,
                                    borderRadius: AppRadius.borderMd,
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: appPalette.canvas,
                                        borderRadius: AppRadius.borderMd,
                                        border: appPalette.showDefaultCardBorder
                                            ? Border.all(
                                                color: appPalette.line,
                                                width:
                                                    appPalette.cardBorderWidth,
                                              )
                                            : null,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (highlightResult != null &&
                                              highlightResult.hasHighlights)
                                            Text.rich(highlightResult.span)
                                          else
                                            Text(
                                              displayedMessage,
                                              style: AppTypography.bodySoft
                                                  .copyWith(
                                                    fontSize: 14.5,
                                                    color: appPalette.ink,
                                                  ),
                                            ),
                                          if (highlightResult != null &&
                                              highlightResult
                                                  .hasHighlights) ...[
                                            const SizedBox(height: 10),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration: BoxDecoration(
                                                    color: riskPalette.accent,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          3,
                                                        ),
                                                  ),
                                                ),
                                                const SizedBox(width: 7),
                                                Expanded(
                                                  child: Text(
                                                    strings.isTaglish
                                                        ? 'Ang mga naka-highlight ay nag-trigger ng offline red flags.'
                                                        : 'Highlighted terms triggered offline red flags.',
                                                    style: AppTypography.meta
                                                        .copyWith(
                                                          fontSize: 11.5,
                                                          color:
                                                              appPalette.muted,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                          if (isTruncated) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              _textExpanded
                                                  ? (strings.isTaglish
                                                        ? 'Itago ang buong text'
                                                        : 'Show less')
                                                  : (strings.isTaglish
                                                        ? 'Basahin ang buong text'
                                                        : 'Read full message'),
                                              style: AppTypography.label
                                                  .copyWith(
                                                    fontSize: 13,
                                                    color: appPalette.brand,
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),

                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 14),
                                    child: Divider(),
                                  ),

                                  // Compact inline Suspicious Sender toggle
                                  Semantics(
                                    toggled:
                                        _result.senderImpersonationConfirmed,
                                    label: strings.spoofedSenderTitle,
                                    child: Material(
                                      color: Colors.transparent,
                                      borderRadius: AppRadius.borderMd,
                                      child: InkWell(
                                        borderRadius: AppRadius.borderMd,
                                        onTap: () => _handleImpersonationToggle(
                                          !_result.senderImpersonationConfirmed,
                                        ),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            minHeight: 48,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      strings
                                                          .spoofedSenderTitle,
                                                      style: AppTypography.label
                                                          .copyWith(
                                                            color:
                                                                appPalette.ink,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      strings
                                                          .spoofedSenderSubtitle,
                                                      style: AppTypography.meta
                                                          .copyWith(
                                                            fontSize: 12.5,
                                                            color: appPalette
                                                                .muted,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              ExcludeSemantics(
                                                child: Switch.adaptive(
                                                  value: _result
                                                      .senderImpersonationConfirmed,
                                                  onChanged:
                                                      _handleImpersonationToggle,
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
                          ),

                          // 2b. Link X-Ray Card
                          if (_result.detectedUrls.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            StaggeredBlurReveal(
                              index: 2,
                              child: LinkXrayCard(
                                urls: _result.detectedUrls,
                                settings: widget.settings,
                                androidBridge: widget.androidBridge,
                              ),
                            ),
                          ],

                          // 2c. Contextual Emergency Panic Rescue Card (Medium / High risk)
                          if (_result.riskLevel != RiskLevel.low &&
                              widget.onOpenEmergencyRescue != null) ...[
                            const SizedBox(height: 14),
                            StaggeredBlurReveal(
                              index: 2,
                              child: _InlinePanicRescueBanner(
                                isTaglish: strings.isTaglish,
                                hapticsEnabled: haptics,
                                onOpenRescue: () {
                                  widget.onOpenEmergencyRescue!(
                                    scenarioId: _recommendedRescueScenarioId(),
                                    suspiciousDomain: _firstDefangedDomain(),
                                  );
                                },
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),

                          // 3. Red Flags Found
                          StaggeredBlurReveal(
                            index: 2,
                            child: EditorialSectionHeader(
                              title: strings.redFlagsHeading,
                              count: _result.flags.length,
                              leadingIcon: _result.flags.isEmpty
                                  ? 'shield-check'
                                  : 'shield-alert',
                            ),
                          ),
                          const SizedBox(height: 12),

                          if (_result.flags.isEmpty)
                            StaggeredBlurReveal(
                              index: 3,
                              child: SurfaceCard(
                                padding: const EdgeInsets.all(18),
                                radius: AppRadius.lg,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const TintedIconBadge(
                                      iconName: 'shield-check',
                                      size: 42,
                                      iconSize: 20,
                                      circular: true,
                                      tone: GuardiaTone.success,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            strings.noFlagsTitle,
                                            style: AppTypography.title.copyWith(
                                              color: appPalette.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            strings.noFlagsBody,
                                            style: AppTypography.bodySoft
                                                .copyWith(
                                                  color: appPalette.inkSoft,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            ...List.generate(_result.flags.length, (i) {
                              final flag = _result.flags[i];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: StaggeredBlurReveal(
                                  index: 3 + i,
                                  maxStaggerIndex: 6,
                                  child: _RedFlagCard(
                                    flag: flag,
                                    isTaglish: strings.isTaglish,
                                  ),
                                ),
                              );
                            }),

                          const SizedBox(height: 16),

                          // 4. What To Do Next (clean numbered list card)
                          StaggeredBlurReveal(
                            index: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                EditorialSectionHeader(
                                  title: strings.whatToDoHeading,
                                  count: steps.length,
                                  leadingIcon: 'list-checks',
                                ),
                                const SizedBox(height: 12),
                                SurfaceCard(
                                  padding: EdgeInsets.zero,
                                  radius: AppRadius.lg,
                                  child: Column(
                                    children: [
                                      for (
                                        var i = 0;
                                        i < steps.length;
                                        i++
                                      ) ...[
                                        if (i > 0)
                                          Divider(
                                            height: 1,
                                            indent: 56,
                                            color: appPalette.line,
                                          ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 14,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 26,
                                                height: 26,
                                                decoration: BoxDecoration(
                                                  color: appPalette.brand,
                                                  shape: BoxShape.circle,
                                                ),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  '${i + 1}',
                                                  style: AppTypography.monoSmall
                                                      .copyWith(
                                                        color:
                                                            appPalette.onBrand,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 1,
                                                      ),
                                                  child: Text(
                                                    steps[i],
                                                    style: AppTypography
                                                        .bodySoft
                                                        .copyWith(
                                                          color: appPalette.ink,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),

                          // 5. Next Actions
                          StaggeredBlurReveal(
                            index: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.onAskAiToExplain != null) ...[
                                  PrimaryButton(
                                    label: strings.isTaglish
                                        ? 'Ipa-explain sa Guardia AI'
                                        : 'Ask Guardia AI to Explain',
                                    leadingIcon: 'cpu-ai',
                                    minHeight: 54,
                                    onPressed: () {
                                      widget.onAskAiToExplain!(_result);
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                SecondaryButton(
                                  label: _isSharingCard
                                      ? strings.sharingCardButton
                                      : strings.shareCardButton,
                                  leadingIcon: 'share-2',
                                  minHeight: 50,
                                  isLoading: _isSharingCard,
                                  onPressed: _isSharingCard
                                      ? null
                                      : _shareWarningCard,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  strings.shareCardSub,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12,
                                    color: appPalette.muted,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SecondaryButton(
                                  label: strings.checkAnotherButton,
                                  minHeight: 50,
                                  onPressed: () {
                                    widget.onCheckAnother();
                                    Navigator.of(context).maybePop();
                                  },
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
          ),
        ),
      ),
    );
  }
}

/// Pure-Dart inline phrase & URL highlighter for the Checked Message card.
class _HighlightResult {
  const _HighlightResult({required this.span, required this.hasHighlights});

  final TextSpan span;
  final bool hasHighlights;
}

class _HighlightMatch {
  const _HighlightMatch({
    required this.start,
    required this.end,
    required this.isUrl,
  });

  final int start;
  final int end;
  final bool isUrl;
}

abstract final class _MessageHighlighter {
  static final RegExp _urlPattern = RegExp(
    r'(?:https?:\/\/\S+|www\.\S+|\b[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.(?:com|ph|net|org|xyz|top|click|site|online|info|ly|me|cc|tk|ml|ga|cf|gq|live|vip|shop|app|io|co|gov\.ph|com\.ph)\b(?:\/\S*)?)',
    caseSensitive: false,
  );

  static final RegExp _triggerTokenPattern = RegExp(
    r'(?:₱\s?[\d,]+(?:\.\d+)?|\bP\s?\d[\d,]*(?:\.\d+)?|\b(?:OTP|MPIN|M-PIN|PIN|suspended|suspend|masu-suspend|verify\s+now|verify|urgent|immediately|24\s*hours?|within\s+\d+\s*(?:hours?|hrs?|mins?)|GCash|Maya|BDO|BPI|click\s+now|click|fee|redelivery|ayuda|raffle|payout|recharge|locked|blocked|bayad|pahiram)\b|\S+\.apk\b)',
    caseSensitive: false,
  );

  static _HighlightResult highlight({
    required String text,
    required List<String> detectedUrls,
    required List<TriggeredFlag> flags,
    required AppPalette palette,
    required RiskPalette riskPalette,
  }) {
    final baseStyle = AppTypography.bodySoft.copyWith(
      fontSize: 14.5,
      height: 1.52,
      color: palette.ink,
    );

    if (text.isEmpty) {
      return _HighlightResult(
        span: TextSpan(text: text, style: baseStyle),
        hasHighlights: false,
      );
    }

    final candidates = <_HighlightMatch>[];
    final lowerText = text.toLowerCase();

    void addLiteralMatches(String rawNeedle, {required bool isUrl}) {
      final needle = rawNeedle.trim();
      if (needle.length < 3 || needle.length > 80) return;
      final lowerNeedle = needle.toLowerCase();
      var offset = 0;
      while (offset < lowerText.length) {
        final idx = lowerText.indexOf(lowerNeedle, offset);
        if (idx == -1) break;
        candidates.add(
          _HighlightMatch(
            start: idx,
            end: idx + lowerNeedle.length,
            isUrl: isUrl,
          ),
        );
        offset = idx + lowerNeedle.length;
      }
    }

    // 1. Detected URLs (highest priority)
    for (final url in detectedUrls) {
      addLiteralMatches(url, isUrl: true);
    }
    for (final match in _urlPattern.allMatches(text)) {
      candidates.add(
        _HighlightMatch(start: match.start, end: match.end, isUrl: true),
      );
    }

    // 2. Exact rule matched snippets (when clean & concise)
    for (final flag in flags) {
      final snippet = flag.matchedSnippet?.trim();
      if (snippet != null && snippet.length >= 3 && snippet.length <= 56) {
        addLiteralMatches(snippet, isUrl: false);
      }
    }

    // 3. Common high-risk trigger tokens
    for (final match in _triggerTokenPattern.allMatches(text)) {
      candidates.add(
        _HighlightMatch(start: match.start, end: match.end, isUrl: false),
      );
    }

    if (candidates.isEmpty) {
      return _HighlightResult(
        span: TextSpan(text: text, style: baseStyle),
        hasHighlights: false,
      );
    }

    candidates.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      if (a.isUrl != b.isUrl) return a.isUrl ? -1 : 1;
      return (b.end - b.start).compareTo(a.end - a.start);
    });

    final accepted = <_HighlightMatch>[];
    var cursor = 0;
    for (final c in candidates) {
      if (c.start >= cursor && c.end > c.start) {
        accepted.add(c);
        cursor = c.end;
      }
    }

    if (accepted.isEmpty) {
      return _HighlightResult(
        span: TextSpan(text: text, style: baseStyle),
        hasHighlights: false,
      );
    }

    final urlStyle = baseStyle.copyWith(
      fontFamily: AppTypography.monoFamily,
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      color: palette.riskHigh,
      backgroundColor: palette.riskHighTint,
    );

    final tokenStyle = baseStyle.copyWith(
      fontWeight: FontWeight.w700,
      color: riskPalette.accent,
      backgroundColor: riskPalette.tint,
    );

    final children = <InlineSpan>[];
    var pos = 0;
    for (final m in accepted) {
      if (m.start > pos) {
        children.add(TextSpan(text: text.substring(pos, m.start)));
      }
      children.add(
        TextSpan(
          text: text.substring(m.start, m.end),
          style: m.isUrl ? urlStyle : tokenStyle,
        ),
      );
      pos = m.end;
    }
    if (pos < text.length) {
      children.add(TextSpan(text: text.substring(pos)));
    }

    return _HighlightResult(
      span: TextSpan(style: baseStyle, children: children),
      hasHighlights: true,
    );
  }
}

class _RedFlagCard extends StatelessWidget {
  const _RedFlagCard({required this.flag, required this.isTaglish});

  final TriggeredFlag flag;
  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (
      GuardiaTone tone,
      Color accent,
      Color tint,
      Color border,
    ) = flag.weight >= 35
        ? (
            GuardiaTone.danger,
            palette.riskHigh,
            palette.riskHighTint,
            palette.riskHighBorder,
          )
        : flag.weight >= 20
        ? (
            GuardiaTone.warning,
            palette.riskMedium,
            palette.riskMediumTint,
            palette.riskMediumBorder,
          )
        : (
            GuardiaTone.brand,
            palette.brand,
            palette.brandTint,
            palette.brandBorder,
          );

    final snippet = flag.matchedSnippet?.trim();

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TintedIconBadge(
                iconName: flag.iconName,
                size: 38,
                iconSize: 18,
                tone: tone,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    flag.title,
                    style: AppTypography.title.copyWith(color: palette.ink),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: AppRadius.borderPill,
                  border: palette.showDefaultCardBorder
                      ? Border.all(
                          color: border,
                          width: palette.cardBorderWidth,
                        )
                      : null,
                ),
                child: Text(
                  '+${flag.weight}',
                  style: AppTypography.monoSmall.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (snippet != null && snippet.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.canvas,
                borderRadius: AppRadius.borderSm,
              ),
              child: RichText(
                textScaler: MediaQuery.textScalerOf(context),
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: isTaglish ? 'Natagpuan: ' : 'Matched: ',
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: palette.muted,
                      ),
                    ),
                    TextSpan(
                      text: snippet,
                      style: AppTypography.mono.copyWith(
                        fontSize: 12.5,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            flag.explanation,
            style: AppTypography.bodySoft.copyWith(color: palette.inkSoft),
          ),
        ],
      ),
    );
  }
}

class _InlinePanicRescueBanner extends StatelessWidget {
  const _InlinePanicRescueBanner({
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onOpenRescue,
  });

  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onOpenRescue;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final buttonInk = palette.isDark ? palette.canvas : palette.surface;

    return SurfaceCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TintedIconBadge(
                iconName: 'shield-alert',
                size: 38,
                iconSize: 18,
                tone: GuardiaTone.danger,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTaglish
                          ? 'Na-click mo na ba o nakapagpadala?'
                          : 'Already clicked, shared OTP, or sent money?',
                      style: AppTypography.title.copyWith(
                        fontSize: 15,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isTaglish
                          ? 'May hakbang-hakbang na emergency checklist at hotline report kit.'
                          : 'Follow a step-by-step emergency checklist and hotline report kit.',
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SpringButton(
            onPressed: onOpenRescue,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderMd,
            semanticLabel: isTaglish
                ? 'Buksan ang Rescue Kit'
                : 'Open Rescue Kit',
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: palette.riskHigh,
                borderRadius: AppRadius.borderMd,
              ),
              alignment: Alignment.center,
              child: Text(
                isTaglish ? 'Buksan ang Rescue Kit' : 'Open Rescue Kit',
                textAlign: TextAlign.center,
                style: AppTypography.label.copyWith(
                  fontSize: 14,
                  color: buttonInk,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
