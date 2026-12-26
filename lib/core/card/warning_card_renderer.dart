import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/scam_models.dart';

/// Locally renders a high-resolution PNG warning card (1080x1350) directly
/// using dart:ui Canvas — zero network, zero personal data, 100% deterministic.
class WarningCardRenderer {
  const WarningCardRenderer();

  static const int cardWidth = 1080;
  static const int cardHeight = 1350;

  static const ui.Color _canvasBg = ui.Color(0xFFF3F5F3);
  static const ui.Color _surfaceBg = ui.Color(0xFFFFFFFF);
  static const ui.Color _cardHairline = ui.Color(0xFFE6E6EA);
  static const ui.Color _dividerLine = ui.Color(0xFFEBEBEF);
  static const ui.Color _bulletCardBg = ui.Color(0xFFF6F6F7);
  static const ui.Color _bulletCardBorder = ui.Color(0xFFE6E6EA);
  static const ui.Color _pillBg = ui.Color(0xFFEFEFF2);
  static const ui.Color _pillBorder = ui.Color(0xFFDADAE0);
  static const ui.Color _brandTeal = ui.Color(0xFFD91E2A);
  static const ui.Color _ink = ui.Color(0xFF0E0E11);
  static const ui.Color _bodyInk = ui.Color(0xFF1F1F24);
  static const ui.Color _mutedInk = ui.Color(0xFF5D5D66);
  static const ui.Color _footerMetaInk = ui.Color(0xFF6B6B74);
  static const ui.Color _calloutEyebrow = ui.Color(0xFFFF8A93);
  static const ui.Color _calloutSubtitle = ui.Color(0xFFD2D2D8);

