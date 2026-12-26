import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'confirm_modal.dart';
import 'pixel_icon.dart';
import 'guardia_ui_kit.dart';
import 'segmented_risk_meter.dart';
import 'spring_button.dart';
import 'surface_card.dart';

/// Shared visual tokens for Call Guard verdicts across live monitor, photo
/// scans, annotated face-region overlays, and unified history items.
@immutable
class CallGuardVerdictMeta {
  const CallGuardVerdictMeta({
    required this.label,
    required this.shortBadge,
    required this.guidance,
    required this.accent,
    required this.tint,
    required this.border,
    required this.iconName,
    required this.hasReading,
    this.tone = GuardiaTone.brand,
    this.riskLevel = RiskLevel.low,
  });

  final String label;
  final String shortBadge;
  final String guidance;
  final Color accent;
  final Color tint;
  final Color border;
  final String iconName;
  final bool hasReading;
  final GuardiaTone tone;
  final RiskLevel riskLevel;

  /// Rich banner color for [GuardiaVerdictHeader] ensuring crisp white ink
  /// across all 4 themes (including neutral no-face states).
  Color get bannerColor => hasReading ? accent : const Color(0xFF283A35);

  static CallGuardVerdictMeta resolve({
    required String verdict,
    required AppPalette palette,
    required bool isTaglish,
    required bool isLiveRunning,
  }) {
    return switch (verdict) {
      'deepfake_alert' => CallGuardVerdictMeta(
          label: isTaglish ? 'Senyales ng Deepfake' : 'Deepfake Signs',
          shortBadge: 'DEEPFAKE',
          guidance: isTaglish
              ? 'May nakitang senyales ng pekeng mukha. Subukan ang live test sa ibaba.'
              : 'Synthetic facial patterns detected. Try a live caller test below.',
          accent: palette.riskHigh,
          tint: palette.riskHighTint,
          border: palette.riskHighBorder,
          iconName: 'shield-alert',
          hasReading: true,
          tone: GuardiaTone.danger,
          riskLevel: RiskLevel.high,
        ),
      'caution' => CallGuardVerdictMeta(
          label: isTaglish ? 'I-verify ang Kausap' : 'Check Caller',
          shortBadge: isTaglish ? 'I-VERIFY' : 'CHECK CALLER',
          guidance: isTaglish
              ? 'May halo-halong senyales. Puwedeng dahil sa ilaw o filter — i-verify muna.'
              : 'Mixed visual signals. Lighting or filters can affect scores — verify live.',
          accent: palette.riskMedium,
          tint: palette.riskMediumTint,
          border: palette.riskMediumBorder,
          iconName: 'alert-triangle',
          hasReading: true,
          tone: GuardiaTone.warning,
          riskLevel: RiskLevel.medium,
        ),
      'natural' => CallGuardVerdictMeta(
          label: 'Natural',
          shortBadge: 'NATURAL',
          guidance: isTaglish
              ? 'Mukhang natural ang galaw ng mukha at texture sa video.'
              : 'Face motion and skin texture look consistent with a live camera.',
          accent: palette.riskLow,
          tint: palette.riskLowTint,
          border: palette.riskLowBorder,
          iconName: 'shield-check',
          hasReading: true,
          tone: GuardiaTone.success,
          riskLevel: RiskLevel.low,
        ),
      _ => isLiveRunning
          ? CallGuardVerdictMeta(
              label: isTaglish
                  ? 'Naghahanap ng mukha...'
                  : 'Looking for face...',
              shortBadge: isTaglish ? 'SINUSURI' : 'SCANNING',
              guidance: isTaglish
                  ? 'Panatilihing kita ang mukha ng kausap sa screen para masuri.'
                  : 'Keep the caller’s face visible on screen to evaluate frames.',
              accent: palette.brand,
              tint: palette.brandTint,
              border: palette.brandBorder,
              iconName: 'scan-face',
              hasReading: false,
              tone: GuardiaTone.brand,
              riskLevel: RiskLevel.low,
            )
          : CallGuardVerdictMeta(
              label: isTaglish ? 'Walang nakitang mukha' : 'No face detected',
              shortBadge: isTaglish ? 'WALANG MUKHA' : 'NO FACE',
              guidance: isTaglish
                  ? 'Sinusuri ng detector na ito ang mukha para sa senyales ng deepfake. Pumili ng larawan o screenshot ng video call na malinaw ang mukha.'
                  : "This detector checks faces for deepfake signs. Choose a photo or video-call screenshot showing the person's face clearly.",
              accent: palette.inkSoft,
              tint: palette.tint,
              border: palette.lineStrong,
              iconName: 'scan-face',
              hasReading: false,
              tone: GuardiaTone.neutral,
              riskLevel: RiskLevel.low,
            ),
    };
  }
}

