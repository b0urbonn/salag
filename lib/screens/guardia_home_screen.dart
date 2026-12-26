// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Tab 0: **Guardia Home** — Carbon Minimal Black & White protection hub.
/// Opens with a Matte Carbon canopy featuring Guard-Dog branding, Bantay
/// mascot, Settings / Aa+ controls, unified quick-check bar, overlapping
/// Protection Summary card (`Recent` | `Flagged`), Emergency Rescue, and
/// Learn & Scam Spotter.
class GuardiaHomeScreen extends StatefulWidget {
  const GuardiaHomeScreen({
    super.key,
    required this.settings,
    required this.recentHistory,
    required this.historyCount,
    required this.callGuardActive,
    required this.callGuardAlert,
    required this.smsFlaggedCount,
    required this.aiEngineLabel,
    required this.onToggleBigText,
    required this.onOpenHistory,
    required this.onOpenSettings,
    required this.onSelectTab,
    required this.onOpenResult,
    required this.onOpenEmergencyRescue,
    required this.onOpenLearn,
    required this.onScanText,
    this.webGuardActive = false,
    this.webGuardBlockedCount = 0,
    this.onOpenWebGuard,
  });

  final AppSettings settings;
  final List<AnalysisResult> recentHistory;
  final int historyCount;
  final bool callGuardActive;
  final bool callGuardAlert;
  final int smsFlaggedCount;
  final String aiEngineLabel;
  final VoidCallback onToggleBigText;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<AnalysisResult> onOpenResult;
  final VoidCallback onOpenEmergencyRescue;
  final VoidCallback onOpenLearn;
  final ValueChanged<String> onScanText;
  final bool webGuardActive;
  final int webGuardBlockedCount;
  final VoidCallback? onOpenWebGuard;

  @override
  State<GuardiaHomeScreen> createState() => _GuardiaHomeScreenState();
}

