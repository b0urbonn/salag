// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/card/warning_card_renderer.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/big_text_toggle_pill.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/segmented_risk_meter.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import '../widgets/warning_card_preview.dart';

/// Screen 2: Analysis result with semantic risk banner, segmented meter,
/// live sender-impersonation re-check, red flags, numbered steps, and zero-PII
/// Family GC Warning Card sharing loop.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.initialResult,
    required this.bigTextMode,
    required this.onToggleBigText,
    required this.onToggleImpersonation,
    required this.warningCardRenderer,
    required this.androidBridge,
    required this.onCheckAnother,
  });

  final AnalysisResult initialResult;
  final bool bigTextMode;
  final VoidCallback onToggleBigText;
  final Future<AnalysisResult> Function(
    AnalysisResult current,
    bool impersonationConfirmed,
  ) onToggleImpersonation;
  final WarningCardRenderer warningCardRenderer;
  final AndroidBridge androidBridge;
  final VoidCallback onCheckAnother;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late AnalysisResult _result;
  bool _textExpanded = false;
  bool _isSharing = false;
  bool _isReanalyzing = false;

  @override
  void initState() {
    super.initState();
    _result = widget.initialResult;
  }

  Future<void> _handleImpersonationToggle(bool confirmed) async {
    if (_isReanalyzing) return;
    HapticFeedback.selectionClick();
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

  Future<void> _handleShareWarningCard() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final payload = WarningCardPayload.fromResult(_result);
      final bytes = await widget.warningCardRenderer.renderPng(payload);
      if (bytes.isEmpty) {
        if (!mounted) return;
        _showSnackBar(
          'Hindi makapag-share sa device na ito. Subukan sa Android phone.',
        );
        return;
      }

      final caption =
          '${payload.headline} — ${payload.primaryWarning} (Checked offline sa Hinto Muna)';
      final shared = await widget.androidBridge.shareWarningCardPng(
        pngBytes: bytes,
        captionText: caption,
      );
      if (!mounted) return;
      if (!shared) {
        _showSnackBar(
          'Hindi nabuksan ang Share sheet sa device na ito.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showSnackBar(
        'Nagkaproblema habang ginagawa ang Warning Card. Subukan ulit.',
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

  List<String> get _effectiveActionSteps {
    if (_result.actionSteps.isNotEmpty) return _result.actionSteps;
    return const [
      'Huwag mag-click ng kahina-hinalang link at huwag ibigay ang OTP o PIN.',
      'I-verify muna sa opisyal na app o hotline bago mag-reply o magbayad.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = RiskPalette.of(_result.riskLevel);
    final warningPayload = WarningCardPayload.fromResult(_result);
    final isTruncated = _result.originalText.trim().length > 120;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Persistent Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Row(
                    children: [
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SpringButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            borderRadius: AppRadius.borderPill,
                            semanticLabel: 'Bumalik',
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
                                    const PixelIcon(
                                      'arrow-right',
                                      size: 18,
                                      color: AppColors.ink,
                                      flipX: true,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Bumalik',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.label.copyWith(
                                          fontSize: 14.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Resulta ng Check',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTypography.title.copyWith(fontSize: 17),
                        ),
                      ),
                      const SizedBox(width: 6),
                      BigTextTogglePill(
                        enabled: widget.bigTextMode,
                        onPressed: widget.onToggleBigText,
                      ),
                    ],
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
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Semantic Risk Banner Card
                        StaggeredBlurReveal(
                          index: 0,
                          child: SurfaceCard(
                            color: palette.tint,
                            borderColor: palette.border,
                            borderWidth: 1.5,
                            radius: AppRadius.xl,
                            padding: const EdgeInsets.all(20),
                            shadows: const [],
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: AppRadius.borderMd,
                                        border: Border.all(
                                          color: palette.border,
                                          width: 1,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: PixelIcon(
                                        palette.iconName,
                                        size: 24,
                                        color: palette.accent,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.surface
                                                .withValues(alpha: 0.72),
                                            borderRadius: AppRadius.borderPill,
                                          ),
                                          child: Text(
                                            palette.eyebrowTaglish,
                                            style: AppTypography.monoSmall
                                                .copyWith(
                                              color: palette.accent,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _result.riskLevel.labelTaglish,
                                  style: AppTypography.h1,
                                ),
                                const SizedBox(height: 16),
                                SegmentedRiskMeter(
                                  score: _result.score,
                                  riskLevel: _result.riskLevel,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _result.riskLevel.secondOpinionSummary,
                                  style: AppTypography.bodySoft.copyWith(
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface
                                        .withValues(alpha: 0.78),
                                    borderRadius: AppRadius.borderSm,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: PixelIcon(
                                          'info',
                                          size: 16,
                                          color: palette.accent,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Second opinion lang ito, hindi 100% garantiya.',
                                          style: AppTypography.meta.copyWith(
                                            color: AppColors.inkSoft,
                                            fontWeight: FontWeight.w600,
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
                        const SizedBox(height: 16),

                        // 2. Checked Text Summary + Live Sender Toggle
                        StaggeredBlurReveal(
                          index: 1,
                          child: SurfaceCard(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'SINURING TEXT',
                                        style: AppTypography.eyebrow,
                                      ),
                                    ),
                                    if (_result.source == 'share')
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: AppColors.brandTint,
                                          borderRadius: AppRadius.borderPill,
                                        ),
                                        child: Text(
                                          'Galing sa Share',
                                          style: AppTypography.meta.copyWith(
                                            fontSize: 12,
                                            color: AppColors.brandDark,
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
                                  borderRadius: AppRadius.borderSm,
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.canvas,
                                      borderRadius: AppRadius.borderSm,
                                      border: Border.all(
                                        color: AppColors.line,
                                        width: 1,
                                      ),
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
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        if (isTruncated) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            _textExpanded
                                                ? 'Itago ang buong text'
                                                : 'Basahin ang buong text',
                                            style: AppTypography.label.copyWith(
                                              fontSize: 13,
                                              color: AppColors.brand,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),

                                if (_result.detectedUrls.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    'Mga link sa mensahe (huwag i-click):',
                                    style: AppTypography.meta.copyWith(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: _result.detectedUrls
                                        .map(
                                          (url) => Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.tint,
                                              borderRadius: AppRadius.borderSm,
                                              border: Border.all(
                                                color: AppColors.lineStrong,
                                                width: 1,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const PixelIcon(
                                                  'link',
                                                  size: 13,
                                                  color: AppColors.muted,
                                                ),
                                                const SizedBox(width: 6),
                                                Flexible(
                                                  child: Text(
                                                    url,
                                                    style: AppTypography
                                                        .monoSmall
                                                        .copyWith(
                                                      color: AppColors.ink,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ],

                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  child: Divider(),
                                ),

                                // Live Sender Impersonation Toggle
                                Semantics(
                                  toggled: _result.senderImpersonationConfirmed,
                                  label:
                                      'Nagpapanggap na opisyal o random number',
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
                                                    'Nagpapanggap na opisyal / random number',
                                                    style: AppTypography.label,
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    'I-on kung kahina-hinala ang sender para ma-update agad ang score.',
                                                    style: AppTypography.meta
                                                        .copyWith(
                                                      fontSize: 12.5,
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
                        const SizedBox(height: 22),

                        // 3. Red Flag List
                        StaggeredBlurReveal(
                          index: 2,
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Mga Nakitang Red Flag',
                                  style: AppTypography.h2,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: _result.flags.isEmpty
                                      ? AppColors.brandTint
                                      : palette.tint,
                                  borderRadius: AppRadius.borderPill,
                                ),
                                child: Text(
                                  '${_result.flags.length}',
                                  style: AppTypography.monoSmall.copyWith(
                                    color: _result.flags.isEmpty
                                        ? AppColors.brand
                                        : palette.accent,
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
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: const BoxDecoration(
                                      color: AppColors.brandTint,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const PixelIcon(
                                      'shield-check',
                                      size: 22,
                                      color: AppColors.brand,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Walang tugmang scam pattern',
                                          style: AppTypography.title,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Wala sa mga kilalang PH scam rules ang natrigger sa text na ito. Pero nagbabago rin ang estilo ng scammer — i-double check pa rin ang sender, links, at huwag magbigay ng OTP.',
                                          style: AppTypography.bodySoft,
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
                              padding: const EdgeInsets.only(bottom: 12),
                              child: StaggeredBlurReveal(
                                index: 3 + i,
                                child: _RedFlagCard(flag: flag),
                              ),
                            );
                          }),

                        const SizedBox(height: 14),

                        // 4. "Ano ang dapat gawin" Card
                        StaggeredBlurReveal(
                          index: 4,
                          child: SurfaceCard(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: const BoxDecoration(
                                        color: AppColors.brandTint,
                                        borderRadius: AppRadius.borderSm,
                                      ),
                                      alignment: Alignment.center,
                                      child: const PixelIcon(
                                        'list-checks',
                                        size: 20,
                                        color: AppColors.brand,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Text(
                                        'Ano ang dapat gawin',
                                        style: AppTypography.h2,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                ...List.generate(_effectiveActionSteps.length,
                                    (index) {
                                  final step = _effectiveActionSteps[index];
                                  return Padding(
                                    padding: EdgeInsets.only(
                                      bottom:
                                          index <
                                                  _effectiveActionSteps.length -
                                                      1
                                              ? 14
                                              : 0,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 28,
                                          height: 28,
                                          decoration: const BoxDecoration(
                                            color: AppColors.brand,
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            '${index + 1}',
                                            style: AppTypography.monoSmall
                                                .copyWith(
                                              color: AppColors.surface,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(
                                              step,
                                              style: AppTypography.bodySoft
                                                  .copyWith(
                                                color: AppColors.ink,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // 5. Share Warning Card Loop
                        StaggeredBlurReveal(
                          index: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Ibahagi sa Family GC',
                                style: AppTypography.h2,
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Ligtas i-share: buod lang ng babala ang lalabas, walang personal data o orihinal na text.',
                                style: AppTypography.meta,
                              ),
                              const SizedBox(height: 14),
                              WarningCardPreview(payload: warningPayload),
                              const SizedBox(height: 16),
                              PrimaryButton(
                                label: _isSharing
                                    ? 'Ginagawa ang Warning Card...'
                                    : 'I-share ang Warning Card sa Family GC',
                                leadingIcon: 'share-2',
                                minHeight: 56,
                                isLoading: _isSharing,
                                onPressed: _handleShareWarningCard,
                              ),
                              const SizedBox(height: 10),
                              SecondaryButton(
                                label: 'Mag-check ng Iba',
                                minHeight: 52,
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
  const _RedFlagCard({required this.flag});

  final TriggeredFlag flag;

  @override
  Widget build(BuildContext context) {
    final (accent, tint, border) = flag.weight >= 35
        ? (AppColors.riskHigh, AppColors.riskHighTint, AppColors.riskHighBorder)
        : flag.weight >= 20
            ? (
                AppColors.riskMedium,
                AppColors.riskMediumTint,
                AppColors.riskMediumBorder,
              )
            : (AppColors.brand, AppColors.brandTint, AppColors.brandBorder);

    final snippet = flag.matchedSnippet?.trim();

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: AppRadius.borderSm,
                  border: Border.all(color: border, width: 1),
                ),
                alignment: Alignment.center,
                child: PixelIcon(flag.iconName, size: 20, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    flag.title,
                    style: AppTypography.title,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(color: border, width: 1),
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
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: AppRadius.borderSm,
                border: Border.all(color: AppColors.line, width: 1),
              ),
              child: RichText(
                textScaler: MediaQuery.textScalerOf(context),
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'Natagpuan: ',
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(
                      text: snippet,
                      style: AppTypography.mono.copyWith(
                        fontSize: 12.5,
                        color: AppColors.ink,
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
            style: AppTypography.bodySoft,
          ),
        ],
      ),
    );
  }
}
