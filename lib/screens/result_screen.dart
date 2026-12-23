// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/card/warning_card_renderer.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/rules/link_xray.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/big_text_toggle_pill.dart';
import '../widgets/link_xray_card.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/segmented_risk_meter.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import '../widgets/warning_card_preview.dart';

/// Clean modern Verdict Screen with semantic hero card, reactive Bantay mascot,
/// 10-segment risk meter, live sender-impersonation toggle, red flags,
/// numbered steps, and zero-PII Family GC Warning Card sharing.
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
  });

  final AnalysisResult initialResult;
  final AppSettings settings;
  final VoidCallback onToggleBigText;
  final Future<AnalysisResult> Function(
    AnalysisResult current,
    bool impersonationConfirmed,
  ) onToggleImpersonation;
  final WarningCardRenderer warningCardRenderer;
  final AndroidBridge androidBridge;
  final VoidCallback onCheckAnother;
  final void Function({String? scenarioId, String? suspiciousDomain})?
      onOpenEmergencyRescue;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late AnalysisResult _result;
  bool _textExpanded = false;
  bool _isSharing = false;
  bool _isReanalyzing = false;
  String? _copiedQuickReplyKey;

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
      _copiedQuickReplyKey = null;
    }
  }

  BantayMood get _bantayMood => switch (_result.riskLevel) {
        RiskLevel.high => BantayMood.danger,
        RiskLevel.medium => BantayMood.caution,
        RiskLevel.low => BantayMood.calm,
      };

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
        _copiedQuickReplyKey = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isReanalyzing = false);
    }
  }

  Future<void> _handleShareWarningCard(AppStrings strings) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final payload = WarningCardPayload.fromResult(_result);
      final bytes = await widget.warningCardRenderer.renderPng(payload);
      if (bytes.isEmpty) {
        if (!mounted) return;
        _showSnackBar(
          strings.isTaglish
              ? 'Hindi makapag-share sa device na ito. Subukan sa Android phone.'
              : 'Sharing is unavailable on this device. Try on an Android phone.',
        );
        return;
      }

      final caption =
          '${payload.headline} — ${payload.primaryWarning} (Checked with Salag)';
      final shared = await widget.androidBridge.shareWarningCardPng(
        pngBytes: bytes,
        captionText: caption,
      );
      if (!mounted) return;
      if (!shared) {
        _showSnackBar(
          strings.isTaglish
              ? 'Hindi nabuksan ang Share sheet sa device na ito.'
              : 'Could not open the share sheet on this device.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showSnackBar(
        strings.isTaglish
            ? 'Nagkaproblema habang ginagawa ang Warning Card. Subukan ulit.'
            : 'Something went wrong creating the warning card. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _recommendedRescueScenarioId() {
    final ruleIds = _result.flags.map((f) => f.ruleId).toSet();
    if (ruleIds.contains('otp_request')) return 'shared_otp';
    final hasLinkFlag = _result.detectedUrls.isNotEmpty ||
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

  String _buildFamilyGcAlertText(
    WarningCardPayload payload,
    AppStrings strings,
  ) {
    final bullets =
        payload.redFlagBullets.take(3).map((b) => '• $b').join('\n');
    if (strings.isTaglish) {
      return 'PAALALA SA PAMILYA (Salag):\n'
          'May kumakalat na kahina-hinalang text (${payload.riskBadgeLabel}).\n'
          '$bullets\n'
          '${payload.primaryWarning}\n'
          'I-verify muna sa official app o hotline bago mag-click o magpadala ng pera.';
    }
    return 'FAMILY SAFETY ALERT (Salag):\n'
        'Watch out for a suspicious text going around (${strings.riskTitle(payload.riskLevel)}).\n'
        '$bullets\n'
        'Do not tap links, share OTPs, or send money without verifying directly on the official app or calling first.';
  }

  String _buildVerifyIdentityReply(AppStrings strings) {
    if (strings.isTaglish) {
      return 'Bago ako magpadala — ano yung secret family question natin? Tawagan mo muna ako sa lumang number mo para sigurado akong ikaw talaga.';
    }
    return "Before I send anything — what's our secret family question / call me on your old number first.";
  }

  Future<void> _copyQuickReply({
    required String key,
    required String text,
    required String toastMessage,
  }) async {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedQuickReplyKey = key);
    _showSnackBar(toastMessage);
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
    final warningPayload = WarningCardPayload.fromResult(_result);
    final isTruncated = _result.originalText.trim().length > 120;
    final onBrandInk =
        appPalette.isDark ? appPalette.canvas : appPalette.surface;
    final steps = _effectiveActionSteps(strings);

    return Scaffold(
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
                            padding: const EdgeInsets.symmetric(horizontal: 96),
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
                        // 1. Modern Verdict Hero Card
                        StaggeredBlurReveal(
                          index: 0,
                          child: SurfaceCard(
                            color: riskPalette.tint,
                            noBorder: !appPalette.showDefaultCardBorder,
                            borderColor: appPalette.showDefaultCardBorder
                                ? riskPalette.border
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
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              PixelIcon(
                                                riskPalette.iconName,
                                                size: 15,
                                                color: riskPalette.accent,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  strings.riskEyebrow(
                                                    _result.riskLevel,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTypography.eyebrow
                                                      .copyWith(
                                                    color: riskPalette.accent,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            strings.riskTitle(_result.riskLevel),
                                            style: AppTypography.h1.copyWith(
                                              color: appPalette.ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (widget.settings.showMascot) ...[
                                      const SizedBox(width: 12),
                                      BantayMascot(
                                        mood: _bantayMood,
                                        size: 80,
                                        interactive: true,
                                        hapticsEnabled: haptics,
                                        semanticLabel: strings.riskTitle(
                                          _result.riskLevel,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 16),
                                SegmentedRiskMeter(
                                  score: _result.score,
                                  riskLevel: _result.riskLevel,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  strings.riskSummary(_result.riskLevel),
                                  style: AppTypography.bodySoft.copyWith(
                                    color: appPalette.ink,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: PixelIcon(
                                        'info',
                                        size: 15,
                                        color: riskPalette.accent,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        strings.secondOpinionNotice,
                                        style: AppTypography.meta.copyWith(
                                          fontSize: 12.5,
                                          color: appPalette.inkSoft,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 2. Checked Message Card + Live Suspicious Sender Toggle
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
                                      child: Text(
                                        strings.checkedTextLabel.toUpperCase(),
                                        style: AppTypography.eyebrow.copyWith(
                                          color: appPalette.muted,
                                        ),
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
                                            color: appPalette.brandDark,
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
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _textExpanded
                                              ? _result.originalText.trim()
                                              : _result.previewSnippet,
                                          style:
                                              AppTypography.bodySoft.copyWith(
                                            fontSize: 14.5,
                                            color: appPalette.ink,
                                          ),
                                        ),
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
                                            style: AppTypography.label.copyWith(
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
                                  toggled: _result.senderImpersonationConfirmed,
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
                                                    strings.spoofedSenderTitle,
                                                    style: AppTypography.label
                                                        .copyWith(
                                                      color: appPalette.ink,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    strings
                                                        .spoofedSenderSubtitle,
                                                    style: AppTypography.meta
                                                        .copyWith(
                                                      fontSize: 12.5,
                                                      color: appPalette.muted,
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

                        // 2c. Inline Panic Rescue Banner (High / Medium risk)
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
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  strings.redFlagsHeading,
                                  style: AppTypography.h2.copyWith(
                                    color: appPalette.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _result.flags.isEmpty
                                      ? appPalette.brandTint
                                      : riskPalette.tint,
                                  borderRadius: AppRadius.borderPill,
                                ),
                                child: Text(
                                  '${_result.flags.length}',
                                  style: AppTypography.monoSmall.copyWith(
                                    color: _result.flags.isEmpty
                                        ? appPalette.brand
                                        : riskPalette.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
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
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: appPalette.brandTint,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: PixelIcon(
                                      'shield-check',
                                      size: 20,
                                      color: appPalette.brand,
                                    ),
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
                                          style:
                                              AppTypography.bodySoft.copyWith(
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

                        // 4. What To Do Next (clean single SurfaceCard)
                        StaggeredBlurReveal(
                          index: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                strings.whatToDoHeading,
                                style: AppTypography.h2.copyWith(
                                  color: appPalette.ink,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SurfaceCard(
                                padding: EdgeInsets.zero,
                                radius: AppRadius.lg,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < steps.length; i++) ...[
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
                                                  color: onBrandInk,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 1,
                                                ),
                                                child: Text(
                                                  steps[i],
                                                  style: AppTypography.bodySoft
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

                        // 4b. 1-Tap Smart Reply Strip
                        StaggeredBlurReveal(
                          index: 5,
                          child: _QuickRepliesCard(
                            isTaglish: strings.isTaglish,
                            hapticsEnabled: haptics,
                            showVerifyIdentity:
                                _result.riskLevel != RiskLevel.low ||
                                    _result.flags.any(
                                      (f) => f.ruleId == 'new_number_money',
                                    ),
                            copiedKey: _copiedQuickReplyKey,
                            onCopyFamilyAlert: () => _copyQuickReply(
                              key: 'family_alert',
                              text: _buildFamilyGcAlertText(
                                warningPayload,
                                strings,
                              ),
                              toastMessage: strings.isTaglish
                                  ? 'Nakopya ang Family GC alert — i-paste sa Messenger o Viber.'
                                  : 'Copied Family GC alert — ready to paste in Messenger or Viber.',
                            ),
                            onCopyVerifyReply: () => _copyQuickReply(
                              key: 'verify_identity',
                              text: _buildVerifyIdentityReply(strings),
                              toastMessage: strings.isTaglish
                                  ? 'Nakopya ang "Verify Identity" reply.'
                                  : 'Copied "Verify Identity" reply.',
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),

                        // 5. Warn Your Family GC (Zero-PII Warning Card Loop)
                        StaggeredBlurReveal(
                          index: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                strings.shareCardHeading,
                                style: AppTypography.h2.copyWith(
                                  color: appPalette.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                strings.shareCardSub,
                                style: AppTypography.meta.copyWith(
                                  color: appPalette.muted,
                                ),
                              ),
                              const SizedBox(height: 14),
                              WarningCardPreview(payload: warningPayload),
                              const SizedBox(height: 16),
                              PrimaryButton(
                                label: _isSharing
                                    ? strings.sharingCardButton
                                    : strings.shareCardButton,
                                leadingIcon: 'share-2',
                                minHeight: 54,
                                isLoading: _isSharing,
                                onPressed: () =>
                                    _handleShareWarningCard(strings),
                              ),
                              const SizedBox(height: 10),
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
    );
  }
}

class _RedFlagCard extends StatelessWidget {
  const _RedFlagCard({
    required this.flag,
    required this.isTaglish,
  });

  final TriggeredFlag flag;
  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (accent, tint) = flag.weight >= 35
        ? (palette.riskHigh, palette.riskHighTint)
        : flag.weight >= 20
            ? (palette.riskMedium, palette.riskMediumTint)
            : (palette.brand, palette.brandTint);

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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: AppRadius.borderSm,
                ),
                alignment: Alignment.center,
                child: PixelIcon(flag.iconName, size: 19, color: accent),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: AppRadius.borderPill,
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
      color: palette.riskHighTint,
      noBorder: !palette.showDefaultCardBorder,
      borderColor:
          palette.showDefaultCardBorder ? palette.riskHighBorder : null,
      shadows: const [],
      radius: AppRadius.lg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.surface,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  'shield-alert',
                  size: 18,
                  color: palette.riskHigh,
                ),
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
                        fontSize: 15.5,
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
                        color: palette.inkSoft,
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
            semanticLabel:
                isTaglish ? 'Buksan ang Rescue Kit' : 'Open Rescue Kit',
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: palette.riskHigh,
                borderRadius: AppRadius.borderMd,
              ),
              alignment: Alignment.center,
              child: Text(
                isTaglish ? 'Buksan ang Rescue Kit →' : 'Open Rescue Kit →',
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

class _QuickRepliesCard extends StatelessWidget {
  const _QuickRepliesCard({
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.showVerifyIdentity,
    required this.copiedKey,
    required this.onCopyFamilyAlert,
    required this.onCopyVerifyReply,
  });

  final bool isTaglish;
  final bool hapticsEnabled;
  final bool showVerifyIdentity;
  final String? copiedKey;
  final VoidCallback onCopyFamilyAlert;
  final VoidCallback onCopyVerifyReply;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PixelIcon('message-square', size: 14, color: palette.brand),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isTaglish ? 'Mabilisang Reply' : 'Quick Replies',
                  style: AppTypography.eyebrow.copyWith(
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isTaglish
                ? 'Isang tap para kopyahin at i-paste sa Messenger o Viber.'
                : 'Copy a ready-to-paste warning for Messenger or Viber.',
            style: AppTypography.meta.copyWith(
              fontSize: 12.5,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _QuickReplyPill(
                iconName:
                    copiedKey == 'family_alert' ? 'check' : 'clipboard-copy',
                label: isTaglish
                    ? 'Kopyahin: Family GC Alert'
                    : 'Copy Family GC Alert',
                primaryTint: true,
                copied: copiedKey == 'family_alert',
                hapticsEnabled: hapticsEnabled,
                onTap: onCopyFamilyAlert,
              ),
              if (showVerifyIdentity)
                _QuickReplyPill(
                  iconName: copiedKey == 'verify_identity'
                      ? 'check'
                      : 'clipboard-copy',
                  label: isTaglish
                      ? 'Kopyahin: "Verify Identity" Reply'
                      : 'Copy "Verify Identity" Reply',
                  primaryTint: false,
                  copied: copiedKey == 'verify_identity',
                  hapticsEnabled: hapticsEnabled,
                  onTap: onCopyVerifyReply,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickReplyPill extends StatelessWidget {
  const _QuickReplyPill({
    required this.iconName,
    required this.label,
    required this.primaryTint,
    required this.copied,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final String label;
  final bool primaryTint;
  final bool copied;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bg = (primaryTint || copied) ? palette.brandTint : palette.tint;
    final fg = (primaryTint || copied) ? palette.brandDark : palette.ink;

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadius.borderPill,
          border: palette.showDefaultCardBorder
              ? Border.all(
                  color: primaryTint ? palette.brandBorder : palette.lineStrong,
                  width: palette.cardBorderWidth,
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(iconName, size: 14, color: fg),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