class _GuardiaHomeScreenState extends State<GuardiaHomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _dotsController;
  late final AnimationController _shimmerController;
  final TextEditingController _scanController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      if (_dotsController.isAnimating) _dotsController.stop();
      if (_shimmerController.isAnimating) _shimmerController.stop();
    } else {
      if (!_dotsController.isAnimating) _dotsController.repeat();
      if (!_shimmerController.isAnimating) _shimmerController.repeat();
    }
  }

  @override
  void dispose() {
    _dotsController.dispose();
    _shimmerController.dispose();
    _scanController.dispose();
    super.dispose();
  }

  void _submitScan() {
    final text = _scanController.text.trim();
    if (text.isEmpty) return;
    _scanController.clear();
    widget.onScanText(text);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;

    final visibleFeed = widget.recentHistory
        .take(3)
        .toList(growable: false);

    final statusTitle = widget.callGuardAlert
        ? (isTl ? 'May deepfake alert' : 'Deepfake alert active')
        : (isTl ? 'Nakaantabay si Guardia' : 'Guardia is watching');

    final nick = widget.settings.nickname.trim();
    final hour = DateTime.now().hour;
    final greetingBase = isTl
        ? (hour < 12
            ? 'Magandang umaga'
            : hour < 18
                ? 'Magandang hapon'
                : 'Magandang gabi')
        : (hour < 12
            ? 'Good morning'
            : hour < 18
                ? 'Good afternoon'
                : 'Good evening');
    final greeting = nick.isEmpty
        ? '$greetingBase!'
        : '$greetingBase, $nick!';

    final lastSpace = statusTitle.lastIndexOf(' ');
    final statusPrefix =
        lastSpace > 0 ? statusTitle.substring(0, lastSpace + 1) : '';
    final statusWord =
        lastSpace > 0 ? statusTitle.substring(lastSpace + 1) : statusTitle;

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: FloatingPillNav.bottomClearance(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Matte Carbon Hero Canopy
          GuardiaHeroCanopy(
            solidColor: const Color(0xFF141417),
            showRadarRings: false,
            bottomRadius: 28,
            includeSafeAreaTop: true,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 34),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top bar: streak badge (left) + Aa+ + Settings (rightmost)
                    Row(
                      children: [
                        if (widget.settings.streakDays > 0) ...[
                          _StreakBadge(
                            days: widget.settings.streakDays,
                            openDates: widget.settings.openDates,
                          ),
                          const SizedBox(width: 4),
                        ],
                        const Spacer(),
                        _CanopyAaPill(
                          enabled: widget.settings.bigTextMode,
                          hapticsEnabled: haptics,
                          onTap: widget.onToggleBigText,
                        ),
                        const SizedBox(width: 8),
                        _CanopyIconButton(
                          iconName: 'settings',
                          tooltip: strings.tabSettings,
                          hapticsEnabled: haptics,
                          onTap: widget.onOpenSettings,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Hero status + quick actions
                    StaggeredBlurReveal(
                      index: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting.toUpperCase(),
                            style: AppTypography.eyebrow.copyWith(
                              fontSize: 12.5,
                              color: GuardiaHeroCanopy.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              const GuardiaBrandMark(size: 30),
                              const SizedBox(width: 8),
                              Expanded(
                                child: AnimatedBuilder(
                                  animation: Listenable.merge(
                                    [_dotsController, _shimmerController],
                                  ),
                                  builder: (context, _) {
                                    final reduceMotion = MediaQuery
                                        .disableAnimationsOf(context);
                                    final dotCount = reduceMotion
                                        ? 3
                                        : (_dotsController.value * 3)
                                                .floor() +
                                            1;
                                    final baseStyle = AppTypography.body
                                        .copyWith(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                      letterSpacing: -0.3,
                                      color: GuardiaHeroCanopy.ink,
                                    );
                                    final sweep = reduceMotion
                                        ? 0.5
                                        : _shimmerController.value;
                                    double clampStop(double v) =>
                                        v.clamp(0.0, 1.0);
                                    return Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: statusPrefix,
                                            style: baseStyle,
                                          ),
                                          WidgetSpan(
                                            alignment:
                                                PlaceholderAlignment.baseline,
                                            baseline: TextBaseline.alphabetic,
                                            child: ShaderMask(
                                              shaderCallback: (rect) {
                                                return LinearGradient(
                                                  begin: Alignment.centerLeft,
                                                  end: Alignment.centerRight,
                                                  colors: const [
                                                    GuardiaHeroCanopy.ink,
                                                    Color(0xFFFF6B6B),
                                                    Color(0xFFD91E2A),
                                                    Color(0xFFFF6B6B),
                                                    GuardiaHeroCanopy.ink,
                                                  ],
                                                  stops: [
                                                    clampStop(sweep - 0.28),
                                                    clampStop(sweep - 0.12),
                                                    clampStop(sweep),
                                                    clampStop(sweep + 0.12),
                                                    clampStop(sweep + 0.28),
                                                  ],
                                                ).createShader(rect);
                                              },
                                              blendMode: BlendMode.srcIn,
                                              child: Text(
                                                statusWord,
                                                style: baseStyle,
                                              ),
                                            ),
                                          ),
                                          TextSpan(
                                            text: '.' * dotCount,
                                            style: baseStyle,
                                          ),
                                        ],
                                      ),
                                    );
                                  },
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
          ),

          // Body Content
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 2. Quick paste-to-scan field
                    StaggeredBlurReveal(
                      index: 1,
                      child: _HomeScanBar(
                        controller: _scanController,
                        isTaglish: isTl,
                        hapticsEnabled: haptics,
                        onSubmit: _submitScan,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 3. Web Guard + Emergency Rescue + Learn & Spotter Rows
                    StaggeredBlurReveal(
                      index: 2,
                      child: Column(
                        children: [
                          _HomeUtilityRow(
                            iconName: 'globe',
                            tone: widget.webGuardActive
                                ? GuardiaTone.success
                                : GuardiaTone.brand,
                            title: 'Web Guard',
                            badgeLabel: widget.webGuardActive
                                ? (isTl ? 'AKTIBO' : 'ACTIVE')
                                : null,
                            badgeTone: GuardiaTone.success,
                            subtitle: widget.webGuardActive
                                ? (widget.webGuardBlockedCount > 0
                                    ? (isTl
                                        ? 'Aktibo · ${widget.webGuardBlockedCount} na-block'
                                        : 'Active · ${widget.webGuardBlockedCount} blocked')
                                    : (isTl
                                        ? 'Aktibo · On-device DNS website blocker'
                                        : 'Active · On-device DNS website blocker'))
                                : (isTl
                                    ? 'I-block ang nakaka-distract, sugal, at scam websites'
                                    : 'Block distracting, gambling & scam websites'),
                            hapticsEnabled: haptics,
                            onTap: widget.onOpenWebGuard ?? () {},
                          ),
                          const SizedBox(height: 10),
                          _HomeUtilityRow(
                            iconName: 'shield-alert',
                            tone: GuardiaTone.danger,
                            title: isTl
                                ? 'Na-click ang link o nakapagpadala ng pera?'
                                : 'Already clicked or sent money?',
                            subtitle: isTl
                                ? 'Emergency rescue checklist at opisyal na PH hotlines'
                                : 'Step-by-step emergency rescue & verified hotlines',
                            hapticsEnabled: haptics,
                            onTap: widget.onOpenEmergencyRescue,
                          ),
                          const SizedBox(height: 10),
                          _HomeUtilityRow(
                            iconName: 'book-open',
                            tone: GuardiaTone.neutral,
                            title: isTl
                                ? 'Scam Playbooks at Spotter Quiz'
                                : 'Learn & Scam Spotter',
                            subtitle: isTl
                                ? 'Mga karaniwang modus sa Pilipinas at 10-question drill'
                                : 'Common PH scam playbooks & 10-question drill',
                            hapticsEnabled: haptics,
                            onTap: widget.onOpenLearn,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 4. Recent Activity Card
                    StaggeredBlurReveal(
                      index: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          EditorialSectionHeader(
                            title: strings.recentChecksLabel,
                            count: widget.recentHistory.length,
                            actionLabel: strings.viewAll,
                            onAction: widget.onOpenHistory,
                          ),
                          const SizedBox(height: 8),
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 192),
                              child: visibleFeed.isEmpty
                                  ? Center(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 24,
                                        ),
                                        child: Text(
                                          isTl
                                              ? 'Wala pang recent checks.'
                                              : 'No recent checks yet.',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.meta.copyWith(
                                            color: palette.muted,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (var i = 0;
                                            i < visibleFeed.length;
                                            i++) ...[
                                          if (i > 0)
                                            Divider(
                                              height: 1,
                                              indent: 58,
                                              color: palette.line,
                                            ),
                                          _HomeHistoryRow(
                                            item: visibleFeed[i],
                                            strings: strings,
                                            onTap: () => widget.onOpenResult(
                                              visibleFeed[i],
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

class _CanopyIconButton extends StatelessWidget {
  const _CanopyIconButton({
    required this.iconName,
    required this.tooltip,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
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
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: PixelIcon(iconName, size: 20, color: GuardiaHeroCanopy.ink),
        ),
      ),
    );
  }
}

/// Daily-open streak badge shown on the left of the Home canopy top bar.
/// Tapping pops out a Sun–Sat week view of opened days.
class _StreakBadge extends StatelessWidget {
  const _StreakBadge({required this.days, required this.openDates});

  final int days;
  final List<String> openDates;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<void>(
      tooltip: '$days day streak',
      position: PopupMenuPosition.under,
      offset: const Offset(-8, 10),
      color: const Color(0xFF1A1B1F),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (context) => [
        PopupMenuItem<void>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: _StreakWeekView(days: days, openDates: openDates),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PixelIcon(
              'flame',
              size: 30,
              color: Color(0xFFF5B942),
            ),
            const SizedBox(width: 6),
            Text(
              '$days',
              style: AppTypography.label.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: GuardiaHeroCanopy.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pop-out card listing this week's days (Sun–Sat) with open-day flames.
class _StreakWeekView extends StatelessWidget {
  const _StreakWeekView({required this.days, required this.openDates});

  final int days;
  final List<String> openDates;

  static const _dayLabels = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sunday = today.subtract(Duration(days: today.weekday % 7));
    String key(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    return Container(
      width: 240,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PixelIcon('flame', size: 16, color: Color(0xFFF5B942)),
              const SizedBox(width: 6),
              Text(
                '$days day streak',
                style: AppTypography.label.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (i) {
              final date = sunday.add(Duration(days: i));
              final active = openDates.contains(key(date));
              final isToday = date == today;
              return Column(
                children: [
                  PixelIcon(
                    'flame',
                    size: 15,
                    color: active
                        ? const Color(0xFFF5B942)
                        : Colors.white.withValues(alpha: 0.18),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _dayLabels[i],
                    style: AppTypography.meta.copyWith(
                      fontSize: 10.5,
                      fontWeight:
                          isToday ? FontWeight.w800 : FontWeight.w500,
                      color: isToday
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _CanopyAaPill extends StatelessWidget {
  const _CanopyAaPill({
    required this.enabled,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final bool enabled;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      semanticLabel: enabled ? 'Large text on' : 'Large text off',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Text(
          'Aa+',
          style: AppTypography.label.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: GuardiaHeroCanopy.ink,
          ),
        ),
      ),
    );
  }
}

class _HomeHistoryRow extends StatelessWidget {
  const _HomeHistoryRow({
    required this.item,
    required this.strings,
    required this.onTap,
  });

  final AnalysisResult item;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final riskPalette = RiskPalette.of(item.riskLevel, palette);
    final tone = switch (item.riskLevel) {
      RiskLevel.high => GuardiaTone.danger,
      RiskLevel.medium => GuardiaTone.warning,
      RiskLevel.low => GuardiaTone.success,
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            TintedIconBadge(
              iconName: riskPalette.iconName,
              size: 36,
              iconSize: 16,
              radius: 10,
              tone: tone,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.previewSnippet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label.copyWith(
                      fontSize: 14,
                      color: palette.ink,
                    ),
                  ),
                  Text(
                    strings.riskTitle(item.riskLevel),
                    style: AppTypography.meta.copyWith(
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                color: riskPalette.tint,
                borderRadius: AppRadius.borderPill,
              ),
              child: Text(
                '${item.score}',
                style: AppTypography.monoSmall.copyWith(
                  color: riskPalette.accent,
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

class _HomeUtilityRow extends StatelessWidget {
  const _HomeUtilityRow({
    required this.iconName,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.hapticsEnabled,
    required this.onTap,
    this.badgeLabel,
    this.badgeTone = GuardiaTone.success,
  });

  final String iconName;
  final GuardiaTone tone;
  final String title;
  final String subtitle;
  final bool hapticsEnabled;
  final VoidCallback onTap;
  final String? badgeLabel;
  final GuardiaTone badgeTone;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (badgeFg, badgeBg) = switch (badgeTone) {
      GuardiaTone.success => (palette.riskLow, palette.riskLowTint),
      GuardiaTone.danger => (palette.riskHigh, palette.riskHighTint),
      GuardiaTone.warning => (palette.riskMedium, palette.riskMediumTint),
      _ => (palette.inkSoft, palette.tint),
    };

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            TintedIconBadge(
              iconName: iconName,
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
                  Wrap(
                    spacing: 7,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: AppTypography.label.copyWith(
                          fontSize: 14.5,
                          color: palette.ink,
                        ),
                      ),
                      if (badgeLabel != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: AppRadius.borderPill,
                          ),
                          child: Text(
                            badgeLabel!,
                            style: AppTypography.monoSmall.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: badgeFg,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12.5,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            PixelIcon('chevron-right', size: 16, color: palette.muted),
          ],
        ),
      ),
    );
  }
}

/// Paste-to-scan field: drop suspicious text/link here and tap the scan
/// button to run it through Scam Check immediately.
class _HomeScanBar extends StatelessWidget {
  const _HomeScanBar({
    required this.controller,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 3,
              maxLines: 3,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSubmit(),
              style: AppTypography.body.copyWith(
                fontSize: 16.5,
                color: palette.ink,
              ),
              decoration: InputDecoration(
                hintText: isTaglish
                    ? 'I-paste ang kahina-hinalang text o link...'
                    : 'Paste a suspicious text or link...',
                hintStyle: AppTypography.bodyMuted.copyWith(
                  fontSize: 15.5,
                  color: palette.muted,
                ),
                isDense: true,
                filled: true,
                fillColor: palette.canvas,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: palette.line, width: 1),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: palette.line, width: 1),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide(color: palette.brand, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          SpringButton(
            onPressed: onSubmit,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: isTaglish ? 'I-scan' : 'Scan',
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: palette.brandTint,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: PixelIcon(
                'text-scan-ai',
                size: 23,
                color: palette.brand,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

