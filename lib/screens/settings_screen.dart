import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'directory_hotlines_screen.dart';
import 'info_document_screen.dart';

/// Dedicated Settings Screen (`Tab 4: Settings`) organized into 5 clean
/// Apple-style inset-grouped sections: Protection, Appearance, Preferences,
/// Data & Guide, and Help, Legal & About.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.history,
    this.callGuardHistory = const [],
    required this.onUpdateSettings,
    required this.onClearHistory,
    required this.onReplayOnboarding,
    required this.androidBridge,
  });

  final AppSettings settings;
  final List<AnalysisResult> history;
  final List<CallGuardHistoryEntry> callGuardHistory;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onClearHistory;
  final VoidCallback onReplayOnboarding;
  final AndroidBridge androidBridge;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  static const String _appVersion = 'v1.0.0';
  static const String _rulesVersion = 'v1.0.0';

  SmsGuardStatus _smsStatus = const SmsGuardStatus();
  CallGuardStatus _callGuardStatus = const CallGuardStatus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadStatuses());
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.androidBridge != widget.androidBridge) {
      unawaited(_loadStatuses());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadStatuses());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadStatuses() async {
    final results = await Future.wait<Object>([
      widget.androidBridge.getSmsStatus(),
      widget.androidBridge.getCallGuardStatus(),
    ]);
    if (!mounted) return;
    setState(() {
      _smsStatus = results[0] as SmsGuardStatus;
      _callGuardStatus = results[1] as CallGuardStatus;
    });
  }

  Future<void> _requestSmsPermissions() async {
    _hapticLight();
    final updated = await widget.androidBridge.requestSmsPermissions();
    if (mounted) setState(() => _smsStatus = updated);
  }

  Future<void> _requestDefaultSmsRole() async {
    _hapticLight();
    final updated = await widget.androidBridge.requestDefaultSmsRole();
    if (mounted) setState(() => _smsStatus = updated);
  }

  Future<void> _toggleAutoAlert(bool next) async {
    _hapticSelection();
    await widget.androidBridge.setAutoAlertEnabled(next);
    final updated = await widget.androidBridge.getSmsStatus();
    if (mounted) setState(() => _smsStatus = updated);
  }

  Future<void> _requestOverlayPermission() async {
    _hapticLight();
    final granted = await widget.androidBridge.requestOverlayPermission();
    final refreshed = await widget.androidBridge.getCallGuardStatus();
    if (!mounted) return;
    setState(() {
      _callGuardStatus = CallGuardStatus(
        isRunning: refreshed.isRunning,
        hasOverlayPermission: refreshed.hasOverlayPermission || granted,
        modelReady: refreshed.modelReady,
      );
    });
  }

  void _hapticSelection() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  void _hapticLight() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  void _selectTheme(AppThemeId themeId) {
    if (widget.settings.themeId == themeId) return;
    _hapticSelection();
    widget.onUpdateSettings(widget.settings.copyWith(themeId: themeId));
  }

  void _selectLanguage(AppLanguage language) {
    if (widget.settings.language == language) return;
    _hapticSelection();
    widget.onUpdateSettings(widget.settings.copyWith(language: language));
  }

  void _toggleBigText(bool next) {
    _hapticSelection();
    widget.onUpdateSettings(widget.settings.copyWith(bigTextMode: next));
  }

  void _toggleScanAnimation(bool next) {
    _hapticSelection();
    widget.onUpdateSettings(
      widget.settings.copyWith(scanAnimationEnabled: next),
    );
  }

  void _toggleHaptics(bool next) {
    if (next) {
      HapticFeedback.selectionClick();
    }
    widget.onUpdateSettings(widget.settings.copyWith(hapticsEnabled: next));
  }

  void _toggleMascot(bool next) {
    _hapticSelection();
    widget.onUpdateSettings(widget.settings.copyWith(showMascot: next));
  }

  void _openDirectoryHotlines() {
    _hapticSelection();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return DirectoryHotlinesScreen(
            settings: widget.settings,
            androidBridge: widget.androidBridge,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _openInfoDocument(InfoDocType docType) {
    _hapticSelection();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return InfoDocumentScreen(
            type: docType,
            settings: widget.settings,
            androidBridge: widget.androidBridge,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmClearHistory(AppStrings strings) async {
    final count = widget.history.length + widget.callGuardHistory.length;
    if (count == 0) return;
    _hapticLight();
    final confirmed = await showConfirmModal(
      context: context,
      title: strings.isTaglish
          ? 'Burahin lahat ng history?'
          : 'Clear scan history?',
      message: strings.isTaglish
          ? 'Mabubura ang $count na-save na scan sa device na ito. Hindi na ito maibabalik.'
          : 'This will permanently remove $count saved ${count == 1 ? 'scan' : 'scans'} from this device.',
      confirmLabel: strings.clearAll,
      cancelLabel: strings.isTaglish ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    widget.onClearHistory();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            strings.isTaglish
                ? 'Nabura na ang scan history.'
                : 'Scan history cleared.',
          ),
        ),
      );
  }

  Future<void> _copyText(String text, String toastMessage) async {
    _hapticLight();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(toastMessage)));
  }

  Future<void> _openExternalLink(
    String url, {
    required String fallbackCopyText,
    required String fallbackToast,
  }) async {
    _hapticLight();
    final opened = await widget.androidBridge.openExternalUrl(url);
    if (!mounted) return;
    if (!opened) {
      await _copyText(fallbackCopyText, fallbackToast);
    }
  }

  Widget _statusPill(
    AppPalette palette, {
    required String label,
    required bool active,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? palette.brandTint : palette.tint,
        borderRadius: AppRadius.borderPill,
      ),
      child: Text(
        label,
        style: AppTypography.label.copyWith(
          fontSize: 12,
          color: active ? palette.brandDark : palette.ink,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = strings.isTaglish;
    final historyCount = widget.history.length + widget.callGuardHistory.length;
    final hasHistory = historyCount > 0;
    final historyCountLabel = isTl
        ? (hasHistory ? '$historyCount naka-save' : 'Wala')
        : (hasHistory ? '$historyCount saved' : 'Empty');

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          FloatingPillNav.bottomClearance(context),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                StaggeredBlurReveal(
                  index: 0,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      strings.settingsTitle,
                      style: AppTypography.h1.copyWith(color: palette.ink),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // 1. PROTECTION (SMS & CALL GUARD)
                StaggeredBlurReveal(
                  index: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionEyebrow('PROTECTION'),
                      SurfaceCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: AppRadius.borderLg,
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              children: [
                                _SettingsActionRow(
                                  iconName: 'message-square',
                                  iconColor: palette.brand,
                                  iconBgColor: palette.brandTint,
                                  title: 'Default SMS App',
                                  subtitle: _smsStatus.isDefaultSms
                                      ? (isTl
                                          ? 'Salag ang default SMS app mo'
                                          : 'Salag handles your incoming SMS')
                                      : (isTl
                                          ? 'Opsyonal: gawing default SMS app'
                                          : 'Optional: replace your default Messages app'),
                                  trailing: _statusPill(
                                    palette,
                                    label: _smsStatus.isDefaultSms
                                        ? 'Active'
                                        : 'Set',
                                    active: _smsStatus.isDefaultSms,
                                  ),
                                  stackTrailingOnLargeText: true,
                                  onTap: _requestDefaultSmsRole,
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'shield-check',
                                  iconColor: palette.brand,
                                  iconBgColor: palette.brandTint,
                                  title: isTl ? 'SMS Access' : 'SMS Access',
                                  subtitle: _smsStatus.hasSmsPermissions
                                      ? (isTl
                                          ? 'Naka-on — sumusuri ng text sa device'
                                          : 'Active — scanning incoming texts on device')
                                      : (isTl
                                          ? 'Payagan para sa offline na babala sa SMS'
                                          : 'Allow offline alerts for incoming texts'),
                                  trailing: _statusPill(
                                    palette,
                                    label: _smsStatus.hasSmsPermissions
                                        ? 'Granted'
                                        : 'Enable',
                                    active: _smsStatus.hasSmsPermissions,
                                  ),
                                  stackTrailingOnLargeText: true,
                                  onTap: _requestSmsPermissions,
                                ),
                                const _InsetDivider(),
                                _SettingsSwitchRow(
                                  iconName: 'alert-triangle',
                                  title: isTl
                                      ? 'Babala sa Scam SMS'
                                      : 'Instant Scam Alerts',
                                  subtitle: isTl
                                      ? 'Mag-notify agad kapag may pumasok na scam text'
                                      : 'Notify immediately when a risky SMS arrives',
                                  value: _smsStatus.autoAlertEnabled,
                                  onChanged: _toggleAutoAlert,
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'video',
                                  iconColor: palette.brand,
                                  iconBgColor: palette.brandTint,
                                  title: isTl
                                      ? 'Floating Pill sa Video Call'
                                      : 'Video Call Floating Pill',
                                  subtitle: _callGuardStatus
                                          .hasOverlayPermission
                                      ? (isTl
                                          ? 'Puwedeng lumutang sa ibabaw ng call apps'
                                          : 'Live status pill can float over call apps')
                                      : (isTl
                                          ? 'Payagan ang status pill habang nasa video call'
                                          : 'Allow compact status pill over video calls'),
                                  trailing: _statusPill(
                                    palette,
                                    label: _callGuardStatus.hasOverlayPermission
                                        ? 'Enabled'
                                        : 'Allow',
                                    active:
                                        _callGuardStatus.hasOverlayPermission,
                                  ),
                                  stackTrailingOnLargeText: true,
                                  onTap: _requestOverlayPermission,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 2. APPEARANCE (Theme + Language + Large Text in ONE card)
                StaggeredBlurReveal(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionEyebrow(strings.sectionAppearance),
                      SurfaceCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: AppRadius.borderLg,
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _ThemePickerStrip(
                                  selectedThemeId: widget.settings.themeId,
                                  onSelectTheme: _selectTheme,
                                ),
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  indent: 14,
                                  endIndent: 14,
                                  color: palette.line,
                                ),
                                _InlineLanguageRow(
                                  title: isTl ? 'Wika' : 'Language',
                                  selected: widget.settings.language,
                                  onSelected: _selectLanguage,
                                ),
                                const _InsetDivider(),
                                _SettingsSwitchRow(
                                  iconName: 'type',
                                  title: isTl
                                      ? 'Malaking Letra (Aa+)'
                                      : 'Large Text Mode',
                                  subtitle: strings.largeTextSubtitle,
                                  value: widget.settings.bigTextMode,
                                  onChanged: _toggleBigText,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 3. PREFERENCES
                StaggeredBlurReveal(
                  index: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionEyebrow('PREFERENCES'),
                      SurfaceCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: AppRadius.borderLg,
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _SettingsSwitchRow(
                                  iconName: 'zap',
                                  title: strings.scanAnimTitle,
                                  subtitle: strings.scanAnimSubtitle,
                                  value: widget.settings.scanAnimationEnabled,
                                  onChanged: _toggleScanAnimation,
                                ),
                                const _InsetDivider(),
                                _SettingsSwitchRow(
                                  iconName: 'volume-2',
                                  title: strings.hapticsTitle,
                                  subtitle: strings.hapticsSubtitle,
                                  value: widget.settings.hapticsEnabled,
                                  onChanged: _toggleHaptics,
                                ),
                                const _InsetDivider(),
                                _SettingsSwitchRow(
                                  iconName: 'shield',
                                  title: strings.mascotTitle,
                                  subtitle: strings.mascotSubtitle,
                                  value: widget.settings.showMascot,
                                  onChanged: _toggleMascot,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 4. DATA & GUIDE
                StaggeredBlurReveal(
                  index: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionEyebrow('DATA & GUIDE'),
                      SurfaceCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: AppRadius.borderLg,
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _SettingsActionRow(
                                  iconName: 'trash',
                                  iconColor: hasHistory
                                      ? palette.riskHigh
                                      : palette.disabledInk,
                                  iconBgColor: hasHistory
                                      ? palette.riskHighTint
                                      : palette.tint,
                                  title: strings.clearHistoryRow,
                                  titleColor: hasHistory
                                      ? palette.riskHigh
                                      : palette.disabledInk,
                                  trailing: Text(
                                    historyCountLabel,
                                    style: AppTypography.meta.copyWith(
                                      color: hasHistory
                                          ? palette.muted
                                          : palette.disabledInk,
                                    ),
                                  ),
                                  stackTrailingOnLargeText: true,
                                  enabled: hasHistory,
                                  onTap: hasHistory
                                      ? () => _confirmClearHistory(strings)
                                      : null,
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'refresh-cw',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: isTl
                                      ? 'Ulitin ang Welcome Guide'
                                      : 'Replay Welcome Guide',
                                  trailing: PixelIcon(
                                    'chevron-right',
                                    size: 16,
                                    color: palette.muted,
                                  ),
                                  onTap: () {
                                    _hapticSelection();
                                    widget.onReplayOnboarding();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 5. HELP, LEGAL & ABOUT
                StaggeredBlurReveal(
                  index: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionEyebrow('HELP, LEGAL & ABOUT'),
                      SurfaceCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: AppRadius.borderLg,
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _SettingsActionRow(
                                  iconName: 'phone-call',
                                  iconColor: palette.brand,
                                  iconBgColor: palette.brandTint,
                                  title: isTl
                                      ? 'Opisyal na Direktoryo at Hotlines'
                                      : 'Directory & Hotlines',
                                  subtitle: isTl
                                      ? '16 verified PH domains, CICC 1326, PNP-ACG, GCash'
                                      : '16 verified PH domains, CICC 1326, PNP-ACG, GCash',
                                  trailing: PixelIcon(
                                    'chevron-right',
                                    size: 16,
                                    color: palette.muted,
                                  ),
                                  onTap: _openDirectoryHotlines,
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'book-open',
                                  iconColor: palette.brand,
                                  iconBgColor: palette.brandTint,
                                  title: isTl
                                      ? 'Paano Gumagana ang Salag'
                                      : 'How Salag Works',
                                  subtitle: isTl
                                      ? 'Text check, SMS inbox, at Call Guard'
                                      : 'Text checks, SMS inbox, and Call Guard',
                                  trailing: PixelIcon(
                                    'chevron-right',
                                    size: 16,
                                    color: palette.muted,
                                  ),
                                  onTap: () =>
                                      _openInfoDocument(InfoDocType.howItWorks),
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'lock',
                                  iconColor: palette.brand,
                                  iconBgColor: palette.brandTint,
                                  title: isTl
                                      ? 'Patakaran sa Privacy'
                                      : 'Privacy Policy',
                                  subtitle: isTl
                                      ? '100% offline · walang internet permission'
                                      : '100% offline · zero internet permission',
                                  trailing: PixelIcon(
                                    'chevron-right',
                                    size: 16,
                                    color: palette.muted,
                                  ),
                                  onTap: () => _openInfoDocument(
                                    InfoDocType.privacyPolicy,
                                  ),
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'info',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: isTl
                                      ? 'Mga Tuntunin at Kondisyon'
                                      : 'Terms & Conditions',
                                  subtitle: isTl
                                      ? 'MIT License · second opinion disclaimer'
                                      : 'MIT License · second opinion disclaimer',
                                  trailing: PixelIcon(
                                    'chevron-right',
                                    size: 16,
                                    color: palette.muted,
                                  ),
                                  onTap: () => _openInfoDocument(
                                    InfoDocType.termsAndConditions,
                                  ),
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  leadingWidget: _IconBadgeFrame(
                                    backgroundColor: palette.brandTint,
                                    child: SalagLogo(
                                      size: 17,
                                      color: palette.brand,
                                    ),
                                  ),
                                  title: 'Salag',
                                  subtitle:
                                      'Rules $_rulesVersion · MIT Open Source',
                                  trailing: Text(
                                    _appVersion,
                                    style: AppTypography.mono.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                  stackTrailingOnLargeText: true,
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'link',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: isTl
                                      ? 'Open Source sa GitHub'
                                      : 'Open Source on GitHub',
                                  subtitle: 'github.com/b0urbonn/hinto-muna',
                                  trailing: PixelIcon(
                                    'external-link',
                                    size: 15,
                                    color: palette.muted,
                                  ),
                                  onTap: () => _openExternalLink(
                                    'https://github.com/b0urbonn/hinto-muna',
                                    fallbackCopyText:
                                        'https://github.com/b0urbonn/hinto-muna',
                                    fallbackToast: isTl
                                        ? 'Nakopya ang link: github.com/b0urbonn/hinto-muna'
                                        : 'Copied link: github.com/b0urbonn/hinto-muna',
                                  ),
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'globe',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: isTl
                                      ? 'Gawa ni Raphael Dale Ogbac'
                                      : 'Created by Raphael Dale Ogbac',
                                  subtitle: 'b0urbonn.github.io',
                                  trailing: PixelIcon(
                                    'external-link',
                                    size: 15,
                                    color: palette.muted,
                                  ),
                                  onTap: () => _openExternalLink(
                                    'https://b0urbonn.github.io',
                                    fallbackCopyText:
                                        'https://b0urbonn.github.io',
                                    fallbackToast: isTl
                                        ? 'Nakopya ang link: b0urbonn.github.io'
                                        : 'Copied link: b0urbonn.github.io',
                                  ),
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'message-square',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: isTl
                                      ? 'Makipag-ugnayan at Mag-report'
                                      : 'Contact & Report a Scam',
                                  subtitle: 'infotech.dale03@gmail.com',
                                  trailing: PixelIcon(
                                    'external-link',
                                    size: 15,
                                    color: palette.muted,
                                  ),
                                  onTap: () => _openExternalLink(
                                    'mailto:infotech.dale03@gmail.com',
                                    fallbackCopyText:
                                        'infotech.dale03@gmail.com',
                                    fallbackToast: isTl
                                        ? 'Nakopya ang email: infotech.dale03@gmail.com'
                                        : 'Copied email: infotech.dale03@gmail.com',
                                  ),
                                ),
                              ],
                            ),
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
    );
  }
}

class _SectionEyebrow extends StatelessWidget {
  const _SectionEyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 14, bottom: 8),
      child: Text(
        text,
        style: AppTypography.eyebrow.copyWith(color: palette.muted),
      ),
    );
  }
}

class _InsetDivider extends StatelessWidget {
  const _InsetDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 56,
      color: context.palette.line,
    );
  }
}

class _IconBadgeFrame extends StatelessWidget {
  const _IconBadgeFrame({
    required this.backgroundColor,
    required this.child,
  });

  final Color backgroundColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: const BorderRadius.all(Radius.circular(8.5)),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _InlineLanguageRow extends StatelessWidget {
  const _InlineLanguageRow({
    required this.title,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final AppLanguage selected;
  final ValueChanged<AppLanguage> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackControl = constraints.maxWidth < 310 || textScale >= 1.35;
        final control = _LanguageSegmentedControl(
          selected: selected,
          onSelected: onSelected,
          compact: !stackControl,
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          child: stackControl
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _IconBadgeFrame(
                          backgroundColor: palette.brandTint,
                          child: PixelIcon(
                            'globe',
                            size: 16,
                            color: palette.brand,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: AppTypography.label.copyWith(
                              fontSize: 15,
                              color: palette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    control,
                  ],
                )
              : Row(
                  children: [
                    _IconBadgeFrame(
                      backgroundColor: palette.brandTint,
                      child: PixelIcon(
                        'globe',
                        size: 16,
                        color: palette.brand,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        style: AppTypography.label.copyWith(
                          fontSize: 15,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(width: 176, child: control),
                  ],
                ),
        );
      },
    );
  }
}

class _ThemePickerStrip extends StatelessWidget {
  const _ThemePickerStrip({
    required this.selectedThemeId,
    required this.onSelectTheme,
  });

  final AppThemeId selectedThemeId;
  final ValueChanged<AppThemeId> onSelectTheme;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final themes = AppThemeId.values;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useTwoByTwo = constraints.maxWidth < 260 || textScale >= 1.45;
          if (useTwoByTwo) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ThemeTile(
                        themeId: themes[0],
                        isSelected: selectedThemeId == themes[0],
                        onTap: () => onSelectTheme(themes[0]),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeTile(
                        themeId: themes[1],
                        isSelected: selectedThemeId == themes[1],
                        onTap: () => onSelectTheme(themes[1]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ThemeTile(
                        themeId: themes[2],
                        isSelected: selectedThemeId == themes[2],
                        onTap: () => onSelectTheme(themes[2]),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeTile(
                        themeId: themes[3],
                        isSelected: selectedThemeId == themes[3],
                        onTap: () => onSelectTheme(themes[3]),
                      ),
                    ),
                  ],
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < themes.length; i++) ...[
                if (i > 0) const SizedBox(width: 9),
                Expanded(
                  child: _ThemeTile(
                    themeId: themes[i],
                    isSelected: selectedThemeId == themes[i],
                    onTap: () => onSelectTheme(themes[i]),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.themeId,
    required this.isSelected,
    required this.onTap,
  });

  final AppThemeId themeId;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final swatch = AppPalette.ofId(themeId);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations ? Duration.zero : AppDurations.selection;
    final checkFg = palette.isDark ? palette.canvas : palette.surface;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${themeId.title} theme',
      child: InkWell(
        borderRadius: AppRadius.borderSm,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    height: 60,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: swatch.canvas,
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                      border: Border.all(
                        color: isSelected
                            ? palette.brand
                            : palette.lineStrong.withValues(alpha: 0.75),
                        width: isSelected ? 2.0 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 18,
                              height: 4.5,
                              decoration: BoxDecoration(
                                color: swatch.brand,
                                borderRadius: AppRadius.borderPill,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: swatch.muted.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: swatch.surface,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(6),
                              ),
                              border: swatch.showDefaultCardBorder
                                  ? Border.all(
                                      color: swatch.line,
                                      width: 0.8,
                                    )
                                  : null,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                FractionallySizedBox(
                                  widthFactor: 0.75,
                                  child: Container(
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: swatch.ink.withValues(alpha: 0.82),
                                      borderRadius: AppRadius.borderPill,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                FractionallySizedBox(
                                  widthFactor: 0.5,
                                  child: Container(
                                    height: 3.5,
                                    decoration: BoxDecoration(
                                      color: swatch.brand.withValues(
                                        alpha: 0.65,
                                      ),
                                      borderRadius: AppRadius.borderPill,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: -5,
                    right: -5,
                    child: IgnorePointer(
                      child: AnimatedScale(
                        scale: isSelected ? 1.0 : 0.0,
                        duration: duration,
                        curve: Curves.easeOutBack,
                        child: AnimatedOpacity(
                          opacity: isSelected ? 1.0 : 0.0,
                          duration: duration,
                          child: Container(
                            width: 19,
                            height: 19,
                            decoration: BoxDecoration(
                              color: palette.brand,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: palette.surface,
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: PixelIcon(
                              'check',
                              size: 10,
                              color: checkFg,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                themeId.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.label.copyWith(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? palette.ink : palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageSegmentedControl extends StatelessWidget {
  const _LanguageSegmentedControl({
    required this.selected,
    required this.onSelected,
    this.compact = false,
  });

  final AppLanguage selected;
  final ValueChanged<AppLanguage> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations ? Duration.zero : AppDurations.selection;
    final isEnglish = selected == AppLanguage.english;
    final isContrast = palette.id == AppThemeId.araw;

    final trackColor = palette.isDark ? palette.canvas : palette.tint;
    final thumbColor = isContrast
        ? palette.brand
        : (palette.isDark ? palette.tintStrong : palette.surface);
    final activeTextColor = isContrast ? palette.surface : palette.ink;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: AppRadius.borderSm,
      ),
      child: IntrinsicHeight(
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                alignment:
                    isEnglish ? Alignment.centerLeft : Alignment.centerRight,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: thumbColor,
                      borderRadius: const BorderRadius.all(Radius.circular(9)),
                      border: palette.isDark
                          ? Border.all(color: palette.lineStrong, width: 1)
                          : null,
                      boxShadow: palette.isDark || isContrast
                          ? const []
                          : const [
                              BoxShadow(
                                color: Color(0x14111614),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                              BoxShadow(
                                color: Color(0x0A111614),
                                blurRadius: 1,
                                offset: Offset(0, 1),
                              ),
                            ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _SegmentOption(
                    label: AppLanguage.english.label,
                    selected: isEnglish,
                    activeColor: activeTextColor,
                    compact: compact,
                    onTap: () => onSelected(AppLanguage.english),
                  ),
                ),
                Expanded(
                  child: _SegmentOption(
                    label: AppLanguage.taglish.label,
                    selected: !isEnglish,
                    activeColor: activeTextColor,
                    compact: compact,
                    onTap: () => onSelected(AppLanguage.taglish),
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

class _SegmentOption extends StatelessWidget {
  const _SegmentOption({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: const BorderRadius.all(Radius.circular(9)),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 36 : 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 10,
                vertical: compact ? 7 : 10,
              ),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTypography.label.copyWith(
                    fontSize: compact ? 13 : 14.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? activeColor : palette.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.iconName,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String iconName;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Semantics(
      toggled: value,
      label: '$title. $subtitle',
      child: InkWell(
        onTap: () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
            child: Row(
              children: [
                _IconBadgeFrame(
                  backgroundColor: palette.brandTint,
                  child: PixelIcon(iconName, size: 16, color: palette.brand),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppTypography.label.copyWith(
                          fontSize: 15,
                          color: palette.ink,
                        ),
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
                const SizedBox(width: 8),
                ExcludeSemantics(
                  child: Switch.adaptive(
                    value: value,
                    onChanged: onChanged,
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

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    this.iconName,
    this.iconColor,
    this.iconBgColor,
    this.leadingWidget,
    required this.title,
    this.titleColor,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.stackTrailingOnLargeText = false,
  }) : assert(iconName != null || leadingWidget != null);

  final String? iconName;
  final Color? iconColor;
  final Color? iconBgColor;
  final Widget? leadingWidget;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool stackTrailingOnLargeText;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackTrailing =
        stackTrailingOnLargeText && trailing != null && textScale >= 1.5;

    final leading = leadingWidget ??
        _IconBadgeFrame(
          backgroundColor: iconBgColor ?? palette.tint,
          child: PixelIcon(
            iconName!,
            size: 16,
            color: iconColor ?? palette.inkSoft,
          ),
        );

    final rowContent = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: AppTypography.label.copyWith(
                      fontSize: 15,
                      color: titleColor ?? palette.ink,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                  if (stackTrailing) ...[
                    const SizedBox(height: 6),
                    trailing!,
                  ],
                ],
              ),
            ),
            if (trailing != null && !stackTrailing) ...[
              const SizedBox(width: 10),
              trailing!,
            ],
          ],
        ),
      ),
    );

    final interactive = enabled && onTap != null;
    if (!interactive) {
      return Semantics(
        enabled: enabled,
        child: rowContent,
      );
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: subtitle != null ? '$title. $subtitle' : title,
      child: InkWell(
        onTap: onTap,
        child: rowContent,
      ),
    );
  }
}
