// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/bantay_mascot.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Dedicated Settings Screen (`Tab 4: Settings`) with inset-grouped lists,
/// instant 4-theme switching, live English/Taglish language toggle, scanner
/// feedback controls, privacy verification, and creator links.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.history,
    required this.onUpdateSettings,
    required this.onClearHistory,
    required this.onReplayOnboarding,
    required this.androidBridge,
  });

  final AppSettings settings;
  final List<AnalysisResult> history;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onClearHistory;
  final VoidCallback onReplayOnboarding;
  final AndroidBridge androidBridge;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String _appVersion = 'v1.4.0';
  static const String _rulesVersion = 'v1.0.0';

  static const List<_MoodPreviewSpec> _moodSpecs = [
    _MoodPreviewSpec(
      mood: BantayMood.idle,
      labelEn: 'Ready',
      labelTl: 'Handa',
      captionEn: 'Quietly watching for red flags offline.',
      captionTl: 'Handang magbantay nang 100% offline.',
    ),
    _MoodPreviewSpec(
      mood: BantayMood.scanning,
      labelEn: 'Scanning',
      labelTl: 'Sinusuri',
      captionEn: 'Inspecting links, urgency, and OTP traps.',
      captionTl: 'Tinitingnan ang links, urgency, at OTP traps.',
    ),
    _MoodPreviewSpec(
      mood: BantayMood.caution,
      labelEn: 'Caution',
      labelTl: 'Mag-ingat',
      captionEn: 'Looks fishy — verify in the official app.',
      captionTl: 'May kahina-hinala — i-verify muna sa app.',
    ),
    _MoodPreviewSpec(
      mood: BantayMood.danger,
      labelEn: 'High Risk',
      labelTl: 'Bawal Click',
      captionEn: 'Stop! Do not tap links or share OTPs.',
      captionTl: 'Hinto muna! Huwag mag-click o mag-OTP.',
    ),
    _MoodPreviewSpec(
      mood: BantayMood.calm,
      labelEn: 'Calm',
      labelTl: 'Ayos',
      captionEn: 'No obvious flags, still double-check.',
      captionTl: 'Walang obvious na flag — mag-ingat pa rin.',
    ),
    _MoodPreviewSpec(
      mood: BantayMood.celebrate,
      labelEn: 'Protected',
      labelTl: 'Huli Ka',
      captionEn: 'Scam dodged! Warn the Family GC.',
      captionTl: 'Naka-iwas sa scam! I-share sa Family GC.',
    ),
  ];

  int _moodIndex = 0;
  SmsGuardStatus _smsStatus = const SmsGuardStatus();

  @override
  void initState() {
    super.initState();
    _loadSmsStatus();
  }

  Future<void> _loadSmsStatus() async {
    final status = await widget.androidBridge.getSmsStatus();
    if (mounted) setState(() => _smsStatus = status);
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

  void _cycleMood() {
    _hapticLight();
    setState(() {
      _moodIndex = (_moodIndex + 1) % _moodSpecs.length;
    });
  }

  Future<void> _confirmClearHistory(AppStrings strings) async {
    if (widget.history.isEmpty) return;
    _hapticLight();
    final count = widget.history.length;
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final historyCount = widget.history.length;
    final hasHistory = historyCount > 0;
    final historyCountLabel = strings.isTaglish
        ? (hasHistory ? '$historyCount naka-save' : 'Wala')
        : (hasHistory ? '$historyCount saved' : 'Empty');

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Clean Large Title Header + Offline Status Pill
                StaggeredBlurReveal(
                  index: 0,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(
                          strings.settingsTitle,
                          style: AppTypography.h1.copyWith(color: palette.ink),
                        ),
                        const _OfflineStatusPill(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // 1b. SMS AUTO-GUARD (Offline Incoming SMS Listener & Default SMS Role)
                StaggeredBlurReveal(
                  index: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionEyebrow('SMS AUTO-GUARD'),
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
                                  title: strings.isTaglish
                                      ? 'Default SMS App'
                                      : 'Default SMS App',
                                  subtitle: _smsStatus.isDefaultSms
                                      ? (strings.isTaglish
                                          ? 'Hinto Muna ang default SMS app mo'
                                          : 'Hinto Muna handles your incoming SMS')
                                      : (strings.isTaglish
                                          ? 'Opsyonal: gawing default SMS app'
                                          : 'Optional: replace your default Messages app'),
                                  trailing: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _smsStatus.isDefaultSms
                                          ? palette.brandTint
                                          : palette.tint,
                                      borderRadius: AppRadius.borderPill,
                                    ),
                                    child: Text(
                                      _smsStatus.isDefaultSms
                                          ? 'Active'
                                          : 'Set',
                                      style: AppTypography.label.copyWith(
                                        fontSize: 12,
                                        color: _smsStatus.isDefaultSms
                                            ? palette.brandDark
                                            : palette.ink,
                                      ),
                                    ),
                                  ),
                                  onTap: _requestDefaultSmsRole,
                                ),
                                const Divider(indent: 56, height: 1),
                                _SettingsActionRow(
                                  iconName: 'shield-check',
                                  title: strings.isTaglish
                                      ? 'SMS Listener Permission'
                                      : 'Live SMS Listener',
                                  subtitle: _smsStatus.hasSmsPermissions
                                      ? (strings.isTaglish
                                          ? 'Naka-on — awtomatikong sumusuri offline'
                                          : 'Active — scanning incoming texts offline')
                                      : (strings.isTaglish
                                          ? 'Payagan para awtomatikong mabantayan ang texts'
                                          : 'Grant SMS access for instant offline alerts'),
                                  trailing: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _smsStatus.hasSmsPermissions
                                          ? palette.brandTint
                                          : palette.tint,
                                      borderRadius: AppRadius.borderPill,
                                    ),
                                    child: Text(
                                      _smsStatus.hasSmsPermissions
                                          ? 'Granted'
                                          : 'Enable',
                                      style: AppTypography.label.copyWith(
                                        fontSize: 12,
                                        color: _smsStatus.hasSmsPermissions
                                            ? palette.brandDark
                                            : palette.ink,
                                      ),
                                    ),
                                  ),
                                  onTap: _requestSmsPermissions,
                                ),
                                const Divider(indent: 56, height: 1),
                                _SettingsSwitchRow(
                                  iconName: 'alert-triangle',
                                  title: strings.isTaglish
                                      ? 'Babala sa Scam SMS'
                                      : 'Instant Scam Alerts',
                                  subtitle: strings.isTaglish
                                      ? 'Mag-notify agad kapag may pumasok na scam text'
                                      : 'Notify immediately when a risky SMS arrives',
                                  value: _smsStatus.autoAlertEnabled,
                                  onChanged: _toggleAutoAlert,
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

                // 2. APPEARANCE
                StaggeredBlurReveal(
                  index: 1,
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
                                _SettingsSwitchRow(
                                  iconName: 'type',
                                  title: strings.largeTextTitle,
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

                // 3. LANGUAGE
                StaggeredBlurReveal(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionEyebrow(strings.sectionLanguage),
                      SurfaceCard(
                        padding: const EdgeInsets.all(8),
                        child: _LanguageSegmentedControl(
                          selected: widget.settings.language,
                          onSelected: _selectLanguage,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 4. SCANNER & FEEDBACK
                StaggeredBlurReveal(
                  index: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionEyebrow(strings.sectionScanner),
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
                                _AnimatedMascotPreviewStrip(
                                  visible: widget.settings.showMascot,
                                  spec: _moodSpecs[_moodIndex],
                                  index: _moodIndex,
                                  total: _moodSpecs.length,
                                  isTaglish: strings.isTaglish,
                                  onTap: _cycleMood,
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

                // 5. PRIVACY & DATA
                StaggeredBlurReveal(
                  index: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionEyebrow(strings.sectionPrivacy),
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
                                  iconName: 'wifi-off',
                                  iconColor: palette.riskLow,
                                  iconBgColor: palette.riskLowTint,
                                  title: strings.offlineGuaranteeTitle,
                                  subtitle: strings.offlineGuaranteeSubtitle,
                                  trailing: const _VerifiedPill(),
                                  stackTrailingOnLargeText: true,
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'shield-check',
                                  iconColor: palette.brand,
                                  iconBgColor: palette.brandTint,
                                  title: strings.rulesDbTitle,
                                  trailing: Text(
                                    _rulesVersion,
                                    style: AppTypography.mono.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                  stackTrailingOnLargeText: true,
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'refresh-cw',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: strings.replayOnboardingRow,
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
                                const _InsetDivider(),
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
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 6. ABOUT
                StaggeredBlurReveal(
                  index: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionEyebrow(strings.sectionAbout),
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
                                  leadingWidget: _IconBadgeFrame(
                                    backgroundColor: palette.brandTint,
                                    child: HintoLogo(
                                      size: 17,
                                      color: palette.brand,
                                    ),
                                  ),
                                  title: 'Hinto Muna',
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
                                  iconName: 'globe',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: strings.isTaglish
                                      ? 'Gawa ni Raphael Dale Ogbac'
                                      : 'Created by Raphael Dale Ogbac',
                                  subtitle: 'Pixel6 · b0urbonn.github.io',
                                  trailing: PixelIcon(
                                    'external-link',
                                    size: 15,
                                    color: palette.muted,
                                  ),
                                  onTap: () => _openExternalLink(
                                    'https://b0urbonn.github.io',
                                    fallbackCopyText:
                                        'https://b0urbonn.github.io',
                                    fallbackToast: strings.isTaglish
                                        ? 'Nakopya ang link: b0urbonn.github.io'
                                        : 'Copied link: b0urbonn.github.io',
                                  ),
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'message-square',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: strings.isTaglish
                                      ? 'Mag-report ng Scam Pattern'
                                      : 'Report a Scam Pattern',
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
                                    fallbackToast: strings.isTaglish
                                        ? 'Nakopya ang email: infotech.dale03@gmail.com'
                                        : 'Copied email: infotech.dale03@gmail.com',
                                  ),
                                ),
                                const _InsetDivider(),
                                _SettingsActionRow(
                                  iconName: 'link',
                                  iconColor: palette.inkSoft,
                                  iconBgColor: palette.tint,
                                  title: 'Facebook',
                                  subtitle: 'fb.com/deyllee',
                                  trailing: PixelIcon(
                                    'external-link',
                                    size: 15,
                                    color: palette.muted,
                                  ),
                                  onTap: () => _openExternalLink(
                                    'https://www.facebook.com/deyllee',
                                    fallbackCopyText:
                                        'https://www.facebook.com/deyllee',
                                    fallbackToast: strings.isTaglish
                                        ? 'Nakopya ang link: fb.com/deyllee'
                                        : 'Copied link: fb.com/deyllee',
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

class _OfflineStatusPill extends StatelessWidget {
  const _OfflineStatusPill();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.riskLowTint,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: palette.riskLowBorder,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: palette.riskLow,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '0 Permissions · Offline',
              style: AppTypography.label.copyWith(
                fontSize: 12,
                color: palette.brandDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerifiedPill extends StatelessWidget {
  const _VerifiedPill();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: palette.riskLowTint,
        borderRadius: AppRadius.borderPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: palette.riskLow,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            'Verified',
            style: AppTypography.label.copyWith(
              fontSize: 12,
              color: palette.riskLow,
            ),
          ),
        ],
      ),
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
                        // Brand accent strip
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
                        // Mini surface card inside device swatch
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
  });

  final AppLanguage selected;
  final ValueChanged<AppLanguage> onSelected;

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
                    onTap: () => onSelected(AppLanguage.english),
                  ),
                ),
                Expanded(
                  child: _SegmentOption(
                    label: AppLanguage.taglish.label,
                    selected: !isEnglish,
                    activeColor: activeTextColor,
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
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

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
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTypography.label.copyWith(
                    fontSize: 14.5,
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

@immutable
class _MoodPreviewSpec {
  const _MoodPreviewSpec({
    required this.mood,
    required this.labelEn,
    required this.labelTl,
    required this.captionEn,
    required this.captionTl,
  });

  final BantayMood mood;
  final String labelEn;
  final String labelTl;
  final String captionEn;
  final String captionTl;
}

class _AnimatedMascotPreviewStrip extends StatelessWidget {
  const _AnimatedMascotPreviewStrip({
    required this.visible,
    required this.spec,
    required this.index,
    required this.total,
    required this.isTaglish,
    required this.onTap,
  });

  final bool visible;
  final _MoodPreviewSpec spec;
  final int index;
  final int total;
  final bool isTaglish;
  final VoidCallback onTap;

  Color _accentFor(BantayMood mood, AppPalette palette) {
    return switch (mood) {
      BantayMood.danger => palette.riskHigh,
      BantayMood.caution => palette.riskMedium,
      BantayMood.idle ||
      BantayMood.listening ||
      BantayMood.scanning ||
      BantayMood.calm ||
      BantayMood.celebrate =>
        palette.brand,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final accent = _accentFor(spec.mood, palette);
    final moodLabel = isTaglish ? spec.labelTl : spec.labelEn;
    final moodCaption = isTaglish ? spec.captionTl : spec.captionEn;
    final tapHint = isTaglish ? 'Pindutin' : 'Tap';

    final Widget content = visible
        ? Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
            child: Semantics(
              button: true,
              label: isTaglish
                  ? 'Preview ni Bantay: $moodLabel. Pindutin para magpalit ng ekspresyon.'
                  : 'Bantay preview: $moodLabel. Tap to cycle expressions.',
              child: Material(
                color: palette.canvas,
                borderRadius: AppRadius.borderSm,
                child: InkWell(
                  borderRadius: AppRadius.borderSm,
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.borderSm,
                      border: Border.all(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      ),
                    ),
                    child: Row(
                      children: [
                        BantayMascot(
                          mood: spec.mood,
                          size: 46,
                          interactive: false,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 2,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  Text(
                                    moodLabel,
                                    style: AppTypography.label.copyWith(
                                      fontSize: 13.5,
                                      color: palette.ink,
                                    ),
                                  ),
                                  Text(
                                    '· ${index + 1}/$total',
                                    style: AppTypography.monoSmall.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                moodCaption,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.meta.copyWith(
                                  fontSize: 12.5,
                                  color: palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (textScale < 1.5) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: AppRadius.borderPill,
                              border: Border.all(
                                color: palette.line,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              tapHint,
                              style: AppTypography.label.copyWith(
                                fontSize: 11.5,
                                color: palette.inkSoft,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          )
        : const SizedBox.shrink();

    if (disableAnimations) {
      return content;
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: content,
    );
  }
}