/// Biometric neural viewfinder & annotated face-region visualizer.
///
/// Renders either the local preview image (`previewImagePath` if on disk) or an
/// aspect-accurate dark optical stage (`r18`), overlaid with:
/// - an ultra-subtle 6% technical framing grid hairline over the viewport,
/// - a subtle dashed 1.55× neural analysis ROI (`cropBox`) with exterior dim scrim,
/// - sleek color-coded corner L-brackets around the detected face (`faceBox`),
/// - a frosted top HUD pill + face-anchored telemetry pill in tabular JetBrainsMono,
/// - or a centered optical scan reticle when no face is detected.
///
/// Below the frame, displays the spatial `regionLabel` and `captureScope` badge,
/// wrapping cleanly at up to 200% OS font scaling. Set [onDarkSurface] when
/// mounted inside a dark [GuardiaHeroCanopy] so caption & scope chips use crisp
/// light-on-obsidian contrast.
class FaceRegionOverlay extends StatelessWidget {
  const FaceRegionOverlay({
    super.key,
    required this.verdict,
    required this.faceDetected,
    required this.syntheticPercent,
    this.faceBox,
    this.cropBox,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.regionLabel = '',
    this.captureScope = '',
    this.previewImagePath,
    this.isLive = false,
    this.isTaglish = false,
    this.maxHeight = 224,
    this.showMetadataStrip = true,
    this.onDarkSurface = false,
    this.cropToRegion = false,
    this.onImageTap,
  });

  final String verdict;
  final bool faceDetected;
  final int syntheticPercent;
  final NormalizedRectBox? faceBox;
  final NormalizedRectBox? cropBox;
  final int imageWidth;
  final int imageHeight;
  final String regionLabel;
  final String captureScope;
  final String? previewImagePath;
  final bool isLive;
  final bool isTaglish;
  final double maxHeight;
  final bool showMetadataStrip;
  final bool onDarkSurface;

  /// When true and a valid [cropBox] exists, the viewport shows only the
  /// detected capture region instead of the full frame (history detail view).
  final bool cropToRegion;

  /// Optional tap handler on the image stage (e.g. open fullscreen viewer).
  final VoidCallback? onImageTap;

  Color _verdictAccent(AppPalette palette) {
    return switch (verdict) {
      'deepfake_alert' => palette.riskHigh,
      'caution' => palette.riskMedium,
      'natural' => palette.riskLow,
      _ => palette.brand,
    };
  }

  /// High-contrast optical HUD accent on the dark `#0B0B0D` viewfinder stage.
  Color _stageAccent(AppPalette palette) {
    return switch (verdict) {
      'deepfake_alert' =>
        palette.isDark ? palette.riskHigh : const Color(0xFFFF5C67),
      'caution' =>
        palette.isDark ? palette.riskMedium : const Color(0xFFFBBF24),
      'natural' => palette.isDark ? palette.riskLow : const Color(0xFF34D399),
      _ => palette.isDark ? palette.brand : const Color(0xFFF23846),
    };
  }

  String _floatingPillText() {
    if (verdict == 'natural') {
      return 'FACE · NATURAL';
    }
    if (verdict == 'deepfake_alert' || verdict == 'caution') {
      return 'FACE · ${syntheticPercent.clamp(0, 100)}%';
    }
    return 'FACE';
  }