  Future<Uint8List> renderPng(WarningCardPayload payload) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, cardWidth.toDouble(), cardHeight.toDouble()),
    );

    _paintCard(canvas, payload);

    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(cardWidth, cardHeight);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Failed to encode Warning Card PNG bytes.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  void _paintCard(ui.Canvas canvas, WarningCardPayload payload) {
    final theme = _RiskPalette.fromLevel(payload.riskLevel);
    const width = 1080.0;
    const height = 1350.0;

    // 1. Tinted sage-white outer canvas.
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, width, height),
      ui.Paint()..color = _canvasBg,
    );

    // 2. Crisp white main card with whisper shadow + 1.5px hairline.
    const cardRect = ui.Rect.fromLTWH(48, 48, width - 96, height - 96);
    final cardRRect = ui.RRect.fromRectAndRadius(
      cardRect,
      const ui.Radius.circular(36),
    );

    final shadowPaint = ui.Paint()
      ..color = const ui.Color(0x12101613)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 22);
    canvas.drawRRect(cardRRect.shift(const ui.Offset(0, 10)), shadowPaint);

    canvas.drawRRect(cardRRect, ui.Paint()..color = _surfaceBg);
    canvas.drawRRect(
      cardRRect,
      ui.Paint()
        ..color = _cardHairline
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    const contentLeft = 104.0;
    const contentWidth = width - 208.0; // 872px
    const contentRight = contentLeft + contentWidth;

    // 3. Top brand bar: Guardia deflection mark + "GUARDIA" + "OFFLINE SCAM CHECK" pill.
    const topBarTop = 94.0;
    _drawGuardiaMark(
      canvas,
      origin: const ui.Offset(contentLeft, topBarTop),
      size: 56,
      color: _brandTeal,
    );

    final brandParagraph = _buildParagraph(
      text: 'GUARDIA',
      fontFamily: 'InterTight',
      fontSize: 25,
      fontWeight: ui.FontWeight.w800,
      color: _ink,
      letterSpacing: 2.2,
      maxWidth: 340,
      maxLines: 1,
    );
    canvas.drawParagraph(
      brandParagraph,
      ui.Offset(
        contentLeft + 70,
        topBarTop + (56 - brandParagraph.height) / 2,
      ),
    );

    _drawOfflinePill(
      canvas,
      rightEdge: contentRight,
      centerY: topBarTop + 28,
    );

    // Subtle divider below brand bar.
    const dividerY = 176.0;
    canvas.drawLine(
      const ui.Offset(contentLeft, dividerY),
      const ui.Offset(contentRight, dividerY),
      ui.Paint()
        ..color = _dividerLine
        ..strokeWidth = 1.5,
    );

    // 4. Prominent Risk Banner with badge, score, headline, and 10-segment meter.
    const bannerTop = 202.0;
    final bannerBottom = _drawRiskBanner(
      canvas,
      payload: payload,
      theme: theme,
      left: contentLeft,
      top: bannerTop,
      width: contentWidth,
    );

    // 5. Anchor Footer at bottom of white card so spacing stays balanced.
    final cardBottom = cardRect.bottom; // 1302.0
    final footerTop = _drawFooter(
      canvas,
      footerNotice: payload.footerNotice,
      left: contentLeft,
      width: contentWidth,
      bottomEdge: cardBottom - 32,
    );

    // 6. Anchor High-Contrast Near-Black Bottom Action Callout Card above footer.
    final calloutTop = _drawActionCallout(
      canvas,
      payload: payload,
      left: contentLeft,
      width: contentWidth,
      bottomEdge: footerTop - 26,
    );

    // 7. Red Flag Bullet Section in the clean breathing zone between banner & callout.
    _drawRedFlagBullets(
      canvas,
      payload: payload,
      theme: theme,
      left: contentLeft,
      top: bannerBottom + 32,
      bottomLimit: calloutTop - 26,
      width: contentWidth,
    );
  }

  void _drawOfflinePill(
    ui.Canvas canvas, {
    required double rightEdge,
    required double centerY,
  }) {
    final pillText = _buildParagraph(
      text: 'OFFLINE SCAM CHECK',
      fontFamily: 'Inter',
      fontSize: 17,
      fontWeight: ui.FontWeight.w700,
      color: const ui.Color(0xFF28362F),
      letterSpacing: 1.4,
      maxWidth: 320,
      maxLines: 1,
    );

    const dotDiameter = 10.0;
    const dotGap = 10.0;
    const horizontalPad = 20.0;
    const pillHeight = 42.0;

    final pillWidth =
        horizontalPad * 2 + dotDiameter + dotGap + pillText.maxIntrinsicWidth;
    final pillRect = ui.Rect.fromLTWH(
      rightEdge - pillWidth,
      centerY - pillHeight / 2,
      pillWidth,
      pillHeight,
    );
    final pillRRect = ui.RRect.fromRectAndRadius(
      pillRect,
      const ui.Radius.circular(999),
    );

    canvas.drawRRect(pillRRect, ui.Paint()..color = _pillBg);
    canvas.drawRRect(
      pillRRect,
      ui.Paint()
        ..color = _pillBorder
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    canvas.drawCircle(
      ui.Offset(pillRect.left + horizontalPad + dotDiameter / 2, centerY),
      dotDiameter / 2,
      ui.Paint()..color = _brandTeal,
    );

    canvas.drawParagraph(
      pillText,
      ui.Offset(
        pillRect.left + horizontalPad + dotDiameter + dotGap,
        centerY - pillText.height / 2,
      ),
    );
  }

  double _drawRiskBanner(
    ui.Canvas canvas, {
    required WarningCardPayload payload,
    required _RiskPalette theme,
    required double left,
    required double top,
    required double width,
  }) {
    const padX = 36.0;
    const padTop = 36.0;
    const padBottom = 34.0;
    final innerLeft = left + padX;
    final innerWidth = width - padX * 2;
    final clampedScore = payload.score.clamp(0, 100);

    final badgeParagraph = _buildParagraph(
      text: payload.riskBadgeLabel.toUpperCase(),
      fontFamily: 'Inter',
      fontSize: 18,
      fontWeight: ui.FontWeight.w700,
      color: const ui.Color(0xFFFFFFFF),
      letterSpacing: 1.0,
      maxWidth: innerWidth - 180,
      maxLines: 1,
    );

    final scoreParagraph = _buildParagraph(
      text: '$clampedScore/100',
      fontFamily: 'JetBrainsMono',
      fontSize: 25,
      fontWeight: ui.FontWeight.w700,
      color: theme.accent,
      maxWidth: 160,
      maxLines: 1,
      textAlign: ui.TextAlign.right,
    );

    final headlineParagraph = _buildParagraph(
      text: payload.headline,
      fontFamily: 'InterTight',
      fontSize: 41,
      fontWeight: ui.FontWeight.w800,
      color: _ink,
      height: 1.18,
      letterSpacing: -0.4,
      maxWidth: innerWidth,
      maxLines: 2,
      ellipsis: '...',
    );

    final meterLabelLeft = _buildParagraph(
      text: 'ANTAS NG RED FLAGS',
      fontFamily: 'Inter',
      fontSize: 15,
      fontWeight: ui.FontWeight.w700,
      color: _mutedInk,
      letterSpacing: 1.3,
      maxWidth: innerWidth * 0.65,
      maxLines: 1,
    );

    final meterLabelRight = _buildParagraph(
      text: payload.riskLevel.shortLabel,
      fontFamily: 'JetBrainsMono',
      fontSize: 16,
      fontWeight: ui.FontWeight.w700,
      color: theme.accent,
      letterSpacing: 1.0,
      maxWidth: innerWidth * 0.35,
      maxLines: 1,
      textAlign: ui.TextAlign.right,
    );

    const badgeHeight = 42.0;
    const meterHeight = 16.0;
    final bannerHeight = padTop +
        badgeHeight +
        22 +
        headlineParagraph.height +
        26 +
        meterHeight +
        14 +
        meterLabelLeft.height +
        padBottom;

    final bannerRect = ui.Rect.fromLTWH(left, top, width, bannerHeight);
    final bannerRRect = ui.RRect.fromRectAndRadius(
      bannerRect,
      const ui.Radius.circular(28),
    );
    canvas.drawRRect(bannerRRect, ui.Paint()..color = theme.surfaceTint);
    canvas.drawRRect(
      bannerRRect,
      ui.Paint()
        ..color = theme.border
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Row 1: Solid risk badge pill (left) + score readout (right).
    final row1Top = top + padTop;
    final badgeWidth = badgeParagraph.maxIntrinsicWidth + 36;
    final badgeRect = ui.Rect.fromLTWH(
      innerLeft,
      row1Top,
      badgeWidth.clamp(120, innerWidth - 150).toDouble(),
      badgeHeight,
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(badgeRect, const ui.Radius.circular(999)),
      ui.Paint()..color = theme.accent,
    );
    canvas.drawParagraph(
      badgeParagraph,
      ui.Offset(
        badgeRect.left + 18,
        badgeRect.top + (badgeHeight - badgeParagraph.height) / 2,
      ),
    );

    canvas.drawParagraph(
      scoreParagraph,
      ui.Offset(
        innerLeft + innerWidth - scoreParagraph.width,
        row1Top + (badgeHeight - scoreParagraph.height) / 2,
      ),
    );

    // Row 2: Bold headline.
    final headlineTop = row1Top + badgeHeight + 22;
    canvas.drawParagraph(headlineParagraph, ui.Offset(innerLeft, headlineTop));

    // Row 3: Crisp 10-segment risk meter.
    final meterTop = headlineTop + headlineParagraph.height + 26;
    const segmentCount = 10;
    const segmentGap = 10.0;
    final segmentWidth =
        (innerWidth - segmentGap * (segmentCount - 1)) / segmentCount;
    final filledSegments = clampedScore <= 0
        ? 0
        : (clampedScore / 10.0).ceil().clamp(1, segmentCount);

    final filledPaint = ui.Paint()..color = theme.accent;
    final unfilledPaint = ui.Paint()..color = theme.track;

    for (var i = 0; i < segmentCount; i++) {
      final segLeft = innerLeft + i * (segmentWidth + segmentGap);
      final segRRect = ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(segLeft, meterTop, segmentWidth, meterHeight),
        const ui.Radius.circular(8),
      );
      canvas.drawRRect(
        segRRect,
        i < filledSegments ? filledPaint : unfilledPaint,
      );
    }

    // Row 4: Meter caption row.
    final meterCaptionTop = meterTop + meterHeight + 14;
    canvas.drawParagraph(
      meterLabelLeft,
      ui.Offset(innerLeft, meterCaptionTop),
    );
    canvas.drawParagraph(
      meterLabelRight,
      ui.Offset(
        innerLeft + innerWidth - meterLabelRight.width,
        meterCaptionTop,
      ),
    );

    return bannerRect.bottom;
  }

  void _drawRedFlagBullets(
    ui.Canvas canvas, {
    required WarningCardPayload payload,
    required _RiskPalette theme,
    required double left,
    required double top,
    required double bottomLimit,
    required double width,
  }) {
    final bullets = payload.redFlagBullets
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .take(4)
        .toList();

    final eyebrowText = payload.riskLevel == RiskLevel.low
        ? 'PAALALA MULA SA OFFLINE CHECK'
        : 'MGA NAKITANG SENYALES';

    final eyebrow = _buildParagraph(
      text: eyebrowText,
      fontFamily: 'Inter',
      fontSize: 17,
      fontWeight: ui.FontWeight.w700,
      color: _mutedInk,
      letterSpacing: 1.6,
      maxWidth: width,
      maxLines: 1,
    );
    canvas.drawParagraph(eyebrow, ui.Offset(left, top));

    final listTop = top + eyebrow.height + 18;
    final availableHeight = (bottomLimit - listTop).clamp(140.0, 520.0);

    const markerDiameter = 30.0;
    const markerGap = 20.0;
    const rowPadX = 24.0;
    final textWidth = width - rowPadX * 2 - markerDiameter - markerGap;

    // Fit up to 4 bullets in crisp tinted row tiles with generous senior-readable
    // spacing, adapting gracefully if long multi-line bullets need room.
    var fontSize = bullets.length <= 2 ? 28.5 : 26.5;
    var rowPadY = bullets.length <= 2 ? 24.0 : 18.0;
    var itemGap = bullets.length <= 2 ? 18.0 : 14.0;
    var paragraphs = _layoutBullets(bullets, fontSize, textWidth);
    var totalHeight = _measureBulletRowsHeight(paragraphs, rowPadY, itemGap);

    if (totalHeight > availableHeight) {
      fontSize = 24.0;
      rowPadY = 14.0;
      itemGap = 12.0;
      paragraphs = _layoutBullets(bullets, fontSize, textWidth);
      totalHeight = _measureBulletRowsHeight(paragraphs, rowPadY, itemGap);
    }
    if (totalHeight > availableHeight) {
      fontSize = 21.5;
      rowPadY = 11.0;
      itemGap = 10.0;
      paragraphs = _layoutBullets(bullets, fontSize, textWidth);
    }

    var cursorY = listTop;
    for (var i = 0; i < paragraphs.length; i++) {
      final p = paragraphs[i];
      final rowHeight = p.height + rowPadY * 2;
      if (cursorY + rowHeight > bottomLimit + 4) break;

      final rowRRect = ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(left, cursorY, width, rowHeight),
        const ui.Radius.circular(18),
      );
      canvas.drawRRect(rowRRect, ui.Paint()..color = _bulletCardBg);
      canvas.drawRRect(
        rowRRect,
        ui.Paint()
          ..color = _bulletCardBorder
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      final textTop = cursorY + rowPadY;
      final markerCenter = ui.Offset(
        left + rowPadX + markerDiameter / 2,
        cursorY + rowHeight / 2,
      );

      // Clean tinted circular marker with solid accent core.
      canvas.drawCircle(
        markerCenter,
        markerDiameter / 2,
        ui.Paint()..color = theme.surfaceTint,
      );
      canvas.drawCircle(
        markerCenter,
        markerDiameter / 2,
        ui.Paint()
          ..color = theme.border
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(
        markerCenter,
        6.0,
        ui.Paint()..color = theme.accent,
      );

      canvas.drawParagraph(
        p,
        ui.Offset(left + rowPadX + markerDiameter + markerGap, textTop),
      );
      cursorY += rowHeight + itemGap;
    }
  }

  List<ui.Paragraph> _layoutBullets(
    List<String> bullets,
    double fontSize,
    double maxWidth,
  ) {
    return bullets
        .map(
          (text) => _buildParagraph(
            text: text,
            fontFamily: 'Inter',
            fontSize: fontSize,
            fontWeight: ui.FontWeight.w600,
            color: _bodyInk,
            height: 1.38,
            maxWidth: maxWidth,
            maxLines: 2,
            ellipsis: '...',
          ),
        )
        .toList();
  }

  double _measureBulletRowsHeight(
    List<ui.Paragraph> items,
    double rowPadY,
    double gap,
  ) {
    if (items.isEmpty) return 0;
    var total = 0.0;
    for (var i = 0; i < items.length; i++) {
      total += items[i].height + rowPadY * 2;
      if (i < items.length - 1) total += gap;
    }
    return total;
  }

  double _drawActionCallout(
    ui.Canvas canvas, {
    required WarningCardPayload payload,
    required double left,
    required double width,
    required double bottomEdge,
  }) {
    const padX = 36.0;
    const padY = 30.0;
    final innerWidth = width - padX * 2;

    final eyebrow = _buildParagraph(
      text: 'ANO ANG DAPAT GAWIN',
      fontFamily: 'Inter',
      fontSize: 16,
      fontWeight: ui.FontWeight.w700,
      color: _calloutEyebrow,
      letterSpacing: 1.6,
      maxWidth: innerWidth,
      maxLines: 1,
    );

    final primary = _buildParagraph(
      text: payload.primaryWarning,
      fontFamily: 'InterTight',
      fontSize: 34,
      fontWeight: ui.FontWeight.w800,
      color: const ui.Color(0xFFFFFFFF),
      height: 1.24,
      letterSpacing: -0.2,
      maxWidth: innerWidth,
      maxLines: 3,
      ellipsis: '...',
    );

    final secondary = _buildParagraph(
      text: payload.secondaryAction,
      fontFamily: 'Inter',
      fontSize: 21,
      fontWeight: ui.FontWeight.w500,
      color: _calloutSubtitle,
      height: 1.38,
      maxWidth: innerWidth,
      maxLines: 2,
      ellipsis: '...',
    );

    final boxHeight =
        padY + eyebrow.height + 12 + primary.height + 14 + secondary.height + padY;
    final top = bottomEdge - boxHeight;

    final boxRRect = ui.RRect.fromRectAndRadius(
      ui.Rect.fromLTWH(left, top, width, boxHeight),
      const ui.Radius.circular(26),
    );
    canvas.drawRRect(boxRRect, ui.Paint()..color = _ink);

    final innerLeft = left + padX;
    var y = top + padY;
    canvas.drawParagraph(eyebrow, ui.Offset(innerLeft, y));
    y += eyebrow.height + 12;
    canvas.drawParagraph(primary, ui.Offset(innerLeft, y));
    y += primary.height + 14;
    canvas.drawParagraph(secondary, ui.Offset(innerLeft, y));

    return top;
  }

  double _drawFooter(
    ui.Canvas canvas, {
    required String footerNotice,
    required double left,
    required double width,
    required double bottomEdge,
  }) {
    final brandMeta = _buildParagraph(
      text: 'Libre · Walang ads · Android · b0urbonn.github.io',
      fontFamily: 'JetBrainsMono',
      fontSize: 16,
      fontWeight: ui.FontWeight.w500,
      color: _footerMetaInk,
      maxWidth: width,
      maxLines: 1,
      ellipsis: '...',
    );

    const lockSize = 18.0;
    const lockGap = 10.0;
    final notice = _buildParagraph(
      text: footerNotice,
      fontFamily: 'Inter',
      fontSize: 17.5,
      fontWeight: ui.FontWeight.w600,
      color: const ui.Color(0xFF3A4841),
      maxWidth: width - lockSize - lockGap,
      maxLines: 1,
      ellipsis: '...',
    );

    final metaTop = bottomEdge - brandMeta.height;
    final noticeTop = metaTop - 8 - notice.height;

    _drawMiniLockIcon(
      canvas,
      origin: ui.Offset(left, noticeTop + (notice.height - lockSize) / 2),
      size: lockSize,
      color: _brandTeal,
    );
    canvas.drawParagraph(
      notice,
      ui.Offset(left + lockSize + lockGap, noticeTop),
    );
    canvas.drawParagraph(brandMeta, ui.Offset(left, metaTop));

    return noticeTop;
  }

  /// Hand-drawn Guardia rounded-square guard-dog emblem matching `assets/brand/guardia_mark.svg`.
  void _drawGuardiaMark(
    ui.Canvas canvas, {
    required ui.Offset origin,
    required double size,
    required ui.Color color,
  }) {
    final scale = size / 512.0;
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale, scale);

    final path = ui.Path()
      ..fillType = ui.PathFillType.evenOdd
      ..moveTo(140, 24)
      ..cubicTo(48, 24, 24, 48, 24, 140)
      ..lineTo(24, 372)
      ..cubicTo(24, 464, 48, 488, 140, 488)
      ..lineTo(372, 488)
      ..cubicTo(464, 488, 488, 464, 488, 372)
      ..lineTo(488, 140)
      ..cubicTo(488, 48, 464, 24, 372, 24)
      ..close()
      ..moveTo(123.5, 386.8)
      ..cubicTo(127.2, 307.7, 149.3, 241.4, 182.4, 193.6)
      ..lineTo(178.7, 118.2)
      ..cubicTo(178.7, 103.4, 195.3, 97.9, 206.3, 109)
      ..lineTo(261.5, 166)
      ..cubicTo(292.8, 167.8, 320.4, 184.4, 338.8, 217.5)
      ..lineTo(384.8, 224.9)
      ..cubicTo(399.5, 228.6, 405, 243.3, 399.5, 259.8)
      ..cubicTo(392.2, 281.9, 370.1, 298.5, 337, 300.3)
      ..lineTo(307.5, 300.3)
      ..cubicTo(298.3, 327.9, 298.3, 357.4, 305.7, 386.8)
      ..lineTo(248.6, 410.7)
      ..close()
      ..moveTo(268.9, 145.8)
      ..lineTo(291, 110.8)
      ..cubicTo(298.3, 99.8, 313, 105.3, 314.9, 118.2)
      ..lineTo(316.7, 162.3)
      ..cubicTo(300.2, 154, 284.5, 148.5, 268.9, 145.8)
      ..close();

    canvas.drawPath(path, ui.Paint()..color = color);
    canvas.restore();
  }

  void _drawMiniLockIcon(
    ui.Canvas canvas, {
    required ui.Offset origin,
    required double size,
    required ui.Color color,
  }) {
    final s = size / 24.0;
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(s, s);

    final stroke = ui.Paint()
      ..color = color
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;

    // Lock body
    canvas.drawRRect(
      ui.RRect.fromLTRBR(4, 11, 20, 21, const ui.Radius.circular(3)),
      stroke,
    );

    // Lock shackle
    final shackle = ui.Path()
      ..moveTo(8, 11)
      ..lineTo(8, 7.5)
      ..arcToPoint(
        const ui.Offset(16, 7.5),
        radius: const ui.Radius.circular(4),
      )
      ..lineTo(16, 11);
    canvas.drawPath(shackle, stroke);

    canvas.restore();
  }

  ui.Paragraph _buildParagraph({
    required String text,
    required String fontFamily,
    required double fontSize,
    required ui.FontWeight fontWeight,
    required ui.Color color,
    required double maxWidth,
    double? height,
    double? letterSpacing,
    int? maxLines,
    String? ellipsis,
    ui.TextAlign textAlign = ui.TextAlign.left,
  }) {
    final style = ui.ParagraphStyle(
      textAlign: textAlign,
      maxLines: maxLines,
      ellipsis: ellipsis,
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
    );

    final builder = ui.ParagraphBuilder(style)
      ..pushStyle(
        ui.TextStyle(
          color: color,
          fontFamily: fontFamily,
          fontSize: fontSize,
          fontWeight: fontWeight,
          height: height,
          letterSpacing: letterSpacing,
          fontFeatures: fontFamily == 'JetBrainsMono'
              ? const [ui.FontFeature.tabularFigures()]
              : null,
        ),
      )
      ..addText(text);

    final paragraph = builder.build()
      ..layout(ui.ParagraphConstraints(width: maxWidth));
    return paragraph;
  }
}

class _RiskPalette {
  const _RiskPalette({
    required this.accent,
    required this.surfaceTint,
    required this.border,
    required this.track,
  });

  final ui.Color accent;
  final ui.Color surfaceTint;
  final ui.Color border;
  final ui.Color track;

  factory _RiskPalette.fromLevel(RiskLevel level) {
    switch (level) {
      case RiskLevel.high:
        return const _RiskPalette(
          accent: ui.Color(0xFFC62828),
          surfaceTint: ui.Color(0xFFFDECEC),
          border: ui.Color(0xFFF6C5C5),
          track: ui.Color(0xFFF2D2D2),
        );
      case RiskLevel.medium:
        return const _RiskPalette(
          accent: ui.Color(0xFFB45309),
          surfaceTint: ui.Color(0xFFFEF4E4),
          border: ui.Color(0xFFF5D8A8),
          track: ui.Color(0xFFEEDCC0),
        );
      case RiskLevel.low:
        return const _RiskPalette(
          accent: ui.Color(0xFF0B6E5C),
          surfaceTint: ui.Color(0xFFE2F3EF),
          border: ui.Color(0xFFBBE2D9),
          track: ui.Color(0xFFC6E4DD),
        );
    }
  }
}
