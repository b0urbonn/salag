// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

/// Tab 0: **Guardia Home** — Focused 3-zone Carbon Minimal protection hub.
/// - Zone 1 (Top ~40% Matte Carbon canopy): Streak, Aa+, Settings, live shield
///   pulse pill, `Guardia is watching...`, and fixed 3-line 1-tap composer
///   (`Paste`, screenshot picker, and smart-state Scan button).
/// - Zone 2 (Middle 2x2 Bento Grid): Live Shields (`Web Guard`,
///   `Adware Cleaner`) + Priority Rescue (`Emergency Rescue`) & `Learn & Spotter`.
/// - Zone 3 (Bottom Feed): Immediately visible `RECENT CHECKS`.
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
    this.unreadAlertCount = 0,
    this.onOpenAlerts,
    this.webGuardActive = false,
    this.webGuardBlockedCount = 0,
    this.webGuardIsDirectEdition = false,
    this.callBlockActive = false,
    this.smsShieldActive = false,
    this.onOpenWebGuard,
    this.onOpenAdwareGuard,
    this.onScanImage,
  });

  final AppSettings settings;
  final List<AnalysisResult> recentHistory;
  final int historyCount;
  final bool callGuardActive;
  final bool callGuardAlert;
  final int smsFlaggedCount;
  final int unreadAlertCount;
  final String aiEngineLabel;
  final VoidCallback onToggleBigText;
  final VoidCallback onOpenHistory;
  final VoidCallback? onOpenAlerts;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<AnalysisResult> onOpenResult;
  final VoidCallback onOpenEmergencyRescue;
  final VoidCallback onOpenLearn;
  final ValueChanged<String> onScanText;
  final bool webGuardActive;
  final int webGuardBlockedCount;
  final bool webGuardIsDirectEdition;
  final bool callBlockActive;
  final bool smsShieldActive;
  final VoidCallback? onOpenWebGuard;
  final VoidCallback? onOpenAdwareGuard;
  final ValueChanged<String?>? onScanImage;

  @override
  State<GuardiaHomeScreen> createState() => _GuardiaHomeScreenState();
}