  String _resolvedRegionLabel() {
    final trimmed = regionLabel.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (faceDetected) {
      return isTaglish ? 'Nakita ang mukha sa frame' : 'Face detected in frame';
    }
    if (isLive) {
      return isTaglish
          ? 'Sinusuri ang screen · Wala pang mukha'
          : 'Scanning screen · No face yet';
    }
    return isTaglish ? 'Walang nakitang mukha' : 'No face found in image';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final semanticAccent = _verdictAccent(palette);
    final stageAccent = _stageAccent(palette);
    final hasValidFaceBox =
        faceDetected && faceBox != null && faceBox!.isValid;
    final hasValidCropBox = cropBox != null && cropBox!.isValid;
    final showCropRegion = cropToRegion && hasValidCropBox;

    final rawRatio = (imageWidth > 0 && imageHeight > 0)
        ? imageWidth / imageHeight
        : 0.78;
    final stageRatio = rawRatio.clamp(0.55, 1.6);
    final innerRatio = rawRatio.clamp(0.42, 2.2);

    const stageRadius = BorderRadius.all(Radius.circular(16));
    const frameBg = Color(0xFF0A0B0E);
    final effectiveRegionLabel = _resolvedRegionLabel();
    final trimmedScope = captureScope.trim();

    final Color borderColor = hasValidFaceBox
        ? stageAccent.withValues(alpha: onDarkSurface ? 0.40 : 0.30)
        : (onDarkSurface
            ? GuardiaHeroCanopy.glassBorder
            : (palette.isDark ? palette.lineStrong : const Color(0xFF1E2026)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 320.0;
            final stageHeight = math
                .min(maxHeight, maxW / stageRatio)
                .clamp(math.min(152.0, maxHeight), maxHeight)
                .toDouble();
            final hasPreviewPath =
                previewImagePath != null && previewImagePath!.trim().isNotEmpty;

            return GestureDetector(
              onTap: onImageTap,
              child: ClipRRect(
                borderRadius: stageRadius,
                child: Container(
                  width: maxW,
                  height: stageHeight,
                  decoration: BoxDecoration(
                    color: frameBg,
                    borderRadius: stageRadius,
                    border: Border.all(
                      color: borderColor,
                      width: onDarkSurface ? 0.85 : palette.cardBorderWidth,
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Soft ambient blurred backdrop so portrait frames never
                      // leave dead black pillarboxes on either side.
                      if (hasPreviewPath && !showCropRegion)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: _AsyncLocalPreviewImage(
                              path: previewImagePath,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.low,
                              fallbackBuilder: (_) => const SizedBox.shrink(),
                              imageWrapper: (image) => Stack(
                                fit: StackFit.expand,
                                children: [
                                  ImageFiltered(
                                    imageFilter: ImageFilter.blur(
                                      sigmaX: 18,
                                      sigmaY: 18,
                                    ),
                                    child: image,
                                  ),
                                  const ColoredBox(color: Color(0xB3090A0D)),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Centered aspect-accurate optical media frame
                      Center(
                        child: AspectRatio(
                          aspectRatio: innerRatio,
                          child: LayoutBuilder(
                            builder: (context, innerConstraints) {
                              final vw = innerConstraints.maxWidth;
                              final vh = innerConstraints.maxHeight;

                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (showCropRegion)
                                    ClipRect(
                                      child: Transform.translate(
                                        offset: Offset(
                                          -cropBox!.left * vw,
                                          -cropBox!.top * vh,
                                        ),
                                        child: Transform.scale(
                                          scaleX: 1 / cropBox!.width,
                                          scaleY: 1 / cropBox!.height,
                                          alignment: Alignment.topLeft,
                                          child: SizedBox(
                                            width: vw,
                                            height: vh,
                                            child: _AsyncLocalPreviewImage(
                                              path: previewImagePath,
                                              fit: BoxFit.fill,
                                              filterQuality:
                                                  FilterQuality.medium,
                                              fallbackBuilder: (_) =>
                                                  _RadarViewportBackground(
                                                accentColor: stageAccent,
                                                isDetected: faceDetected,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    _AsyncLocalPreviewImage(
                                      path: previewImagePath,
                                      fit: BoxFit.fill,
                                      filterQuality: FilterQuality.medium,
                                      fallbackBuilder: (_) =>
                                          _RadarViewportBackground(
                                        accentColor: stageAccent,
                                        isDetected: faceDetected,
                                      ),
                                    ),

                                  // Crisp edge hairline separating portrait photo from ambient backdrop
                                  if (hasPreviewPath && !showCropRegion)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            border: Border.symmetric(
                                              vertical: BorderSide(
                                                color: Colors.white
                                                    .withValues(alpha: 0.12),
                                                width: 0.75,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                  // Restrained dashed crop hint + crisp corner L-brackets
                                  if (!showCropRegion)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: CustomPaint(
                                          painter: _FaceRegionPainter(
                                            faceBox: hasValidFaceBox
                                                ? faceBox
                                                : null,
                                            cropBox: hasValidCropBox
                                                ? cropBox
                                                : null,
                                            faceDetected: faceDetected,
                                            accentColor: stageAccent,
                                          ),
                                        ),
                                      ),
                                    ),

                                  // Single clean face-anchored verdict tag
                                  if (hasValidFaceBox && !showCropRegion)
                                    _buildFloatingFacePill(
                                      vw: vw,
                                      vh: vh,
                                      box: faceBox!,
                                      accent: stageAccent,
                                    )
                                  else if (!faceDetected && !showCropRegion)
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: MediaQuery.withClampedTextScaling(
                                          maxScaleFactor: 1.2,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 11,
                                                vertical: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xDB0B0D10),
                                                borderRadius:
                                                    AppRadius.borderPill,
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.16),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  PixelIcon(
                                                    'scan-face',
                                                    size: 13,
                                                    color: Colors.white
                                                        .withValues(alpha: 0.9),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    isLive
                                                        ? (isTaglish
                                                            ? 'Sinusuri ang frame...'
                                                            : 'Scanning frame...')
                                                        : (isTaglish
                                                            ? 'Walang nakitang mukha'
                                                            : 'No face detected'),
                                                    maxLines: 1,
                                                    softWrap: false,
                                                    style: AppTypography
                                                        .monoSmall
                                                        .copyWith(
                                                      fontSize: 11,
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),

                      // Expand affordance when the stage opens a fullscreen viewer
                      if (onImageTap != null)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.all(6.5),
                              decoration: BoxDecoration(
                                color: const Color(0xBF0B0D10),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: PixelIcon(
                                'scan-face',
                                size: 14,
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        if (showMetadataStrip) ...[
          const SizedBox(height: 10),
          _MetadataStrip(
            regionLabel: effectiveRegionLabel,
            captureScope: trimmedScope,
            accentColor: faceDetected
                ? (onDarkSurface ? stageAccent : semanticAccent)
                : (onDarkSurface ? GuardiaHeroCanopy.inkMuted : palette.muted),
            isLive: isLive,
            onDarkSurface: onDarkSurface,
          ),
        ],
      ],
    );
  }

  Widget _buildFloatingFacePill({
    required double vw,
    required double vh,
    required NormalizedRectBox box,
    required Color accent,
  }) {
    final topPx = box.top * vh;
    final bottomPx = box.bottom * vh;
    const pillHeight = 22.0;
    final bool placeAbove = topPx >= pillHeight + 10;
    final bool placeBelow = !placeAbove && (vh - bottomPx) >= pillHeight + 10;
    final double pillTop = placeAbove
        ? (topPx - pillHeight - 6)
            .clamp(6.0, math.max(6.0, vh - pillHeight - 6))
        : (placeBelow
            ? (bottomPx + 6).clamp(6.0, math.max(6.0, vh - pillHeight - 6))
            : (topPx + 6).clamp(6.0, math.max(6.0, vh - pillHeight - 6)));
    final alignX = ((box.centerX * 2) - 1).clamp(-0.92, 0.92);

    return Positioned(
      top: pillTop,
      left: 4,
      right: 4,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment(alignX, 0),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: const Color(0xEB0B1210),
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.9),
                    width: 1.1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _floatingPillText(),
                      maxLines: 1,
                      softWrap: false,
                      style: AppTypography.monoSmall.copyWith(
                        fontSize: 10,
                        height: 1.1,
                        letterSpacing: 0.45,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetadataStrip extends StatelessWidget {
  const _MetadataStrip({
    required this.regionLabel,
    required this.captureScope,
    required this.accentColor,
    required this.isLive,
    required this.onDarkSurface,
  });

  final String regionLabel;
  final String captureScope;
  final Color accentColor;
  final bool isLive;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;

    final Color regionColor =
        onDarkSurface ? GuardiaHeroCanopy.ink : palette.inkSoft;
    final Color scopeTextColor =
        onDarkSurface ? GuardiaHeroCanopy.inkMuted : palette.muted;

    final regionWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6.5,
          height: 6.5,
          decoration: BoxDecoration(
            color: accentColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            regionLabel,
            maxLines: textScale > 1.35 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.meta.copyWith(
              fontSize: 12,
              color: regionColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    final Widget? scopeMeta = captureScope.isEmpty
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelIcon(
                isLive ? 'video' : 'camera',
                size: 11,
                color: scopeTextColor,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  captureScope,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 10,
                    letterSpacing: -0.1,
                    color: scopeTextColor,
                  ),
                ),
              ),
            ],
          );

    if (scopeMeta == null) {
      return regionWidget;
    }

    if (textScale > 1.35) {
      return SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            regionWidget,
            scopeMeta,
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: regionWidget),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: (constraints.maxWidth * 0.44).clamp(96.0, 172.0),
              ),
              child: scopeMeta,
            ),
          ],
        );
      },
    );
  }
}

/// Crisp dark radar viewport background rendered when no local JPEG snapshot
/// exists yet (e.g., live frames before snapshot or unit tests).
class _RadarViewportBackground extends StatelessWidget {
  const _RadarViewportBackground({
    required this.accentColor,
    required this.isDetected,
  });

  final Color accentColor;
  final bool isDetected;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RadarGridPainter(
        accentColor: accentColor,
        isDetected: isDetected,
      ),
    );
  }
}

class _RadarGridPainter extends CustomPainter {
  const _RadarGridPainter({
    required this.accentColor,
    required this.isDetected,
  });

  final Color accentColor;
  final bool isDetected;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0B0D10);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Subtle concentric optical focus ring in center of radar backdrop
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = math.min(size.width, size.height) * 0.34;
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = (isDetected ? accentColor : Colors.white)
            .withValues(alpha: isDetected ? 0.12 : 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _RadarGridPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.isDetected != isDetected;
  }
}

class _FaceRegionPainter extends CustomPainter {
  const _FaceRegionPainter({
    required this.faceBox,
    required this.cropBox,
    required this.faceDetected,
    required this.accentColor,
  });

  final NormalizedRectBox? faceBox;
  final NormalizedRectBox? cropBox;
  final bool faceDetected;
  final Color accentColor;

  Rect _toRect(NormalizedRectBox box, Size size) {
    return Rect.fromLTRB(
      box.left * size.width,
      box.top * size.height,
      box.right * size.width,
      box.bottom * size.height,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 2 || size.height <= 2) return;

    // 1. Subtle exterior dim scrim + whisper-light dashed crop region hint
    if (cropBox != null && cropBox!.isValid) {
      final cropRect = _toRect(cropBox!, size);

      if (faceDetected) {
        final scrimPath = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRRect(
            RRect.fromRectAndRadius(cropRect, const Radius.circular(6)),
          );
        canvas.drawPath(
          scrimPath,
          Paint()..color = Colors.black.withValues(alpha: 0.18),
        );
      }

      _drawDashedRRect(
        canvas,
        RRect.fromRectAndRadius(cropRect, const Radius.circular(6)),
        Paint()
          ..color = Colors.white.withValues(alpha: faceDetected ? 0.32 : 0.20)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // 2. Detected face box: clean corner L-brackets with subtle halo
    if (faceDetected && faceBox != null && faceBox!.isValid) {
      final faceRect = _toRect(faceBox!, size);

      canvas.drawRRect(
        RRect.fromRectAndRadius(faceRect, const Radius.circular(5)),
        Paint()..color = accentColor.withValues(alpha: 0.06),
      );

      final bracketLen =
          (math.min(faceRect.width, faceRect.height) * 0.26).clamp(9.0, 20.0);
      _drawCornerBrackets(
        canvas,
        faceRect,
        bracketLen,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.48)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      _drawCornerBrackets(
        canvas,
        faceRect,
        bracketLen,
        Paint()
          ..color = accentColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    } else if (!faceDetected) {
      // Crisp centered optical scan reticle when no face is found
      final side = math.min(size.width, size.height) * 0.46;
      final reticleRect = Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: side,
        height: side,
      );
      final bracketLen = (side * 0.24).clamp(8.0, 18.0);
      _drawCornerBrackets(
        canvas,
        reticleRect,
        bracketLen,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  void _drawCornerBrackets(
    Canvas canvas,
    Rect r,
    double len,
    Paint paint,
  ) {
    final path = Path()
      // Top-left
      ..moveTo(r.left, r.top + len)
      ..lineTo(r.left, r.top)
      ..lineTo(r.left + len, r.top)
      // Top-right
      ..moveTo(r.right - len, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right, r.top + len)
      // Bottom-right
      ..moveTo(r.right, r.bottom - len)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.right - len, r.bottom)
      // Bottom-left
      ..moveTo(r.left + len, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..lineTo(r.left, r.bottom - len);
    canvas.drawPath(path, paint);
  }

  void _drawDashedRRect(Canvas canvas, RRect rrect, Paint paint) {
    const dash = 5.0;
    const gap = 4.0;
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FaceRegionPainter oldDelegate) {
    return oldDelegate.faceBox != faceBox ||
        oldDelegate.cropBox != cropBox ||
        oldDelegate.faceDetected != faceDetected ||
        oldDelegate.accentColor != accentColor;
  }
}

/// Compact square thumbnail for Unified History and CallGuardScreen recent
/// scans: shows the saved preview JPEG with a mini drawn face-box marker when
/// available on disk (resolved asynchronously with zero sync I/O in `build`),
/// or a crisp tinted icon badge otherwise.
class FaceRegionThumbnail extends StatelessWidget {
  const FaceRegionThumbnail({
    super.key,
    required this.entry,
    this.size = 52,
  });

  final CallGuardHistoryEntry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final meta = CallGuardVerdictMeta.resolve(
      verdict: entry.verdict,
      palette: palette,
      isTaglish: false,
      isLiveRunning: false,
    );

    Widget buildFallback() {
      return TintedIconBadge(
        iconName: entry.isLiveCall ? 'video' : 'camera',
        size: size,
        iconSize: size * 0.42,
        tone: meta.tone,
        backgroundColor: meta.tint,
        iconColor: meta.accent,
        borderColor: meta.border,
        radius: AppRadius.sm,
      );
    }

    final trimmedPath = entry.previewImagePath?.trim();
    if (trimmedPath == null || trimmedPath.isEmpty) {
      return buildFallback();
    }

    return _AsyncLocalPreviewFileCheck(
      path: trimmedPath,
      fallbackBuilder: (_) => buildFallback(),
      fileBuilder: (context, file) {
        return ClipRRect(
          borderRadius: AppRadius.borderSm,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: const Color(0xFF0A100E),
              borderRadius: AppRadius.borderSm,
              border: Border.all(
                color: meta.accent.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  file,
                  key: ValueKey<String>(file.path),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => buildFallback(),
                ),
                if (entry.faceDetected &&
                    entry.faceBox != null &&
                    entry.faceBox!.isValid)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _MiniFaceBoxPainter(
                        faceBox: entry.faceBox!,
                        imageWidth: entry.imageWidth,
                        imageHeight: entry.imageHeight,
                        color: meta.accent,
                      ),
                    ),
                  ),
                Positioned(
                  right: 3,
                  bottom: 3,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: const Color(0xD90B1210),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: PixelIcon(
                      entry.isLiveCall ? 'video' : 'camera',
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Evicts a Call Guard preview JPEG path from both Flutter's decoded image cache
/// and the local file-existence cache so replaced/deleted snapshots never show stale frames.
void evictCallGuardPreviewCache(String? path) {
  final trimmed = path?.trim();
  if (trimmed == null || trimmed.isEmpty) return;
  _PreviewFileCache.invalidate(trimmed);
  try {
    PaintingBinding.instance.imageCache.evict(FileImage(File(trimmed)));
  } catch (_) {
    // Ignore when called outside an active PaintingBinding
  }
}

/// Bounded asynchronous file-existence cache preventing synchronous `existsSync`
/// calls inside `build()` during History and Call Guard list scrolling.
class _PreviewFileCache {
  static const int _maxEntries = 128;
  static final Map<String, bool> _existsCache = <String, bool>{};

  static bool? cachedExists(String path) => _existsCache[path];

  static Future<bool> checkExists(String path) async {
    final existing = _existsCache[path];
    if (existing == true) return true;
    bool exists = false;
    try {
      exists = await File(path).exists();
    } catch (_) {
      exists = false;
    }
    if (exists) {
      if (_existsCache.length >= _maxEntries) {
        _existsCache.clear();
      }
      _existsCache[path] = true;
    } else {
      _existsCache.remove(path);
    }
    return exists;
  }

  static void invalidate(String path) {
    _existsCache.remove(path);
  }
}

class _AsyncLocalPreviewFileCheck extends StatefulWidget {
  const _AsyncLocalPreviewFileCheck({
    required this.path,
    required this.fileBuilder,
    required this.fallbackBuilder,
  });

  final String? path;
  final Widget Function(BuildContext context, File file) fileBuilder;
  final WidgetBuilder fallbackBuilder;

  @override
  State<_AsyncLocalPreviewFileCheck> createState() =>
      _AsyncLocalPreviewFileCheckState();
}

class _AsyncLocalPreviewFileCheckState
    extends State<_AsyncLocalPreviewFileCheck> {
  bool? _exists;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _AsyncLocalPreviewFileCheck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _resolve();
    }
  }

  void _resolve() {
    final trimmed = widget.path?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _exists = false;
      return;
    }
    final cached = _PreviewFileCache.cachedExists(trimmed);
    if (cached != null) {
      _exists = cached;
      return;
    }
    _exists = null;
    unawaited(
      _PreviewFileCache.checkExists(trimmed).then((value) {
        if (!mounted || widget.path?.trim() != trimmed) return;
        setState(() => _exists = value);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = widget.path?.trim();
    if (trimmed == null || trimmed.isEmpty || _exists != true) {
      return widget.fallbackBuilder(context);
    }
    return widget.fileBuilder(context, File(trimmed));
  }
}

class _AsyncLocalPreviewImage extends StatelessWidget {
  const _AsyncLocalPreviewImage({
    required this.path,
    required this.fit,
    required this.filterQuality,
    required this.fallbackBuilder,
    this.imageWrapper,
  });

  final String? path;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final WidgetBuilder fallbackBuilder;
  final Widget Function(Widget image)? imageWrapper;

  @override
  Widget build(BuildContext context) {
    return _AsyncLocalPreviewFileCheck(
      path: path,
      fallbackBuilder: fallbackBuilder,
      fileBuilder: (context, file) {
        final image = Image.file(
          file,
          key: ValueKey<String>(file.path),
          fit: fit,
          gaplessPlayback: true,
          filterQuality: filterQuality,
          errorBuilder: (_, _, _) {
            _PreviewFileCache.invalidate(file.path);
            return fallbackBuilder(context);
          },
        );
        return imageWrapper != null ? imageWrapper!(image) : image;
      },
    );
  }
}

class _MiniFaceBoxPainter extends CustomPainter {
  const _MiniFaceBoxPainter({
    required this.faceBox,
    required this.color,
    this.imageWidth = 0,
    this.imageHeight = 0,
  });

  final NormalizedRectBox faceBox;
  final Color color;
  final int imageWidth;
  final int imageHeight;

  @override
  void paint(Canvas canvas, Size size) {
    double drawW = size.width;
    double drawH = size.height;
    double offsetX = 0.0;
    double offsetY = 0.0;

    // Match BoxFit.cover scaling & center crop when source dimensions are known
    if (imageWidth > 0 && imageHeight > 0 && size.width > 0 && size.height > 0) {
      final srcW = imageWidth.toDouble();
      final srcH = imageHeight.toDouble();
      final scale = math.max(size.width / srcW, size.height / srcH);
      drawW = srcW * scale;
      drawH = srcH * scale;
      offsetX = (size.width - drawW) * 0.5;
      offsetY = (size.height - drawH) * 0.5;
    }

    final r = Rect.fromLTRB(
      (offsetX + faceBox.left * drawW).clamp(2.0, size.width - 4.0),
      (offsetY + faceBox.top * drawH).clamp(2.0, size.height - 4.0),
      (offsetX + faceBox.right * drawW).clamp(4.0, size.width - 2.0),
      (offsetY + faceBox.bottom * drawH).clamp(4.0, size.height - 2.0),
    );
    if (r.width < 3.0 || r.height < 3.0) return;
    final len = (math.min(r.width, r.height) * 0.32).clamp(3.5, 7.0);
    final path = Path()
      ..moveTo(r.left, r.top + len)
      ..lineTo(r.left, r.top)
      ..lineTo(r.left + len, r.top)
      ..moveTo(r.right - len, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right, r.top + len)
      ..moveTo(r.right, r.bottom - len)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.right - len, r.bottom)
      ..moveTo(r.left + len, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..lineTo(r.left, r.bottom - len);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniFaceBoxPainter oldDelegate) {
    return oldDelegate.faceBox != faceBox ||
        oldDelegate.color != color ||
        oldDelegate.imageWidth != imageWidth ||
        oldDelegate.imageHeight != imageHeight;
  }
}

/// Formats a compact source subtitle for a [CallGuardHistoryEntry].
/// e.g. `Live Call Guard · 42s · 38f` or `Photo Deepfake Scan`.
String formatCallGuardSourceTitle(
  CallGuardHistoryEntry entry, {
  required bool isTaglish,
}) {
  if (entry.isPhotoScan) {
    return isTaglish ? 'Suri ng Larawan' : 'Photo Deepfake Scan';
  }
  const base = 'Live Call Guard';
  final parts = <String>[base];
  if (entry.durationSeconds > 0) {
    parts.add(_formatCompactDuration(entry.durationSeconds));
  }
  if (entry.framesAnalyzed > 0) {
    parts.add('${entry.framesAnalyzed}f');
  }
  return parts.join(' · ');
}

String _formatCompactDuration(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final mins = seconds ~/ 60;
  final rem = seconds % 60;
  return rem == 0 ? '${mins}m' : '${mins}m ${rem}s';
}

String _formatRelativeTimestamp(DateTime dt, {required bool isTaglish}) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return isTaglish ? 'Ngayon lang' : 'Just now';
  if (diff.inMinutes < 60) {
    return isTaglish ? '${diff.inMinutes}m nakalipas' : '${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24) {
    return isTaglish ? '${diff.inHours}h nakalipas' : '${diff.inHours}h ago';
  }
  return isTaglish ? '${diff.inDays}d nakalipas' : '${diff.inDays}d ago';
}

/// Fullscreen forensic image viewer for saved call-guard scans — pinch-zoom,
/// pan, and a clean close affordance over a true-black stage.
Future<void> showCallGuardFullscreenImage({
  required BuildContext context,
  required String? imagePath,
  String caption = '',
}) async {
  if (imagePath == null || imagePath.trim().isEmpty) return;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (dialogCtx) {
      final viewSize = MediaQuery.sizeOf(dialogCtx);
      return Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 6,
              child: SizedBox(
                width: viewSize.width,
                height: viewSize.height,
                child: _AsyncLocalPreviewImage(
                  path: imagePath,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  fallbackBuilder: (_) => Center(
                    child: PixelIcon(
                      'scan-face',
                      size: 48,
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ),
            ),
            if (caption.trim().isNotEmpty)
              Positioned(
                left: 16,
                right: 64,
                bottom: 20,
                child: IgnorePointer(
                  child: Text(
                    caption,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: MediaQuery.paddingOf(dialogCtx).top + 8,
              right: 12,
              child: IconButton.filledTonal(
                tooltip: 'Close',
                onPressed: () => Navigator.of(dialogCtx).pop(),
                icon: const PixelIcon(
                  'x-circle',
                  size: 18,
                  color: Colors.white,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Shared Apple-sheet-grade two-tone forensic detail sheet for viewing a
/// persisted [CallGuardHistoryEntry], powered by [GuardiaVerdictHeader],
/// biometric [FaceRegionOverlay], [SegmentedRiskMeter], [BentoMetricStrip],
/// and clean Delete confirmation.
Future<void> showCallGuardEntryDetailSheet({
  required BuildContext context,
  required CallGuardHistoryEntry entry,
  required bool isTaglish,
  required bool hapticsEnabled,
  ValueChanged<CallGuardHistoryEntry>? onDelete,
}) async {
  final palette = context.palette;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) {
      final sheetPalette = sheetCtx.palette;
      final meta = CallGuardVerdictMeta.resolve(
        verdict: entry.verdict,
        palette: sheetPalette,
        isTaglish: isTaglish,
        isLiveRunning: false,
      );
      final syntheticPct = entry.syntheticPercent.clamp(0, 100);
      final relativeTime = _formatRelativeTimestamp(
        entry.timestamp,
        isTaglish: isTaglish,
      );
      final sourceTitle = formatCallGuardSourceTitle(
        entry,
        isTaglish: isTaglish,
      );
      final isLargeText =
          MediaQuery.textScalerOf(sheetCtx).scale(14) >= 20;

      final headerTitleColumn = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$sourceTitle · $relativeTime'.toUpperCase(),
            maxLines: isLargeText ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.eyebrow.copyWith(
              fontSize: 10,
              letterSpacing: 0.85,
              color: sheetPalette.muted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            meta.label,
            style: AppTypography.h2.copyWith(
              fontSize: 20,
              letterSpacing: -0.45,
              color: sheetPalette.ink,
            ),
          ),
        ],
      );

      final Widget? headerScoreText = meta.hasReading
          ? Text(
              '$syntheticPct%',
              style: AppTypography.monoScore.copyWith(
                fontSize: 22,
                color: meta.accent,
              ),
            )
          : null;

      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Apple-style sheet grabber handle
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetPalette.lineStrong,
                    borderRadius: AppRadius.borderPill,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Clean Editorial Forensic Sheet Card
              SurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                radius: AppRadius.xl,
                accentTopBorder: meta.hasReading ? meta.accent : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isLargeText)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              TintedIconBadge(
                                iconName: meta.iconName,
                                size: 40,
                                iconSize: 20,
                                tone: meta.tone,
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: headerTitleColumn),
                            ],
                          ),
                          if (headerScoreText != null) ...[
                            const SizedBox(height: 8),
                            headerScoreText,
                          ],
                        ],
                      )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          TintedIconBadge(
                            iconName: meta.iconName,
                            size: 40,
                            iconSize: 20,
                            tone: meta.tone,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: headerTitleColumn),
                          if (headerScoreText != null) ...[
                            const SizedBox(width: 10),
                            headerScoreText,
                          ],
                        ],
                      ),
                    const SizedBox(height: 14),

                    // Full Biometric Face Box & Capture Region Viewport
                    FaceRegionOverlay(
                      verdict: entry.verdict,
                      faceDetected: entry.faceDetected,
                      syntheticPercent: syntheticPct,
                      faceBox: entry.faceBox,
                      cropBox: entry.cropBox,
                      imageWidth: entry.imageWidth,
                      imageHeight: entry.imageHeight,
                      regionLabel: entry.regionLabel,
                      captureScope: entry.captureScope,
                      previewImagePath: entry.previewImagePath,
                      isLive: false,
                      isTaglish: isTaglish,
                      maxHeight: 232,
                      onImageTap: entry.previewImagePath?.trim().isNotEmpty ==
                              true
                          ? () => showCallGuardFullscreenImage(
                                context: sheetCtx,
                                imagePath: entry.previewImagePath,
                                caption:
                                    '$sourceTitle · ${meta.label} · $relativeTime',
                              )
                          : null,
                    ),
                    const SizedBox(height: 14),

                    // Plain-language forensic guidance
                    Text(
                      meta.guidance,
                      style: AppTypography.bodySoft.copyWith(
                        fontSize: 13.5,
                        height: 1.46,
                        color: sheetPalette.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Clean 10-segment risk bar without duplicated score readout
                    if (meta.hasReading)
                      SegmentedRiskMeter(
                        label: isTaglish
                            ? 'PANGANIB NA PEKE'
                            : 'SYNTHETIC RISK',
                        score: syntheticPct,
                        riskLevel: meta.riskLevel,
                        compact: true,
                        showScore: false,
                        trailingLabel: meta.shortBadge,
                      )
                    else
                      _StandbyRiskMeter(
                        label: isTaglish
                            ? 'PANGANIB NA PEKE'
                            : 'SYNTHETIC RISK',
                      ),
                    const SizedBox(height: 14),

                    // Crisp 3-column metric strip with non-truncating labels
                    BentoMetricStrip(
                      tinted: true,
                      radius: AppRadius.md,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      animateCountUp: false,
                      items: [
                        BentoMetricItem(
                          label: isTaglish ? 'Mukha AI' : 'Face Swap',
                          value: '${entry.faceDeepfakePercent}%',
                          tone: entry.faceDeepfakePercent >= 60
                              ? GuardiaTone.danger
                              : (entry.faceDeepfakePercent >= 35
                                  ? GuardiaTone.warning
                                  : null),
                        ),
                        BentoMetricItem(
                          label: 'AI Video',
                          value: '${entry.aiVideoPercent}%',
                          tone: entry.aiVideoPercent >= 60
                              ? GuardiaTone.danger
                              : (entry.aiVideoPercent >= 35
                                  ? GuardiaTone.warning
                                  : null),
                        ),
                        BentoMetricItem(
                          label: isTaglish ? 'Bilis' : 'Latency',
                          value: '${entry.latencyMs} ms',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Clean Footer Actions
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: [
                  if (onDelete != null)
                    GhostButton(
                      label: isTaglish ? 'Burahin' : 'Delete',
                      leadingIcon: 'trash',
                      destructive: true,
                      minHeight: 44,
                      onPressed: () async {
                        final confirmed = await showConfirmModal(
                          context: sheetCtx,
                          title: isTaglish
                              ? 'Burahin ang scan na ito?'
                              : 'Delete scan?',
                          message: isTaglish
                              ? 'Mabubura ito kasama ang lokal na preview sa phone mo.'
                              : 'This scan and its local preview will be removed from this device.',
                          confirmLabel: isTaglish ? 'Burahin' : 'Delete',
                          cancelLabel: isTaglish ? 'Kanselahin' : 'Cancel',
                          iconName: 'trash',
                          destructive: true,
                        );
                        if (!confirmed || !sheetCtx.mounted) return;
                        onDelete(entry);
                        Navigator.of(sheetCtx).pop();
                      },
                    ),
                  SecondaryButton(
                    label: isTaglish ? 'Isara' : 'Close',
                    minHeight: 44,
                    fullWidth: false,
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _StandbyRiskMeter extends StatelessWidget {
  const _StandbyRiskMeter({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              label.toUpperCase(),
              style: AppTypography.eyebrow.copyWith(color: palette.muted),
            ),
            Text(
              '--%',
              style: AppTypography.monoScore.copyWith(
                fontSize: 19,
                color: palette.muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: List.generate(10, (index) {
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index < 9 ? 3.5 : 0),
                child: Container(
                  height: 5.5,
                  decoration: BoxDecoration(
                    color: palette.tintStrong,
                    borderRadius: AppRadius.borderPill,
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
