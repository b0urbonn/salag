import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/bubble/deepfake_bubble_controller.dart';
import '../core/data/app_changelog.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/call_block_models.dart';
import '../core/models/scam_models.dart';
import '../core/models/web_guard_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/pro/pro_entitlement.dart';
import '../core/storage/local_store.dart';
import '../theme/app_tokens.dart';
import '../widgets/bubble_disclosure_dialog.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/prominent_disclosure_dialog.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'changelog_screen.dart';
import 'directory_hotlines_screen.dart';
import 'info_document_screen.dart';
import 'pro_paywall_screen.dart';

/// Dedicated Settings Screen (`Tab 4: Settings`) opening with a sleek compact
/// [GuardiaHeroCanopy] brand header followed by 5 Apple-style inset-grouped
/// sections: Protection, Appearance (with 4 micro-UI theme swatches),
/// Preferences, Data & Guide, and Help, Legal & About.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.history,
    this.callGuardHistory = const [],
    this.rulesVersion,
    required this.onUpdateSettings,
    required this.onClearHistory,
    required this.onReplayOnboarding,
    required this.androidBridge,
    this.store,
    this.aiEngineLabel = 'Offline',
    this.onOpenChat,
    this.onOpenLearn,
    this.onOpenWebGuard,
    this.onOpenAdwareGuard,
    this.webGuardActive,
    this.webGuardBlockedCount = 0,
    this.showBackButton = false,
  });

  final AppSettings settings;
  final List<AnalysisResult> history;
  final List<CallGuardHistoryEntry> callGuardHistory;
  final String? rulesVersion;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onClearHistory;
  final VoidCallback onReplayOnboarding;
  final AndroidBridge androidBridge;
  final LocalStore? store;
  final String aiEngineLabel;
  final VoidCallback? onOpenChat;
  final VoidCallback? onOpenLearn;
  final VoidCallback? onOpenWebGuard;
  final VoidCallback? onOpenAdwareGuard;
  final bool? webGuardActive;
  final int webGuardBlockedCount;
  final bool showBackButton;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  String get _effectiveRulesVersion =>
      widget.rulesVersion ?? AppReleaseInfo.bundledRulesVersion;

  SmsGuardStatus _smsStatus = const SmsGuardStatus();
  CallScreeningStatus _callScreeningStatus = const CallScreeningStatus();
  WebGuardStatus _webGuardStatus = const WebGuardStatus();
  late DeepfakeBubbleController _bubbleController;
  final ValueNotifier<int> _protectionSheetRev = ValueNotifier<int>(0);
  bool _togglingBubble = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bubbleController = DeepfakeBubbleController(bridge: widget.androidBridge);
    _bubbleController.addListener(_onBubbleChanged);
    unawaited(_loadStatuses());
    unawaited(_bubbleController.refresh());
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.androidBridge != widget.androidBridge) {
      _bubbleController.removeListener(_onBubbleChanged);
      _bubbleController.dispose();
      _bubbleController = DeepfakeBubbleController(bridge: widget.androidBridge);
      _bubbleController.addListener(_onBubbleChanged);
      unawaited(_loadStatuses());
      unawaited(_bubbleController.refresh());
    }
    if (oldWidget.settings != widget.settings ||
        oldWidget.webGuardActive != widget.webGuardActive ||
        oldWidget.webGuardBlockedCount != widget.webGuardBlockedCount ||
        oldWidget.aiEngineLabel != widget.aiEngineLabel ||
        oldWidget.androidBridge != widget.androidBridge) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _protectionSheetRev.value++;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadStatuses());
      unawaited(_bubbleController.refresh());
    }
  }

  @override
  void dispose() {
    _bubbleController.removeListener(_onBubbleChanged);
    _bubbleController.dispose();
    _protectionSheetRev.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onBubbleChanged() {
    if (!mounted) return;
    setState(() {});
    _protectionSheetRev.value++;
  }

  int _proSecretTaps = 0;
  DateTime _proSecretWindowStart = DateTime.fromMillisecondsSinceEpoch(0);

  /// Guardia Lifetime row: opens the paywall on Play builds.
  /// In debug builds only, 7 taps within 3 seconds grants a local Pro unlock.
  Future<void> _handleProRowTap() async {
    final pro = ProEntitlement.instance;
    await pro.ensureInitialized();
    if (!mounted) return;
    if (pro.isDirectEdition) return;
    if (kDebugMode) {
      final now = DateTime.now();
      if (now.difference(_proSecretWindowStart) > const Duration(seconds: 3)) {
        _proSecretTaps = 0;
        _proSecretWindowStart = now;
      }
      _proSecretTaps++;
      if (!pro.isPro && _proSecretTaps >= 7) {
        _proSecretTaps = 0;
        await pro.grantLocalPro();
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Guardia Lifetime unlocked (debug).'),
            ),
          );
        return;
      }
    }
    if (!mounted) return;
    await showProPaywall(
      context,
      isTaglish: widget.settings.language == AppLanguage.taglish,
    );
  }

  Future<void> _loadStatuses() async {
    unawaited(_loadWebGuardStatus());
    final results = await Future.wait<Object>([
      widget.androidBridge.getSmsStatus(),
      widget.androidBridge.getCallScreeningStatus(),
    ]);
    if (!mounted) return;
    setState(() {
      _smsStatus = results[0] as SmsGuardStatus;
      _callScreeningStatus = results[1] as CallScreeningStatus;
    });
    _protectionSheetRev.value++;
  }

  Future<void> _loadWebGuardStatus() async {
    final wgStatus = await widget.androidBridge.getWebGuardStatus();
    if (!mounted) return;
    setState(() => _webGuardStatus = wgStatus);
    _protectionSheetRev.value++;
  }

  Future<void> _requestCallScreeningRole() async {
    _hapticLight();
    final updated = await widget.androidBridge.requestCallScreeningRole();
    if (!mounted) return;
    setState(() => _callScreeningStatus = updated);
    _protectionSheetRev.value++;
    if (updated.isDefaultScreening) {
      final store = widget.store;
      if (store != null) {
        final results = await Future.wait<Object>([
          store.loadCallBlockSettings(),
          store.loadCallBlocklist(),
          store.loadApprovedCallers(),
        ]);
        if (!mounted) return;
        await widget.androidBridge.syncCallBlockConfig(
          settings: results[0] as CallBlockSettings,
          blocklist:
              List<CallRuleNumber>.of(results[1] as List<CallRuleNumber>),
          approved:
              List<CallRuleNumber>.of(results[2] as List<CallRuleNumber>),
        );
      }
    }
  }

  Future<void> _requestSmsPermissions() async {
    _hapticLight();
    if (!_smsStatus.isDefaultSms) {
      await _requestDefaultSmsRole();
      return;
    }
    final updated = await widget.androidBridge.requestSmsPermissions();
    if (!mounted) return;
    setState(() => _smsStatus = updated);
    _protectionSheetRev.value++;
  }

  Future<void> _requestDefaultSmsRole() async {
    _hapticLight();
    final isTl = widget.settings.language == AppLanguage.taglish;
    if (!_smsStatus.isDefaultSms) {
      final consented = await showProminentDisclosureDialog(
        context: context,
        isTaglish: isTl,
      );
      if (!consented || !mounted) return;
    }
    var updated = await widget.androidBridge.requestDefaultSmsRole();
    if (!mounted) return;
    if (updated.isDefaultSms &&
        (!updated.hasSmsPermissions ||
            !updated.hasNotificationPermission ||
            !updated.hasContactsPermission)) {
      updated = await widget.androidBridge.requestSmsPermissions();
      if (!mounted) return;
    }
    setState(() => _smsStatus = updated);
    _protectionSheetRev.value++;
  }

  Future<void> _toggleAutoAlert(bool next) async {
    _hapticSelection();
    await widget.androidBridge.setAutoAlertEnabled(next);
    final updated = await widget.androidBridge.getSmsStatus();
    if (!mounted) return;
    setState(() => _smsStatus = updated);
    _protectionSheetRev.value++;
  }

  void _showBubbleSnackBar(String message, {VoidCallback? dismissSheet}) {
    dismissSheet?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Floating Deepfake Bubble row: OFF by default. Enabling requires the
  /// prominent disclosure, then Android's "Appear on top" grant, then the
  /// native service start. Tapping while enabled hides/shows the bubble (or
  /// re-requests overlay permission when Android revoked it).
  Future<void> _toggleBubble({VoidCallback? dismissSheet}) async {
    if (_togglingBubble) return;
    _togglingBubble = true;
    try {
      _hapticLight();
      final bubble = _bubbleController;
      final isTl = widget.settings.language == AppLanguage.taglish;
      if (bubble.enabled) {
        if (!bubble.hasOverlayPermission) {
          final granted = await widget.androidBridge.requestOverlayPermission();
          await bubble.refresh();
          if (!mounted) return;
          if (!granted && !bubble.hasOverlayPermission) {
            _showBubbleSnackBar(
              isTl
                  ? 'Kailangan ng "Appear on top" permission para gumana ang bubble.'
                  : 'The "Appear on top" permission is required for the bubble.',
              dismissSheet: dismissSheet,
            );
            return;
          }
          final ok = await bubble.enable();
          if (!mounted) return;
          if (!ok) {
            _showBubbleSnackBar(
              isTl
                  ? 'Hindi masimulan ang bubble sa device na ito.'
                  : 'The bubble could not be started on this device.',
              dismissSheet: dismissSheet,
            );
          }
          return;
        }
        if (bubble.hidden) {
          await bubble.showBubble();
        } else {
          await bubble.hide();
        }
        return;
      }
      if (!bubble.loaded) {
        await bubble.refresh();
        if (!mounted) return;
      }
      final consented = await showBubbleDisclosureDialog(
        context: context,
        isTaglish: isTl,
      );
      if (!consented || !mounted) return;
      final granted = await widget.androidBridge.requestOverlayPermission();
      await bubble.refresh();
      if (!mounted) return;
      if (!granted && !bubble.hasOverlayPermission) {
        _showBubbleSnackBar(
          isTl
              ? 'Kailangan ng "Appear on top" permission para gumana ang bubble.'
              : 'The "Appear on top" permission is required for the bubble.',
          dismissSheet: dismissSheet,
        );
        return;
      }
      final ok = await bubble.enable();
      if (!mounted) return;
      if (!ok) {
        _showBubbleSnackBar(
          isTl
              ? 'Hindi masimulan ang bubble sa device na ito.'
              : 'The bubble could not be started on this device.',
          dismissSheet: dismissSheet,
        );
      }
    } finally {
      _togglingBubble = false;
    }
  }

  Future<void> _disableBubble() async {
    if (_togglingBubble) return;
    _togglingBubble = true;
    try {
      _hapticSelection();
      await _bubbleController.disable();
    } finally {
      _togglingBubble = false;
    }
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

  Future<void> _promptNickname() async {
    _hapticLight();
    final isTl = widget.settings.language == AppLanguage.taglish;
    final controller =
        TextEditingController(text: widget.settings.nickname);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final dialogPalette = dialogContext.palette;
        return AlertDialog(
          backgroundColor: dialogPalette.surface,
          title: Text(
            isTl ? 'Palayaw' : 'Nickname',
            style: AppTypography.title.copyWith(color: dialogPalette.ink),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: isTl ? 'hal. Juan' : 'e.g. Juan',
              isDense: true,
            ),
            onSubmitted: (value) =>
                Navigator.of(dialogContext).pop(value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isTl ? 'Kanselahin' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text),
              child: Text(isTl ? 'I-save' : 'Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final trimmed = result.trim();
    if (trimmed == widget.settings.nickname.trim()) return;
    widget.onUpdateSettings(widget.settings.copyWith(nickname: trimmed));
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

  void _openChangelog() {
    _hapticSelection();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return ChangelogScreen(
            settings: widget.settings,
            androidBridge: widget.androidBridge,
            rulesVersion: _effectiveRulesVersion,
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

  void _popSheetThen(BuildContext? sheetContext, VoidCallback action) {
    if (sheetContext != null &&
        sheetContext.mounted &&
        Navigator.of(sheetContext).canPop()) {
      Navigator.of(sheetContext).pop();
    }
    action();
  }

  /// Protection rows shared by the Settings entry point and the
  /// Configure Protection bottom sheet.
  List<Widget> _protectionRows(bool isTl, {BuildContext? sheetContext}) {
    final palette = (sheetContext ?? context).palette;
    return [
      _SettingsActionRow(
        iconName: 'message-square',
        iconTone: GuardiaTone.brand,
        title: 'Default SMS App',
        subtitle: _smsStatus.isDefaultSms
            ? (isTl ? 'Humahawak ng papasok na SMS' : 'Handles incoming SMS')
            : (isTl
                ? 'Kailangan para gumana ang SMS guard'
                : 'Required for SMS guard'),
        trailing: _statusPill(
          palette,
          label: _smsStatus.isDefaultSms
              ? (isTl ? 'Aktibo' : 'Active')
              : (isTl ? 'Itakda' : 'Set'),
          active: _smsStatus.isDefaultSms,
        ),
        stackTrailingOnLargeText: true,
        onTap: _requestDefaultSmsRole,
      ),
      const _InsetDivider(),
      _SettingsActionRow(
        iconName: 'shield-check',
        iconTone: GuardiaTone.brand,
        title: isTl ? 'SMS at Contacts Access' : 'SMS & Contacts Access',
        subtitle: _smsStatus.hasSmsPermissions
            ? (isTl
                ? 'Pinayagan — lokal na pag-scan'
                : 'Granted — on-device scanning')
            : (isTl
                ? 'Kailangan ng Default SMS role'
                : 'Needs Default SMS role first'),
        trailing: _statusPill(
          palette,
          label: _smsStatus.hasSmsPermissions
              ? (isTl ? 'Pinayagan' : 'Granted')
              : (isTl ? 'I-enable' : 'Enable'),
          active: _smsStatus.hasSmsPermissions,
        ),
        stackTrailingOnLargeText: true,
        onTap: _requestSmsPermissions,
      ),
      const _InsetDivider(),
      _SettingsSwitchRow(
        iconName: 'alert-triangle',
        title: isTl ? 'Babala sa Scam SMS' : 'Instant Scam Alerts',
        subtitle: isTl ? 'Alert sa scam texts' : 'Alerts on scam texts',
        value: _smsStatus.autoAlertEnabled,
        onChanged: _toggleAutoAlert,
      ),
      const _InsetDivider(),
      _SettingsActionRow(
        iconName: 'phone-off',
        iconTone: GuardiaTone.danger,
        title: 'Call Screening',
        subtitle: _callScreeningStatus.isDefaultScreening
            ? (isTl
                ? 'Sine-screen ang mga papasok na tawag'
                : 'Screens incoming calls')
            : (isTl
                ? 'Gawing Caller ID & Spam app'
                : 'Set as Caller ID & Spam app'),
        trailing: _statusPill(
          palette,
          label: _callScreeningStatus.isDefaultScreening
              ? (isTl ? 'Aktibo' : 'Active')
              : (isTl ? 'I-enable' : 'Enable'),
          active: _callScreeningStatus.isDefaultScreening,
        ),
        stackTrailingOnLargeText: true,
        onTap: _requestCallScreeningRole,
      ),
      // Single merged floating control: the Floating Bubble subsumes the legacy
      // call-status pill, so only the bubble row is shown.
      const _InsetDivider(),
      ListenableBuilder(
        listenable: _bubbleController,
        builder: (context, _) {
          final bubble = _bubbleController;
          final palette = context.palette;
          final needsPermission =
              bubble.enabled && !bubble.hasOverlayPermission;
          final bubbleLabel = needsPermission
              ? (isTl ? 'Kailangan' : 'Permission needed')
              : bubble.enabled
                  ? (bubble.hidden
                      ? (isTl ? 'Nakatago' : 'Hidden')
                      : (isTl ? 'Aktibo' : 'On'))
                  : (isTl ? 'Naka-off' : 'Off');
          final statusPill = _statusPill(
            palette,
            label: bubbleLabel,
            active: bubble.enabled && !needsPermission,
            warning: needsPermission,
          );
          final Widget trailing = bubble.enabled
              ? Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    statusPill,
                    Semantics(
                      button: true,
                      label: isTl
                          ? 'I-off ang Floating Bubble'
                          : 'Turn off Floating Bubble',
                      child: Material(
                        color: palette.riskHighTint,
                        borderRadius: AppRadius.borderPill,
                        child: InkWell(
                          onTap: _disableBubble,
                          borderRadius: AppRadius.borderPill,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4.5,
                            ),
                            child: Text(
                              isTl ? 'I-off' : 'Turn off',
                              style: AppTypography.label.copyWith(
                                fontSize: 12,
                                color: palette.riskHigh,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : statusPill;
          return _SettingsActionRow(
            iconName: 'layers',
            iconTone: needsPermission
                ? GuardiaTone.warning
                : bubble.enabled
                    ? GuardiaTone.success
                    : GuardiaTone.brand,
            title: 'Floating Bubble (Deepfake)',
            subtitle: needsPermission
                ? (isTl
                    ? 'I-tap para ibigay ulit ang "Appear on top"'
                    : 'Tap to re-grant "Appear on top" permission')
                : bubble.enabled
                    ? (isTl
                        ? 'Bubble sa ibabaw ng apps'
                        : 'Bubble over other apps')
                    : (isTl
                        ? 'Deepfake scan kahit nasa ibang app'
                        : 'Deepfake scan from any app'),
            trailing: trailing,
            stackTrailingOnLargeText: true,
            onTap: () => _toggleBubble(
              dismissSheet: sheetContext == null
                  ? null
                  : () {
                      if (sheetContext.mounted &&
                          (ModalRoute.of(sheetContext)?.isCurrent ?? false)) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
            ),
          );
        },
      ),
      if (widget.onOpenWebGuard != null) ...[
        const _InsetDivider(),
        _SettingsActionRow(
          iconName: 'globe',
          iconTone: (widget.webGuardActive ?? _webGuardStatus.isRunning)
              ? GuardiaTone.success
              : GuardiaTone.brand,
          title: 'Web Guard (Website Blocker)',
          subtitle: (widget.webGuardActive ?? _webGuardStatus.isRunning)
              ? (() {
                  final count = widget.webGuardBlockedCount > 0
                      ? widget.webGuardBlockedCount
                      : _webGuardStatus.blockedCount;
                  return count > 0
                      ? (isTl
                          ? 'Aktibo · $count na-block'
                          : 'Active · $count blocked')
                      : (isTl
                          ? 'Aktibo · on-device filter'
                          : 'Active · on-device filter');
                })()
              : (isTl
                  ? 'Nagba-block ng masamang sites'
                  : 'Blocks bad sites & pop-ups'),
          trailing: _statusPill(
            palette,
            label: (widget.webGuardActive ?? _webGuardStatus.isRunning)
                ? (isTl ? 'Aktibo' : 'Active')
                : (isTl ? 'Naka-off' : 'Off'),
            active: widget.webGuardActive ?? _webGuardStatus.isRunning,
          ),
          stackTrailingOnLargeText: true,
          onTap: () => _popSheetThen(sheetContext, widget.onOpenWebGuard!),
        ),
      ],
      if (widget.onOpenAdwareGuard != null) ...[
        const _InsetDivider(),
        _SettingsActionRow(
          iconName: 'shield-search',
          iconTone: GuardiaTone.warning,
          title: 'Adware Cleaner',
          subtitle: isTl ? 'OEM bloat at pop-up apps' : 'OEM bloat & pop-up apps',
          trailing: ListenableBuilder(
            listenable: ProEntitlement.instance,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!ProEntitlement.instance.isPro)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: PixelIcon(
                      'lock',
                      size: 14,
                      color: palette.muted,
                    ),
                  ),
                PixelIcon(
                  'chevron-right',
                  size: 16,
                  color: palette.muted,
                ),
              ],
            ),
          ),
          onTap: () => _popSheetThen(sheetContext, widget.onOpenAdwareGuard!),
        ),
      ],
      if (widget.onOpenChat != null) ...[
        const _InsetDivider(),
        _SettingsActionRow(
          iconName: 'cpu-ai',
          iconTone: GuardiaTone.brand,
          title: 'Guardia AI Engine',
          subtitle: isTl
              ? 'Offline, On-Device o Cloud'
              : 'Offline, On-Device or Cloud',
          trailing: _statusPill(
            palette,
            label: widget.aiEngineLabel,
            active: true,
          ),
          stackTrailingOnLargeText: true,
          onTap: () => _popSheetThen(sheetContext, widget.onOpenChat!),
        ),
      ],
    ];
  }

  void _showProtectionSheet() {
    _hapticSelection();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return ValueListenableBuilder<int>(
          valueListenable: _protectionSheetRev,
          builder: (ctx, _, _) {
            final palette = ctx.palette;
            final isTl = widget.settings.language == AppLanguage.taglish;
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Protection',
                      style: AppTypography.title.copyWith(color: palette.ink),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: AppRadius.borderLg,
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                          children: _protectionRows(
                            isTl,
                            sheetContext: sheetContext,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showContactSheet(bool isTl) {
    _hapticSelection();
    const email = 'infotech.dale03@gmail.com';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.surface,
      showDragHandle: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        Widget action(String iconName, String label, String subject) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: palette.tint,
              borderRadius: AppRadius.borderLg,
              child: InkWell(
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openExternalLink(
                    'mailto:$email?subject=${Uri.encodeComponent(subject)}',
                    fallbackCopyText: email,
                    fallbackToast: isTl
                        ? 'Nakopya ang email: $email'
                        : 'Copied email: $email',
                  );
                },
                borderRadius: AppRadius.borderLg,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      PixelIcon(iconName, size: 18, color: palette.ink),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          style: AppTypography.label.copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      PixelIcon(
                        'chevron-right',
                        size: 15,
                        color: palette.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isTl ? 'Makipag-ugnayan' : 'Get in touch',
                  style: AppTypography.title.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 12),
                action(
                  'alert-triangle',
                  isTl ? 'I-report ang Bug' : 'Report a Bug',
                  'Guardia Bug Report',
                ),
                action(
                  'sparkles',
                  isTl ? 'Humiling ng Feature' : 'Request a Feature',
                  'Guardia Feature Request',
                ),
                action(
                  'message-square',
                  isTl ? 'Mag-message' : 'Send a Message',
                  'Guardia',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusPill(
    AppPalette palette, {
    required String label,
    required bool active,
    bool warning = false,
  }) {
    final bgColor = warning
        ? palette.riskMediumTint
        : active
            ? palette.brandTint
            : palette.surfaceMuted;
    final fgColor = warning
        ? palette.riskMedium
        : active
            ? (palette.isDark ? palette.brandLight : palette.brandDark)
            : palette.ink;
    final borderColor = warning
        ? palette.riskMediumBorder
        : active && palette.showDefaultCardBorder
            ? palette.brandBorder
            : null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.borderPill,
        border: borderColor != null
            ? Border.all(
                color: borderColor,
                width: palette.cardBorderWidth,
              )
            : null,
      ),
      child: Text(
        label,
        style: AppTypography.label.copyWith(
          fontSize: 12,
          color: fgColor,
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

    final Widget scrollContent = SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: widget.showBackButton
            ? 36
            : FloatingPillNav.bottomClearance(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Plain Settings header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 50,
                          child: widget.showBackButton
                              ? Tooltip(
                                  message: strings.back,
                                  child: SpringButton(
                                    onPressed: () =>
                                        Navigator.of(context).maybePop(),
                                    haptic: widget.settings.hapticsEnabled,
                                    borderRadius: AppRadius.borderPill,
                                    semanticLabel: strings.back,
                                    child: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: palette.surface,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: palette.line),
                                      ),
                                      alignment: Alignment.center,
                                      child: PixelIcon(
                                        'arrow-right',
                                        size: 18,
                                        color: palette.ink,
                                        flipX: true,
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              strings.settingsTitle,
                              style: AppTypography.h1.copyWith(
                                color: palette.ink,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 50),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Offline-first · Rules $_effectiveRulesVersion · ${AppReleaseInfo.appVersionLabel}',
                      textAlign: TextAlign.center,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 5 Clean Apple-Style Inset-Grouped Sections
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 0. GUARDIA LIFETIME (one-time unlock)
                    StaggeredBlurReveal(
                      index: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const EditorialSectionHeader(
                            title: 'GUARDIA LIFETIME',
                            leadingIcon: 'sparkles',
                            padding:
                                EdgeInsets.only(left: 6, right: 6, bottom: 8),
                          ),
                          SurfaceCard(
                            padding: const EdgeInsets.all(16),
                            child: ListenableBuilder(
                              listenable: ProEntitlement.instance,
                              builder: (context, _) {
                                final pro = ProEntitlement.instance;
                                final isPro = pro.isPro;
                                final isDirect = pro.isDirectEdition;
                                final palette = context.palette;
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: palette.brandTint,
                                            borderRadius:
                                                AppRadius.borderMd,
                                          ),
                                          alignment: Alignment.center,
                                          child: PixelIcon(
                                            'sparkles',
                                            size: 20,
                                            color: palette.brand,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Guardia Lifetime',
                                                style: AppTypography.label
                                                    .copyWith(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: palette.ink,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                isDirect
                                                    ? (isTl
                                                        ? 'Direct Edition · naka-unlock'
                                                        : 'Direct Edition · unlocked')
                                                    : isPro
                                                        ? (isTl
                                                            ? 'Aktibo ang Lifetime'
                                                            : 'Lifetime Active')
                                                        : (isTl
                                                            ? 'Isang beses · deepfake, AI brains, Adware Cleaner'
                                                            : 'One-time · deepfake, AI brains, Adware Cleaner'),
                                                style: AppTypography.meta
                                                    .copyWith(
                                                  fontSize: 12,
                                                  color: palette.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isPro)
                                          _statusPill(
                                            palette,
                                            label: isDirect
                                                ? 'DIRECT'
                                                : 'LIFETIME',
                                            active: true,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    if (isPro)
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.brandTint,
                                          borderRadius: AppRadius.borderPill,
                                        ),
                                        child: Text(
                                          isTl
                                              ? 'Lahat ng premium features unlocked'
                                              : 'All premium features unlocked',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.label.copyWith(
                                            fontSize: 12.5,
                                            color: palette.isDark
                                                ? palette.brandLight
                                                : palette.brandDark,
                                          ),
                                        ),
                                      )
                                    else
                                      PrimaryButton(
                                        label: isTl
                                            ? 'Bilhin ang Lifetime · ${pro.priceLabel ?? '₱499'}'
                                            : 'Buy Lifetime · ${pro.priceLabel ?? '₱499'}',
                                        leadingIcon: 'sparkles',
                                        minHeight: 46,
                                        onPressed: () =>
                                            unawaited(_handleProRowTap()),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    // 1. PROTECTION (SMS & CALL GUARD)
                    StaggeredBlurReveal(
                      index: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const EditorialSectionHeader(
                            title: 'PROTECTION',
                            leadingIcon: 'shield-check',
                            padding:
                                EdgeInsets.only(left: 6, right: 6, bottom: 8),
                          ),
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: ClipRRect(
                              borderRadius: AppRadius.borderLg,
                              child: Material(
                                type: MaterialType.transparency,
                                child: _SettingsActionRow(
                                  iconName: 'shield-check',
                                  iconTone: GuardiaTone.brand,
                                  title: isTl
                                      ? 'I-configure ang Protection'
                                      : 'Configure Protection',
                                  subtitle: isTl
                                      ? 'SMS, tawag, bubble, web at AI guards'
                                      : 'SMS, calls, bubble, web & AI guards',
                                  trailing: PixelIcon(
                                    'chevron-right',
                                    size: 16,
                                    color: palette.muted,
                                  ),
                                  stackTrailingOnLargeText: true,
                                  onTap: _showProtectionSheet,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 2. APPEARANCE (4 Micro-UI Theme Swatches + Language + Large Text)
                    StaggeredBlurReveal(
                      index: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          EditorialSectionHeader(
                            title: strings.sectionAppearance,
                            leadingIcon: 'palette',
                            padding: const EdgeInsets.only(
                              left: 6,
                              right: 6,
                              bottom: 8,
                            ),
                          ),
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: ClipRRect(
                              borderRadius: AppRadius.borderLg,
                              child: Material(
                                type: MaterialType.transparency,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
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
                                      hapticsEnabled:
                                          widget.settings.hapticsEnabled,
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
                          const EditorialSectionHeader(
                            title: 'PREFERENCES',
                            leadingIcon: 'sliders',
                            padding:
                                EdgeInsets.only(left: 6, right: 6, bottom: 8),
                          ),
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: ClipRRect(
                              borderRadius: AppRadius.borderLg,
                              child: Material(
                                type: MaterialType.transparency,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _SettingsActionRow(
                                      leadingWidget: _NicknameAvatar(
                                        nickname: widget.settings.nickname,
                                      ),
                                      title: isTl ? 'Palayaw' : 'Nickname',
                                      subtitle: widget.settings.nickname
                                              .trim()
                                              .isEmpty
                                          ? (isTl
                                              ? 'Opsyonal — ipapakita sa Home greeting'
                                              : 'Optional — shown in your Home greeting')
                                          : '"${widget.settings.nickname.trim()}"',
                                      trailing: PixelIcon(
                                        'chevron-right',
                                        size: 16,
                                        color: palette.muted,
                                      ),
                                      onTap: _promptNickname,
                                    ),
                                    const _InsetDivider(),
                                    _SettingsSwitchRow(
                                      iconName: 'zap',
                                      title: strings.scanAnimTitle,
                                      subtitle: strings.scanAnimSubtitle,
                                      value:
                                          widget.settings.scanAnimationEnabled,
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
                          const EditorialSectionHeader(
                            title: 'DATA & GUIDE',
                            leadingIcon: 'clock',
                            padding:
                                EdgeInsets.only(left: 6, right: 6, bottom: 8),
                          ),
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: ClipRRect(
                              borderRadius: AppRadius.borderLg,
                              child: Material(
                                type: MaterialType.transparency,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _SettingsActionRow(
                                      iconName: 'trash',
                                      iconTone: hasHistory
                                          ? GuardiaTone.danger
                                          : GuardiaTone.neutral,
                                      iconColor: hasHistory
                                          ? palette.riskHigh
                                          : palette.disabledInk,
                                      iconBgColor: hasHistory
                                          ? palette.riskHighTint
                                          : palette.surfaceMuted,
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
                                      iconTone: GuardiaTone.neutral,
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
                          const EditorialSectionHeader(
                            title: 'HELP, LEGAL & ABOUT',
                            leadingIcon: 'info',
                            padding:
                                EdgeInsets.only(left: 6, right: 6, bottom: 8),
                          ),
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: ClipRRect(
                              borderRadius: AppRadius.borderLg,
                              child: Material(
                                type: MaterialType.transparency,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (widget.onOpenLearn != null) ...[
                                      _SettingsActionRow(
                                        iconName: 'book-open',
                                        iconTone: GuardiaTone.brand,
                                        title: isTl
                                            ? 'Scam Playbooks at Spotter Quiz'
                                            : 'Learn & Scam Spotter',
                                        subtitle: isTl
                                            ? '20 gabay · 34 drills'
                                            : '20 playbooks · 34 drills',
                                        trailing: PixelIcon(
                                          'chevron-right',
                                          size: 16,
                                          color: palette.muted,
                                        ),
                                        onTap: widget.onOpenLearn!,
                                      ),
                                      const _InsetDivider(),
                                    ],
                                    _SettingsActionRow(
                                      iconName: 'phone-call',
                                      iconTone: GuardiaTone.brand,
                                      title: isTl
                                          ? 'Opisyal na Direktoryo at Hotlines'
                                          : 'Directory & Hotlines',
                                      subtitle: isTl
                                          ? '43 PH hotlines at domains'
                                          : '43 PH hotlines & domains',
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
                                      iconTone: GuardiaTone.brand,
                                      title: isTl
                                          ? 'Paano Gumagana ang Guardia'
                                          : 'How Guardia Works',
                                      subtitle: isTl
                                          ? 'Gabay sa lahat ng features'
                                          : 'Quick guide to all features',
                                      trailing: PixelIcon(
                                        'chevron-right',
                                        size: 16,
                                        color: palette.muted,
                                      ),
                                      onTap: () => _openInfoDocument(
                                        InfoDocType.howItWorks,
                                      ),
                                    ),
                                    const _InsetDivider(),
                                    _SettingsActionRow(
                                      iconName: 'lock',
                                      iconTone: GuardiaTone.brand,
                                      title: isTl
                                          ? 'Patakaran sa Privacy'
                                          : 'Privacy Policy',
                                      subtitle: isTl
                                          ? 'Offline-first · walang Guardia server'
                                          : 'Offline-first · zero Guardia servers',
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
                                      iconTone: GuardiaTone.neutral,
                                      title: isTl
                                          ? 'Mga Tuntunin at Kondisyon'
                                          : 'Terms & Conditions',
                                      subtitle:
                                          'MIT License · second opinion disclaimer',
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
                                      iconName: 'layers',
                                      iconTone: GuardiaTone.brand,
                                      title: isTl
                                          ? 'Mga Update (Changelog)'
                                          : 'Changelog',
                                      subtitle: isTl
                                          ? 'Tingnan kung ano ang bago sa ${AppReleaseInfo.appVersionLabel}'
                                          : 'See what’s new in ${AppReleaseInfo.appVersionLabel}',
                                      trailing: PixelIcon(
                                        'chevron-right',
                                        size: 16,
                                        color: palette.muted,
                                      ),
                                      onTap: _openChangelog,
                                    ),
                                    const _InsetDivider(),
                                    _SettingsActionRow(
                                      iconName: 'message-square',
                                      iconTone: GuardiaTone.neutral,
                                      title: isTl
                                          ? 'Bug Report, Feature Request at Contact'
                                          : 'Bug Report, Feature Request & Contact',
                                      subtitle: 'infotech.dale03@gmail.com',
                                      trailing: PixelIcon(
                                        'chevron-right',
                                        size: 16,
                                        color: palette.muted,
                                      ),
                                      onTap: () => _showContactSheet(isTl),
                                    ),
                                    if (_webGuardStatus.isDirectEdition &&
                                        _webGuardStatus
                                            .supportUrl.isNotEmpty) ...[
                                      const _InsetDivider(),
                                      _SettingsActionRow(
                                        iconName: 'heart',
                                        iconTone: GuardiaTone.warning,
                                        title: isTl
                                            ? 'Suportahan ang Guardia'
                                            : 'Support Guardia',
                                        subtitle: isTl
                                            ? 'Optional lang · walang ma-uunlock, tulong sa maintenance'
                                            : 'Optional · unlocks nothing, helps maintain the app',
                                        trailing: PixelIcon(
                                          'external-link',
                                          size: 16,
                                          color: palette.muted,
                                        ),
                                        onTap: () => _openExternalLink(
                                          _webGuardStatus.supportUrl,
                                          fallbackCopyText:
                                              _webGuardStatus.supportUrl,
                                          fallbackToast: isTl
                                              ? 'Nakopya ang support link.'
                                              : 'Support link copied.',
                                        ),
                                      ),
                                    ],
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
          const SizedBox(height: 26),
          // Footer brand + credit
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  const GuardiaBrandMark(size: 44),
                  const SizedBox(height: 8),
                  Text(
                    'Guardia',
                    style: AppTypography.title.copyWith(color: palette.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isTl
                        ? 'Ginawa ni Dale Ogbac para sa mga Pilipino.'
                        : 'Built by Dale Ogbac for the Filipinos.',
                    textAlign: TextAlign.center,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            palette.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness:
            palette.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: palette.surface,
        systemNavigationBarIconBrightness:
            palette.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: SafeArea(top: true, bottom: false, child: scrollContent),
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
      indent: 52,
      color: context.palette.line,
    );
  }
}

class _InlineLanguageRow extends StatelessWidget {
  const _InlineLanguageRow({
    required this.title,
    required this.selected,
    required this.hapticsEnabled,
    required this.onSelected,
  });

  final String title;
  final AppLanguage selected;
  final bool hapticsEnabled;
  final ValueChanged<AppLanguage> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackControl = constraints.maxWidth < 310 || textScale >= 1.35;
        final control = GuardiaSegmentedControl<AppLanguage>(
          selected: selected,
          hapticsEnabled: hapticsEnabled,
          darkActivePill: false,
          onChanged: onSelected,
          segments: [
            GuardiaSegment(
              value: AppLanguage.english,
              label: AppLanguage.english.label,
            ),
            GuardiaSegment(
              value: AppLanguage.taglish,
              label: AppLanguage.taglish.label,
            ),
          ],
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: stackControl
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: Center(
                            child: PixelIcon(
                              'globe',
                              size: 19,
                              color: palette.inkSoft,
                            ),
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
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Center(
                        child: PixelIcon(
                          'globe',
                          size: 19,
                          color: palette.inkSoft,
                        ),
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
                    SizedBox(width: 186, child: control),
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
          final useTwoByTwo = constraints.maxWidth < 280 || textScale >= 1.45;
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

/// Visual Theme Swatch Card with a miniature micro-UI mockup (tiny canvas,
/// elevated card block, tiny brand CTA pill, and miniature dock) + animated
/// checkmark badge when selected.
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
                    height: 74,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: swatch.canvas,
                      borderRadius: const BorderRadius.all(Radius.circular(13)),
                      border: Border.all(
                        color: isSelected
                            ? palette.brand
                            : palette.lineStrong.withValues(alpha: 0.78),
                        width: isSelected ? 2.0 : 0.9,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: palette.brand.withValues(alpha: 0.14),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : const [],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Mini top bar
                        Row(
                          children: [
                            Container(
                              width: 14,
                              height: 4,
                              decoration: BoxDecoration(
                                color: swatch.ink.withValues(alpha: 0.72),
                                borderRadius: AppRadius.borderPill,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              width: 10,
                              height: 4,
                              decoration: BoxDecoration(
                                color: swatch.brandTint,
                                borderRadius: AppRadius.borderPill,
                                border: Border.all(
                                  color: swatch.brand.withValues(alpha: 0.45),
                                  width: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        // Mini surface card with tiny copy lines + tiny brand CTA pill
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: swatch.surface,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(7),
                              ),
                              border: swatch.showDefaultCardBorder
                                  ? Border.all(
                                      color: swatch.line,
                                      width: 0.9,
                                    )
                                  : null,
                              boxShadow: swatch.isDark
                                  ? const []
                                  : const [
                                      BoxShadow(
                                        color: Color(0x0B0F1512),
                                        blurRadius: 3,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FractionallySizedBox(
                                      widthFactor: 0.72,
                                      child: Container(
                                        height: 3.8,
                                        decoration: BoxDecoration(
                                          color: swatch.ink
                                              .withValues(alpha: 0.85),
                                          borderRadius: AppRadius.borderPill,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3.5),
                                    FractionallySizedBox(
                                      widthFactor: 0.48,
                                      child: Container(
                                        height: 3,
                                        decoration: BoxDecoration(
                                          color: swatch.muted
                                              .withValues(alpha: 0.55),
                                          borderRadius: AppRadius.borderPill,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                // Tiny brand CTA pill inside the mini card
                                Container(
                                  height: 9,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: swatch.brand,
                                    borderRadius: AppRadius.borderPill,
                                  ),
                                  alignment: Alignment.center,
                                  child: FractionallySizedBox(
                                    widthFactor: 0.42,
                                    child: Container(
                                      height: 2.5,
                                      decoration: BoxDecoration(
                                        color: swatch.onBrand
                                            .withValues(alpha: 0.9),
                                        borderRadius: AppRadius.borderPill,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Mini floating nav pill indicator
                        Align(
                          alignment: Alignment.center,
                          child: FractionallySizedBox(
                            widthFactor: 0.62,
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: swatch.ctaFill.withValues(alpha: 0.22),
                                borderRadius: AppRadius.borderPill,
                              ),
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
                            width: 20,
                            height: 20,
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
                              size: 10.5,
                              color: palette.onBrand,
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
            padding: const EdgeInsets.fromLTRB(16, 11, 14, 11),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(
                    child: PixelIcon(
                      iconName,
                      size: 19,
                      color: value ? palette.brand : palette.inkSoft,
                    ),
                  ),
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

class _NicknameAvatar extends StatelessWidget {
  const _NicknameAvatar({required this.nickname});

  final String nickname;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final trimmed = nickname.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.characters.first;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: palette.brandTint,
        shape: BoxShape.circle,
        border: palette.showDefaultCardBorder
            ? Border.all(
                color: palette.brandBorder,
                width: palette.cardBorderWidth,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        initial.toUpperCase(),
        style: AppTypography.label.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: palette.isDark ? palette.brandLight : palette.brandDark,
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    this.iconName,
    this.iconTone = GuardiaTone.neutral,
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
  final GuardiaTone iconTone;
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

  Color _resolvedIconColor(AppPalette palette) {
    if (iconColor != null) return iconColor!;
    return switch (iconTone) {
      GuardiaTone.brand => palette.brand,
      GuardiaTone.danger => palette.riskHigh,
      GuardiaTone.warning => palette.riskMedium,
      GuardiaTone.success => palette.riskLow,
      GuardiaTone.neutral => palette.inkSoft,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackTrailing =
        stackTrailingOnLargeText && trailing != null && textScale >= 1.5;

    final leading = leadingWidget ??
        SizedBox(
          width: 24,
          height: 24,
          child: Center(
            child: PixelIcon(
              iconName!,
              size: 19,
              color: _resolvedIconColor(palette),
            ),
          ),
        );

    final rowContent = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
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