class _GuardiaHomeScreenState extends State<GuardiaHomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _dotsController;
  late final AnimationController _shimmerController;
  final TextEditingController _scanController = TextEditingController();
  final FocusNode _scanFocusNode = FocusNode();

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
    _scanFocusNode.dispose();
    super.dispose();
  }

  void _submitScan() {
    final text = _scanController.text.trim();
    if (text.isEmpty) {
      _scanFocusNode.requestFocus();
      return;
    }
    _scanController.clear();
    widget.onScanText(text);
  }

  Future<void> _pasteFromClipboard() async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final pasted = data?.text?.trim() ?? '';
    if (pasted.isEmpty) {
      showGuardiaSnackBar(
        context,
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          content: Text(
            isTl ? 'Walang naka-copy sa clipboard.' : 'Clipboard is empty.',
          ),
        ),
      );
      return;
    }
    _scanController.value = TextEditingValue(
      text: pasted,
      selection: TextSelection.collapsed(offset: pasted.length),
    );
  }

  void _handlePickImage() {
    final handler = widget.onScanImage;
    if (handler == null) return;
    final draft = _scanController.text.trim();
    if (draft.isNotEmpty) {
      _scanController.clear();
    }
    handler(draft.isEmpty ? null : draft);
  }

  void _showShieldsOverviewSheet(BuildContext context, bool isTl) {
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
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
                      color: palette.lineStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isTl ? 'Live Protection Shields' : 'Live Protection Shields',
                  style: AppTypography.label.copyWith(
                    color: palette.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                _ShieldSheetRow(
                  iconName: 'globe',
                  title: 'Web Guard',
                  statusText: widget.webGuardActive
                      ? (widget.webGuardBlockedCount > 0
                            ? '${widget.webGuardBlockedCount} blocked'
                            : 'ON')
                      : 'OFF',
                  active: widget.webGuardActive,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    widget.onOpenWebGuard?.call();
                  },
                ),
                const SizedBox(height: 8),
                _ShieldSheetRow(
                  iconName: 'phone-off',
                  title: 'CallBlock',
                  statusText: widget.callBlockActive ? 'ON' : 'OFF',
                  active: widget.callBlockActive,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    widget.onSelectTab(4);
                  },
                ),
                const SizedBox(height: 8),
                _ShieldSheetRow(
                  iconName: 'message-square',
                  title: isTl ? 'SMS Shield' : 'SMS Shield',
                  statusText: widget.smsShieldActive ? 'ON' : 'OFF',
                  active: widget.smsShieldActive,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    widget.onSelectTab(3);
                  },
                ),
                const SizedBox(height: 8),
                _ShieldSheetRow(
                  iconName: 'cpu-ai',
                  title: isTl ? 'AI Engine' : 'AI Engine',
                  statusText: widget.aiEngineLabel,
                  active: true,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    widget.onSelectTab(1);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = strings.isTaglish;
    final haptics = widget.settings.hapticsEnabled;

    final visibleFeed = widget.recentHistory.take(3).toList(growable: false);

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
    final greeting = nick.isEmpty ? '$greetingBase!' : '$greetingBase, $nick!';

    final activeShieldCount =
        (widget.webGuardActive ? 1 : 0) +
        (widget.callBlockActive ? 1 : 0) +
        (widget.smsShieldActive ? 1 : 0);

    final lastSpace = statusTitle.lastIndexOf(' ');
    final statusPrefix = lastSpace > 0
        ? statusTitle.substring(0, lastSpace + 1)
        : '';
    final statusWord = lastSpace > 0
        ? statusTitle.substring(lastSpace + 1)
        : statusTitle;

    final screenHeight = MediaQuery.sizeOf(context).height;
    final safeTop = MediaQuery.paddingOf(context).top;
    // Target ~40% viewport height for the Matte Carbon hero canopy with the
    // fixed 3-line composer nested cleanly inside (minHeight only -> zero 200% overflow).
    final canopyMinInnerHeight =
        ((screenHeight * 0.40).clamp(320.0, 420.0) - safeTop - 32.0).clamp(
          240.0,
          360.0,
        );

    final useSingleColumnBento =
        MediaQuery.textScalerOf(context).scale(14.0) > 20.5;

    final webGuardTile = _HomeBentoTile(
      iconName: 'globe',
      tone: widget.webGuardActive ? GuardiaTone.success : GuardiaTone.brand,
      title: 'Web Guard',
      subtitle: widget.webGuardActive
          ? (widget.webGuardBlockedCount > 0
                ? (isTl
                      ? '${widget.webGuardBlockedCount} na-block'
                      : '${widget.webGuardBlockedCount} blocked')
                : 'On-device DNS')
          : (widget.webGuardIsDirectEdition
                ? (isTl ? 'Ads at scams' : 'Ads & scams')
                : (isTl ? 'Pop-ups at scams' : 'Pop-ups & scams')),
      statusLabel: widget.webGuardActive ? 'ON' : 'OFF',
      statusActive: widget.webGuardActive,
      hapticsEnabled: haptics,
      onTap: widget.onOpenWebGuard ?? () {},
    );

    final adwareTile = widget.onOpenAdwareGuard != null
        ? _HomeBentoTile(
            iconName: 'shield-search',
            tone: GuardiaTone.warning,
            title: 'Adware Cleaner',
            subtitle: isTl ? 'OEM at pop-ups' : 'OEM & pop-ups',
            hapticsEnabled: haptics,
            onTap: widget.onOpenAdwareGuard!,
          )
        : null;

    final emergencyTile = _HomeBentoTile(
      iconName: 'shield-alert',
      tone: GuardiaTone.danger,
      title: 'Emergency Rescue',
      subtitle: isTl ? 'Na-click ang link?' : 'Clicked a link?',
      priorityDanger: true,
      hapticsEnabled: haptics,
      onTap: widget.onOpenEmergencyRescue,
    );

    final learnTile = _HomeBentoTile(
      iconName: 'book-open',
      tone: GuardiaTone.neutral,
      title: 'Learn & Spotter',
      subtitle: isTl ? '20 gabay · 34 drills' : '20 guides · 34 drills',
      hapticsEnabled: haptics,
      onTap: widget.onOpenLearn,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: FloatingPillNav.bottomClearance(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ZONE 1: Matte Carbon Hero Canopy (~40% viewport) + 1-Tap 3-Line Composer
          GuardiaHeroCanopy(
            solidColor: const Color(0xFF141417),
            showRadarRings: false,
            bottomRadius: 30,
            includeSafeAreaTop: true,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 640,
                  minHeight: canopyMinInnerHeight,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top bar: streak badge (left) + Aa+ + Alerts bell + Settings (right)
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
                        const SizedBox(width: 4),
                        if (widget.onOpenAlerts != null) ...[
                          _CanopyNotificationButton(
                            unreadCount: widget.unreadAlertCount,
                            tooltip: strings.alertsTooltip,
                            hapticsEnabled: haptics,
                            onTap: widget.onOpenAlerts!,
                          ),
                          const SizedBox(width: 2),
                        ],
                        _CanopyIconButton(
                          iconName: 'settings',
                          tooltip: strings.tabSettings,
                          hapticsEnabled: haptics,
                          onTap: widget.onOpenSettings,
                        ),
                      ],
                    ),

                    // Hero status + nested 1-tap 3-line composer
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 14),
                        StaggeredBlurReveal(
                          index: 0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    greeting.toUpperCase(),
                                    style: AppTypography.eyebrow.copyWith(
                                      fontSize: 11.5,
                                      letterSpacing: 1.0,
                                      color: GuardiaHeroCanopy.inkMuted,
                                    ),
                                  ),
                                  _ShieldPulsePill(
                                    activeCount: activeShieldCount,
                                    totalCount: 3,
                                    deepfakeAlert: widget.callGuardAlert,
                                    isTaglish: isTl,
                                    hapticsEnabled: haptics,
                                    onTap: () {
                                      if (widget.callGuardAlert) {
                                        widget.onSelectTab(2);
                                      } else {
                                        _showShieldsOverviewSheet(
                                          context,
                                          isTl,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const GuardiaBrandMark(size: 36),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: AnimatedBuilder(
                                        animation: Listenable.merge([
                                          _dotsController,
                                          _shimmerController,
                                        ]),
                                        builder: (context, _) {
                                          final reduceMotion =
                                              MediaQuery.disableAnimationsOf(
                                                context,
                                              );
                                          final dotCount = reduceMotion
                                              ? 3
                                              : (_dotsController.value * 3)
                                                        .floor() +
                                                    1;
                                          final baseStyle = AppTypography.body
                                              .copyWith(
                                                fontSize: 25,
                                                fontWeight: FontWeight.w800,
                                                height: 1.12,
                                                letterSpacing: -0.45,
                                                color: GuardiaHeroCanopy.ink,
                                              );
                                          final sweep = reduceMotion
                                              ? 0.5
                                              : _shimmerController.value;
                                          double clampStop(double v) =>
                                              v.clamp(0.0, 1.0);
                                          return Row(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.baseline,
                                            textBaseline:
                                                TextBaseline.alphabetic,
                                            children: [
                                              Text(
                                                statusPrefix,
                                                maxLines: 1,
                                                softWrap: false,
                                                style: baseStyle,
                                              ),
                                              ShaderMask(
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
                                                  maxLines: 1,
                                                  softWrap: false,
                                                  style: baseStyle,
                                                ),
                                              ),
                                              Text(
                                                '.' * dotCount,
                                                maxLines: 1,
                                                softWrap: false,
                                                style: baseStyle,
                                              ),
                                              if (dotCount < 3)
                                                Text(
                                                  '.' * (3 - dotCount),
                                                  maxLines: 1,
                                                  softWrap: false,
                                                  style: baseStyle.copyWith(
                                                    color: Colors.transparent,
                                                  ),
                                                ),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Fixed 3-line 1-tap composer (Paste + Screenshot + Smart Scan)
                        StaggeredBlurReveal(
                          index: 1,
                          child: _HomeScanBar(
                            controller: _scanController,
                            focusNode: _scanFocusNode,
                            isTaglish: isTl,
                            hapticsEnabled: haptics,
                            onSubmit: _submitScan,
                            onPaste: _pasteFromClipboard,
                            onPickImage: widget.onScanImage != null
                                ? _handlePickImage
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Body Content
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ZONE 2: 2x2 Protect & Rescue Bento Grid
                    StaggeredBlurReveal(
                      index: 2,
                      child: useSingleColumnBento
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                webGuardTile,
                                if (adwareTile != null) ...[
                                  const SizedBox(height: 10),
                                  adwareTile,
                                ],
                                const SizedBox(height: 10),
                                emergencyTile,
                                const SizedBox(height: 10),
                                learnTile,
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (adwareTile != null)
                                  IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(child: webGuardTile),
                                        const SizedBox(width: 10),
                                        Expanded(child: adwareTile),
                                      ],
                                    ),
                                  )
                                else
                                  webGuardTile,
                                const SizedBox(height: 10),
                                IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: emergencyTile),
                                      const SizedBox(width: 10),
                                      Expanded(child: learnTile),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 18),

                    // ZONE 3: Recent Checks Activity Feed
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
                            child: visibleFeed.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 22,
                                    ),
                                    child: Row(
                                      children: [
                                        const TintedIconBadge(
                                          iconName: 'shield-check',
                                          size: 38,
                                          iconSize: 18,
                                          radius: 11,
                                          tone: GuardiaTone.neutral,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            isTl
                                                ? 'Wala pang scan — i-paste ang text o screenshot sa itaas.'
                                                : 'No checks yet — paste a text or screenshot above.',
                                            style: AppTypography.meta.copyWith(
                                              color: palette.muted,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (
                                        var i = 0;
                                        i < visibleFeed.length;
                                        i++
                                      ) ...[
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

class _ShieldPulsePill extends StatelessWidget {
  const _ShieldPulsePill({
    required this.activeCount,
    required this.totalCount,
    required this.deepfakeAlert,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final int activeCount;
  final int totalCount;
  final bool deepfakeAlert;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color dotColor;
    final String label;
    if (deepfakeAlert) {
      dotColor = const Color(0xFFFF4D57);
      label = 'Deepfake alert';
    } else if (activeCount > 0) {
      dotColor = const Color(0xFF34D399);
      label = activeCount == totalCount
          ? (isTaglish ? 'All shields ON' : 'All shields ON')
          : '$activeCount/$totalCount active';
    } else {
      dotColor = const Color(0xFFF5B942);
      label = 'Shields off';
    }

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      semanticLabel: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
        decoration: BoxDecoration(
          color: deepfakeAlert
              ? const Color(0xFFFF4D57).withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: deepfakeAlert
                ? const Color(0xFFFF4D57).withValues(alpha: 0.36)
                : Colors.white.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6.5,
              height: 6.5,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5.5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.monoSmall.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: GuardiaHeroCanopy.ink.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShieldSheetRow extends StatelessWidget {
  const _ShieldSheetRow({
    required this.iconName,
    required this.title,
    required this.statusText,
    required this.active,
    required this.onTap,
  });

  final String iconName;
  final String title;
  final String statusText;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.tint,
      borderRadius: AppRadius.borderMd,
      child: InkWell(
        borderRadius: AppRadius.borderMd,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              TintedIconBadge(
                iconName: iconName,
                size: 36,
                iconSize: 17,
                radius: 10,
                tone: active ? GuardiaTone.success : GuardiaTone.neutral,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.label.copyWith(
                    color: palette.ink,
                    fontSize: 14.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: active ? palette.riskLowTint : palette.surface,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  statusText,
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active ? palette.riskLow : palette.muted,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              PixelIcon('chevron-right', size: 15, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeBentoTile extends StatelessWidget {
  const _HomeBentoTile({
    required this.iconName,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.hapticsEnabled,
    required this.onTap,
    this.statusLabel,
    this.statusActive = false,
    this.priorityDanger = false,
  });

  final String iconName;
  final GuardiaTone tone;
  final String title;
  final String subtitle;
  final bool hapticsEnabled;
  final VoidCallback onTap;
  final String? statusLabel;
  final bool statusActive;
  final bool priorityDanger;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Color? customBg = priorityDanger
        ? palette.riskHighTint.withValues(alpha: palette.isDark ? 0.24 : 0.72)
        : null;
    final Color? customBorder = priorityDanger
        ? palette.riskHigh.withValues(alpha: palette.isDark ? 0.35 : 0.22)
        : null;

    return SpringButton(
      onPressed: onTap,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderLg,
      child: SurfaceCard(
        color: customBg,
        borderColor: customBorder,
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                TintedIconBadge(
                  iconName: iconName,
                  size: 36,
                  iconSize: 17,
                  radius: 11,
                  tone: tone,
                ),
                const Spacer(),
                if (statusLabel != null)
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusActive
                            ? palette.riskLowTint
                            : palette.tint,
                        borderRadius: AppRadius.borderPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5.5,
                            height: 5.5,
                            decoration: BoxDecoration(
                              color: statusActive
                                  ? palette.riskLow
                                  : palette.muted.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              statusLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.monoSmall.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: statusActive
                                    ? palette.riskLow
                                    : palette.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  PixelIcon(
                    'chevron-right',
                    size: 15,
                    color: priorityDanger
                        ? palette.riskHigh.withValues(alpha: 0.75)
                        : palette.muted,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label.copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12,
                    color: priorityDanger
                        ? palette.riskHigh.withValues(alpha: 0.85)
                        : palette.muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CanopyNotificationButton extends StatelessWidget {
  const _CanopyNotificationButton({
    required this.unreadCount,
    required this.tooltip,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final int unreadCount;
  final String tooltip;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badgeLabel = unreadCount > 99 ? '99+' : '$unreadCount';
    return Tooltip(
      message: tooltip,
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const PixelIcon('bell', size: 20, color: GuardiaHeroCanopy.ink),
              if (unreadCount > 0)
                Positioned(
                  top: -5,
                  right: -6,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.0,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF4D57),
                        borderRadius: AppRadius.borderPill,
                        border: Border.all(
                          color: const Color(0xFF141417),
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        badgeLabel,
                        textAlign: TextAlign.center,
                        style: AppTypography.monoSmall.copyWith(
                          fontSize: 9.5,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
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
            const PixelIcon('flame', size: 30, color: Color(0xFFF5B942)),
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
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: enabled ? Colors.white : Colors.transparent,
          borderRadius: AppRadius.borderPill,
        ),
        child: Text(
          'Aa+',
          style: AppTypography.label.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: enabled ? const Color(0xFF141417) : GuardiaHeroCanopy.ink,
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

/// Fixed 3-line smoked-glass 1-tap composer inside the Hero canopy:
/// Paste clipboard + pick screenshot on the left, smart-state Scan CTA on the right.
class _HomeScanBar extends StatelessWidget {
  const _HomeScanBar({
    required this.controller,
    required this.focusNode,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onSubmit,
    required this.onPaste,
    this.onPickImage,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onSubmit;
  final VoidCallback onPaste;
  final VoidCallback? onPickImage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            focusNode: focusNode,
            minLines: 3,
            maxLines: 3,
            textAlignVertical: TextAlignVertical.top,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSubmit(),
            cursorColor: Colors.white,
            style: AppTypography.body.copyWith(
              fontSize: 16,
              height: 1.4,
              color: GuardiaHeroCanopy.ink,
            ),
            decoration: InputDecoration(
              hintText: isTaglish
                  ? 'I-paste ang kahina-hinalang text o link...'
                  : 'Paste a suspicious text or link...',
              hintStyle: AppTypography.bodyMuted.copyWith(
                fontSize: 15.5,
                height: 1.4,
                color: GuardiaHeroCanopy.inkMuted,
              ),
              isDense: true,
              filled: false,
              contentPadding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // 1-tap Clipboard Paste chip
                        SpringButton(
                          onPressed: onPaste,
                          haptic: hapticsEnabled,
                          borderRadius: AppRadius.borderPill,
                          semanticLabel: isTaglish ? 'I-paste' : 'Paste',
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 36),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: AppRadius.borderPill,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PixelIcon(
                                  'clipboard-paste',
                                  size: 14,
                                  color: GuardiaHeroCanopy.ink.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Paste',
                                  style: AppTypography.label.copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: GuardiaHeroCanopy.ink.withValues(
                                      alpha: 0.88,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (onPickImage != null)
                          Tooltip(
                            message: isTaglish
                                ? 'Mag-scan ng screenshot'
                                : 'Scan screenshot',
                            child: SpringButton(
                              onPressed: onPickImage!,
                              haptic: hapticsEnabled,
                              borderRadius: AppRadius.borderPill,
                              semanticLabel: isTaglish
                                  ? 'Mag-scan ng screenshot'
                                  : 'Scan screenshot',
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    width: 1,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: PixelIcon(
                                  'image',
                                  size: 16,
                                  color: GuardiaHeroCanopy.ink.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (hasText)
                          SpringButton(
                            onPressed: controller.clear,
                            haptic: hapticsEnabled,
                            borderRadius: AppRadius.borderPill,
                            semanticLabel: isTaglish ? 'Burahin' : 'Clear',
                            child: Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              child: const PixelIcon(
                                'x-circle',
                                size: 16,
                                color: GuardiaHeroCanopy.inkMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Smart-state Scan button: calm frosted circle when empty -> crisp solid-white Scan pill when ready
                  SpringButton(
                    onPressed: onSubmit,
                    haptic: hapticsEnabled,
                    borderRadius: AppRadius.borderPill,
                    semanticLabel: isTaglish ? 'I-scan' : 'Scan',
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      constraints: const BoxConstraints(
                        minHeight: 40,
                        minWidth: 40,
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: hasText ? 14 : 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: hasText
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.16),
                        borderRadius: AppRadius.borderPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PixelIcon(
                            'text-scan-ai',
                            size: 19,
                            color: hasText
                                ? const Color(0xFF141417)
                                : GuardiaHeroCanopy.ink.withValues(alpha: 0.72),
                          ),
                          if (hasText) ...[
                            const SizedBox(width: 6),
                            Text(
                              isTaglish ? 'I-scan' : 'Scan',
                              style: AppTypography.label.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF141417),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
