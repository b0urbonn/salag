import 'dart:io';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'confirm_modal.dart';
import 'pixel_icon.dart';
import 'spring_button.dart';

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
  });

  final String label;
  final String shortBadge;
  final String guidance;
  final Color accent;
  final Color tint;
  final Color border;
  final String iconName;
  final bool hasReading;

  static CallGuardVerdictMeta resolve({
    required String verdict,
    required AppPalette palette,
    required bool isTaglish,
    required bool isLiveRunning,
  }) {
    return switch (verdict) {
      'deepfake_alert' => CallGuardVerdictMeta(
          label: isTaglish ? 'Senyales ng Deepfake' : 'Deepfake Signs',
          shortBadge: isTaglish ? 'DEEPFAKE' : 'DEEPFAKE',
          guidance: isTaglish
              ? 'May nakitang senyales ng pekeng mukha. Subukan ang live test sa ibaba.'
              : 'Synthetic facial patterns detected. Try a live caller test below.',
          accent: palette.riskHigh,
          tint: palette.riskHighTint,
          border: palette.riskHighBorder,
          iconName: 'shield-alert',
          hasReading: true,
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
            ),
    };
  }
}

/// Annotated Face Detection & Capture Region Visualizer.
///
/// Renders either the local preview image (`previewImagePath` if on disk) or a
/// clean aspect-accurate dark radar viewport frame, overlaid with:
/// - a subtle dashed 1.55x analysis ROI (`cropBox`),
/// - color-coded corner brackets around the detected face (`faceBox`),
/// - a floating mini verdict pill anchored cleanly above/inside the face box,
/// - or a centered scan reticle when no face is detected.
///
/// Below the frame, displays the spatial `regionLabel` and `captureScope` pill.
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

  Color _verdictAccent(AppPalette palette) {
    return switch (verdict) {
      'deepfake_alert' => palette.riskHigh,
      'caution' => palette.riskMedium,
      'natural' => palette.riskLow,
      _ => palette.brand,
    };
  }

  File? _resolvePreviewFile() {
    final path = previewImagePath?.trim();
    if (path == null || path.isEmpty) return null;
    try {
      final file = File(path);
      if (file.existsSync()) return file;
    } catch (_) {
      // Safe fallback to radar frame.
    }
    return null;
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
    final accent = _verdictAccent(palette);
    final previewFile = _resolvePreviewFile();
    final hasValidFaceBox =
        faceDetected && faceBox != null && faceBox!.isValid;
    final hasValidCropBox = cropBox != null && cropBox!.isValid;

    final rawRatio = (imageWidth > 0 && imageHeight > 0)
        ? imageWidth / imageHeight
        : 0.78;
    final stageRatio = rawRatio.clamp(0.55, 1.6);
    final innerRatio = rawRatio.clamp(0.42, 2.2);

    const frameBg = Color(0xFF0E1412);
    final effectiveRegionLabel = _resolvedRegionLabel();
    final trimmedScope = captureScope.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 320.0;
            final stageHeight =
                math.min(maxHeight, maxW / stageRatio).clamp(136.0, maxHeight);

            return ClipRRect(
              borderRadius: AppRadius.borderMd,
              child: Container(
                width: maxW,
                height: stageHeight,
                decoration: BoxDecoration(
                  color: frameBg,
                  borderRadius: AppRadius.borderMd,
                  border: Border.all(
                    color: palette.isDark ? palette.lineStrong : palette.line,
                    width: palette.cardBorderWidth,
                  ),
                ),
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: innerRatio,
                  child: LayoutBuilder(
                    builder: (context, innerConstraints) {
                      final vw = innerConstraints.maxWidth;
                      final vh = innerConstraints.maxHeight;

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          if (previewFile != null)
                            Image.file(
                              previewFile,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                              filterQuality: FilterQuality.medium,
                              errorBuilder: (_, _, _) =>
                                  _RadarViewportBackground(
                                accentColor: accent,
                                isDetected: faceDetected,
                              ),
                            )
                          else
                            _RadarViewportBackground(
                              accentColor: accent,
                              isDetected: faceDetected,
                            ),

                          // Precision dashed ROI + color-coded face brackets
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _FaceRegionPainter(
                                faceBox: hasValidFaceBox ? faceBox : null,
                                cropBox: hasValidCropBox ? cropBox : null,
                                faceDetected: faceDetected,
                                accentColor: accent,
                              ),
                            ),
                          ),

                          // Floating mini badge anchored above/inside faceBox
                          if (hasValidFaceBox)
                            _buildFloatingFacePill(
                              vw: vw,
                              vh: vh,
                              box: faceBox!,
                              accent: accent,
                            )
                          else if (!faceDetected)
                            Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: 1.25,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC101614),
                                        borderRadius: AppRadius.borderPill,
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
                                                .withValues(alpha: 0.88),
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
                                            style: AppTypography.monoSmall
                                                .copyWith(
                                              fontSize: 11,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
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
            );
          },
        ),
        if (showMetadataStrip) ...[
          const SizedBox(height: 8),
          _MetadataStrip(
            regionLabel: effectiveRegionLabel,
            captureScope: trimmedScope,
            accentColor: faceDetected ? accent : palette.muted,
            isLive: isLive,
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
    const pillHeight = 20.0;
    final bool placeAbove = topPx >= pillHeight + 6;
    final double pillTop = placeAbove
        ? (topPx - pillHeight - 4).clamp(4.0, math.max(4.0, vh - pillHeight - 4))
        : (topPx + 5).clamp(4.0, math.max(4.0, vh - pillHeight - 4));
    final alignX = ((box.centerX * 2) - 1).clamp(-0.92, 0.92);

    return Positioned(
      top: pillTop,
      left: 4,
      right: 4,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment(alignX, 0),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xE60D1311),
                  borderRadius: AppRadius.borderPill,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.85),
                    width: 1,
                  ),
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
  });

  final String regionLabel;
  final String captureScope;
  final Color accentColor;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;

    final regionWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: accentColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            regionLabel,
            maxLines: textScale > 1.45 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.meta.copyWith(
              fontSize: 12.5,
              color: palette.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    final Widget? scopePill = captureScope.isEmpty
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: palette.tint,
              borderRadius: AppRadius.borderPill,
              border: palette.showDefaultCardBorder
                  ? Border.all(
                      color: palette.line,
                      width: palette.cardBorderWidth,
                    )
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixelIcon(
                  isLive ? 'video' : 'camera',
                  size: 11.5,
                  color: palette.muted,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    captureScope,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 10.5,
                      letterSpacing: 0.1,
                      color: palette.muted,
                    ),
                  ),
                ),
              ],
            ),
          );

    if (scopePill == null) {
      return regionWidget;
    }

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          regionWidget,
          scopePill,
        ],
      ),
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
    final bgPaint = Paint()..color = const Color(0xFF131B18);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Subtle viewfinder thirds grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1.0;

    for (var i = 1; i <= 2; i++) {
      final x = size.width * (i / 3);
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Subtle outer viewfinder frame hairline
    final framePaint = Paint()
      ..color = (isDetected ? accentColor : Colors.white).withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRect(
      Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1),
      framePaint,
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

    // 1. Subtle dim scrim outside the 1.55x analyzed ROI + dashed ROI outline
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
          Paint()..color = Colors.black.withValues(alpha: 0.22),
        );
      }

      _drawDashedRect(
        canvas,
        cropRect,
        Paint()
          ..color = Colors.white.withValues(alpha: faceDetected ? 0.62 : 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    // 2. Detected face box: subtle tint + crisp color-coded corner brackets
    if (faceDetected && faceBox != null && faceBox!.isValid) {
      final faceRect = _toRect(faceBox!, size);

      canvas.drawRRect(
        RRect.fromRectAndRadius(faceRect, const Radius.circular(4)),
        Paint()..color = accentColor.withValues(alpha: 0.08),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(faceRect, const Radius.circular(4)),
        Paint()
          ..color = accentColor.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      final bracketLen =
          (math.min(faceRect.width, faceRect.height) * 0.26).clamp(8.0, 22.0);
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
      // Subtle centered scan reticle when no face is found
      final side = math.min(size.width, size.height) * 0.48;
      final reticleRect = Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: side,
        height: side,
      );
      final bracketLen = (side * 0.22).clamp(8.0, 18.0);
      _drawCornerBrackets(
        canvas,
        reticleRect,
        bracketLen,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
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

  void _drawDashedRect(Canvas canvas, Rect rect, Paint paint) {
    const dash = 5.0;
    const gap = 4.0;
    final path = Path()..addRect(rect);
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
/// available on disk, or a crisp icon badge otherwise.
class FaceRegionThumbnail extends StatelessWidget {
  const FaceRegionThumbnail({
    super.key,
    required this.entry,
    this.size = 52,
  });

  final CallGuardHistoryEntry entry;
  final double size;

  File? _resolveFile() {
    final path = entry.previewImagePath?.trim();
    if (path == null || path.isEmpty) return null;
    try {
      final f = File(path);
      if (f.existsSync()) return f;
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final meta = CallGuardVerdictMeta.resolve(
      verdict: entry.verdict,
      palette: palette,
      isTaglish: false,
      isLiveRunning: false,
    );
    final file = _resolveFile();

    if (file == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: meta.tint,
          borderRadius: AppRadius.borderSm,
          border: Border.all(
            color: meta.border,
            width: palette.cardBorderWidth,
          ),
        ),
        alignment: Alignment.center,
        child: PixelIcon(
          entry.isLiveCall ? 'video' : 'camera',
          size: size * 0.42,
          color: meta.accent,
        ),
      );
    }

    return ClipRRect(
      borderRadius: AppRadius.borderSm,
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFF0E1412),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(
              file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: meta.tint,
                alignment: Alignment.center,
                child: PixelIcon(
                  entry.isLiveCall ? 'video' : 'camera',
                  size: size * 0.42,
                  color: meta.accent,
                ),
              ),
            ),
            if (entry.faceDetected &&
                entry.faceBox != null &&
                entry.faceBox!.isValid)
              Positioned.fill(
                child: CustomPaint(
                  painter: _MiniFaceBoxPainter(
                    faceBox: entry.faceBox!,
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
                  color: const Color(0xCC0D1311),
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
  }
}

class _MiniFaceBoxPainter extends CustomPainter {
  const _MiniFaceBoxPainter({
    required this.faceBox,
    required this.color,
  });

  final NormalizedRectBox faceBox;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(
      (faceBox.left * size.width).clamp(2.0, size.width - 4.0),
      (faceBox.top * size.height).clamp(2.0, size.height - 4.0),
      (faceBox.right * size.width).clamp(4.0, size.width - 2.0),
      (faceBox.bottom * size.height).clamp(4.0, size.height - 2.0),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(2.5)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniFaceBoxPainter oldDelegate) {
    return oldDelegate.faceBox != faceBox || oldDelegate.color != color;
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
  final base = isTaglish ? 'Live Call Guard' : 'Live Call Guard';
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

/// Shared detail bottom sheet for viewing a persisted [CallGuardHistoryEntry],
/// complete with [FaceRegionOverlay], verdict metrics, and Delete confirmation.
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
    backgroundColor: palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
      final filledSegments = (!meta.hasReading || syntheticPct == 0)
          ? 0
          : (syntheticPct / 10).ceil().clamp(1, 10);

      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetPalette.lineStrong,
                    borderRadius: AppRadius.borderPill,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: meta.tint,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: PixelIcon(
                      meta.iconName,
                      size: 19,
                      color: meta.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatCallGuardSourceTitle(
                            entry,
                            isTaglish: isTaglish,
                          ),
                          style: AppTypography.title.copyWith(
                            color: sheetPalette.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${meta.label}${meta.hasReading ? ' · $syntheticPct%' : ''}',
                          style: AppTypography.meta.copyWith(
                            color: meta.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Annotated Face Box & Capture Region visualizer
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
                maxHeight: 240,
              ),
              const SizedBox(height: 14),

              // Guidance + 10-segment meter
              Text(
                meta.guidance,
                style: AppTypography.meta.copyWith(
                  fontSize: 13,
                  color: sheetPalette.muted,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: List.generate(10, (index) {
                  final isFilled = index < filledSegments;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < 9 ? 4 : 0),
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: isFilled
                              ? meta.accent
                              : meta.accent.withValues(alpha: 0.18),
                          borderRadius: AppRadius.borderPill,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),

              // 3-stat mono strip
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: sheetPalette.canvas,
                  borderRadius: AppRadius.borderMd,
                  border: sheetPalette.showDefaultCardBorder
                      ? Border.all(
                          color: sheetPalette.line,
                          width: sheetPalette.cardBorderWidth,
                        )
                      : null,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _DetailStat(
                        value: '${entry.faceDeepfakePercent}%',
                        label: 'Face Deepfake',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DetailStat(
                        value: '${entry.aiVideoPercent}%',
                        label: 'AI Video',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DetailStat(
                        value: '${entry.latencyMs} ms',
                        label: isTaglish ? 'Bilis' : 'Latency',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Actions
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

class _DetailStat extends StatelessWidget {
  const _DetailStat({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTypography.mono.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTypography.meta.copyWith(
            fontSize: 11.5,
            color: palette.muted,
          ),
        ),
      ],
    );
  }
}
