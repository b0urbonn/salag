import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/learn_content.dart';
import '../core/data/scam_spotter_data.dart';
import '../core/models/call_block_models.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/storage/local_store.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Tab 4: Guardia **CallBlock** — 100% offline Philippine call screening,
/// local Blocklist & Approved List management, Smart Block rules synced to
/// Android `ROLE_CALL_SCREENING` (`GuardiaCallScreeningService`), and instant
/// offline caller number lookup.
class CallBlockScreen extends StatefulWidget {
  const CallBlockScreen({
    super.key,
    required this.settings,
    required this.store,
    required this.androidBridge,
    this.onOpenSettings,
    this.onAskAiAboutNumber,
  });

  final AppSettings settings;
  final LocalStore store;
  final AndroidBridge androidBridge;
  final VoidCallback? onOpenSettings;
  final ValueChanged<String>? onAskAiAboutNumber;

  @override
  State<CallBlockScreen> createState() => _CallBlockScreenState();
}

enum _CallBlockTab { recent, blocklist, approved }

enum _RecentCallFilter { all, blocked, missed, incoming, outgoing }

class _CallBlockScreenState extends State<CallBlockScreen>
    with WidgetsBindingObserver {
  final TextEditingController _lookupController = TextEditingController();

  CallBlockSettings _blockSettings = const CallBlockSettings();
  CallScreeningStatus _screeningStatus = const CallScreeningStatus();
  CallLogPermissionStatus _callLogStatus = const CallLogPermissionStatus();
  List<CallRuleNumber> _blocklist = const [];
  List<CallRuleNumber> _approved = const [];
  List<BlockedCallLogEntry> _screenedLogs = const [];
  List<BlockedCallLogEntry> _logs = const [];
  _CallBlockTab _activeTab = _CallBlockTab.recent;
  _RecentCallFilter _recentFilter = _RecentCallFilter.all;
  OfflineNumberLookup? _lookupResult;
  bool _wasCurrentRoute = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAll());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (isCurrent && !_wasCurrentRoute) {
      unawaited(_refreshNativeStatusAndLogs());
    }
    _wasCurrentRoute = isCurrent;
  }

  @override
  void didUpdateWidget(covariant CallBlockScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.androidBridge != widget.androidBridge ||
        oldWidget.store != widget.store) {
      unawaited(_loadAll());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshNativeStatusAndLogs());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lookupController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final results = await Future.wait<Object>([
      widget.store.loadCallBlockSettings(),
      widget.store.loadCallBlocklist(),
      widget.store.loadApprovedCallers(),
      widget.androidBridge.loadNativeBlockedCallLogs(),
      widget.androidBridge.getCallScreeningStatus(),
      widget.androidBridge.getCallLogStatus(),
    ]);
    if (!mounted) return;
    final screened = List<BlockedCallLogEntry>.of(
      results[3] as List<BlockedCallLogEntry>,
    );
    final callLogStatus = results[5] as CallLogPermissionStatus;
    final deviceCalls = (callLogStatus.supported && callLogStatus.hasPermission)
        ? await widget.androidBridge.loadDeviceCallLogs()
        : const <BlockedCallLogEntry>[];
    if (!mounted) return;
    final merged = deviceCalls.isEmpty
        ? screened
        : mergeCallHistory(deviceCalls: deviceCalls, screenedCalls: screened);
    setState(() {
      _blockSettings = results[0] as CallBlockSettings;
      _blocklist = List<CallRuleNumber>.of(results[1] as List<CallRuleNumber>);
      _approved = List<CallRuleNumber>.of(results[2] as List<CallRuleNumber>);
      _screenedLogs = screened;
      _logs = merged;
      _screeningStatus = results[4] as CallScreeningStatus;
      _callLogStatus = callLogStatus;
    });
    unawaited(_syncToNative());
  }

  Future<void> _refreshNativeStatusAndLogs() async {
    final results = await Future.wait<Object>([
      widget.androidBridge.loadNativeBlockedCallLogs(),
      widget.androidBridge.getCallScreeningStatus(),
      widget.androidBridge.getCallLogStatus(),
    ]);
    if (!mounted) return;
    final screened = List<BlockedCallLogEntry>.of(
      results[0] as List<BlockedCallLogEntry>,
    );
    final callLogStatus = results[2] as CallLogPermissionStatus;
    final deviceCalls = (callLogStatus.supported && callLogStatus.hasPermission)
        ? await widget.androidBridge.loadDeviceCallLogs()
        : const <BlockedCallLogEntry>[];
    if (!mounted) return;
    final merged = deviceCalls.isEmpty
        ? screened
        : mergeCallHistory(deviceCalls: deviceCalls, screenedCalls: screened);
    setState(() {
      _screenedLogs = screened;
      _logs = merged;
      _screeningStatus = results[1] as CallScreeningStatus;
      _callLogStatus = callLogStatus;
    });
  }

  Future<void> _requestFullCallLogAccess() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final isTl = widget.settings.language == AppLanguage.taglish;
    final ok = await showConfirmModal(
      context: context,
      title: isTl
          ? 'Ipakita ang Buong Call History?'
          : 'Show Full Call History?',
      message: isTl
          ? 'Babasahin lang ng Guardia ang call history nang 100% offline sa phone mo para makita lahat ng incoming, outgoing, missed, at blocked calls. Walang ina-upload sa anumang server.'
          : 'Guardia reads your call history 100% locally on-device so you can view all incoming, outgoing, missed, and blocked calls in one place. Zero call data ever leaves your phone.',
      confirmLabel: isTl ? 'Payagan' : 'Allow Call Log',
      cancelLabel: isTl ? 'Huwag muna' : 'Not now',
      iconName: 'phone-call',
      destructive: false,
    );
    if (!ok || !mounted) return;
    // If the platform result is ever lost (activity recreate, edge-case
    // denial flow), fall back to an authoritative status re-check so the
    // Enable card can't get stuck.
    final updated = await widget.androidBridge
        .requestCallLogPermission()
        .timeout(
          const Duration(seconds: 12),
          onTimeout: widget.androidBridge.getCallLogStatus,
        );
    if (!mounted) return;
    setState(() => _callLogStatus = updated);
    if (updated.hasPermission) {
      await _refreshNativeStatusAndLogs();
    } else {
      // Result may have raced the permission grant — trust the live check.
      final live = await widget.androidBridge.getCallLogStatus();
      if (!mounted) return;
      if (live.hasPermission != updated.hasPermission ||
          live.supported != updated.supported) {
        setState(() => _callLogStatus = live);
      }
      if (live.hasPermission) {
        await _refreshNativeStatusAndLogs();
      }
    }
  }

  Future<void> _enableCallScreening() async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final updated = await widget.androidBridge.requestCallScreeningRole();
    if (!mounted) return;
    setState(() => _screeningStatus = updated);
    if (updated.isDefaultScreening) {
      await _syncToNative();
    }
  }

  Future<void> _syncToNative() async {
    await widget.androidBridge.syncCallBlockConfig(
      settings: _blockSettings,
      blocklist: _blocklist,
      approved: _approved,
    );
  }

  Future<void> _dialNumber(String number) async {
    final digits = number.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.replaceAll('+', '').isEmpty) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    await widget.androidBridge.openDialer(number);
  }

  Future<void> _openSmsComposer(String number) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    await widget.androidBridge.openSmsComposer(number);
  }

  void _showCallLogActions(BlockedCallLogEntry entry) {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    final isTl = widget.settings.language == AppLanguage.taglish;
    final dialable = entry.number
        .replaceAll(RegExp(r'[^\d+]'), '')
        .replaceAll('+', '')
        .isNotEmpty;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.surface,
      showDragHandle: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        Widget action(
          String iconName,
          String label,
          GuardiaTone tone,
          VoidCallback onTap,
        ) {
          final (fg, bg) = switch (tone) {
            GuardiaTone.danger => (palette.riskHigh, palette.riskHighTint),
            GuardiaTone.success => (palette.riskLow, palette.riskLowTint),
            _ => (palette.ink, palette.tint),
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: bg,
              borderRadius: AppRadius.borderLg,
              child: InkWell(
                onTap: onTap,
                borderRadius: AppRadius.borderLg,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      PixelIcon(iconName, size: 18, color: fg),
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
                  entry.contactName?.isNotEmpty == true
                      ? entry.contactName!
                      : entry.number,
                  style: AppTypography.title.copyWith(
                    fontSize: 17,
                    color: palette.ink,
                  ),
                ),
                if (entry.contactName?.isNotEmpty == true) ...[
                  const SizedBox(height: 1),
                  Text(
                    entry.number,
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 12.5,
                      color: palette.inkSoft,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  _formatCallSubtitle(entry, isTl),
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.muted,
                  ),
                ),
                const SizedBox(height: 12),
                if (dialable) ...[
                  action(
                    'phone-call',
                    isTl ? 'Tawagan' : 'Call',
                    GuardiaTone.neutral,
                    () {
                      Navigator.of(sheetContext).pop();
                      unawaited(_dialNumber(entry.number));
                    },
                  ),
                  action(
                    'message-square',
                    isTl ? 'Mag-message' : 'Message',
                    GuardiaTone.neutral,
                    () {
                      Navigator.of(sheetContext).pop();
                      unawaited(_openSmsComposer(entry.number));
                    },
                  ),
                  action(
                    'search',
                    isTl ? 'Suriin ang numero' : 'Check caller number',
                    GuardiaTone.neutral,
                    () {
                      Navigator.of(sheetContext).pop();
                      _lookupController.text = entry.number;
                      _runOfflineLookup(entry.number);
                    },
                  ),
                  action(
                    'shield-check',
                    isTl ? 'I-approve' : 'Approve',
                    GuardiaTone.success,
                    () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        _addNumber(
                          toBlocklist: false,
                          prefillNumber: entry.number,
                        ),
                      );
                    },
                  ),
                  action(
                    'shield-ban',
                    isTl ? 'I-block' : 'Block',
                    GuardiaTone.danger,
                    () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        _addNumber(
                          toBlocklist: true,
                          prefillNumber: entry.number,
                        ),
                      );
                    },
                  ),
                  if (widget.onAskAiAboutNumber != null)
                    action(
                      'cpu-ai',
                      isTl ? 'Itanong kay Guardia' : 'Ask Guardia AI',
                      GuardiaTone.neutral,
                      () {
                        Navigator.of(sheetContext).pop();
                        widget.onAskAiAboutNumber!(
                          'Check if this caller number is suspicious in the Philippines: ${entry.number}',
                        );
                      },
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _updateBlockSettings(CallBlockSettings next) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() => _blockSettings = next);
    await widget.store.saveCallBlockSettings(next);
    await _syncToNative();
  }

  void _runOfflineLookup(String raw) {
    setState(() => _lookupResult = _evaluateOfflineLookup(raw));
  }

  OfflineNumberLookup? _evaluateOfflineLookup(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final norm = normalizePhoneDigits(trimmed);

    // 1. Check user Blocklist (exact numbers first, then blocked wildcard prefixes)
    for (final item in _blocklist) {
      if (!item.isPrefix &&
          item.normalizedDigits.isNotEmpty &&
          item.normalizedDigits == norm) {
        return OfflineNumberLookup(
          rawInput: trimmed,
          status: 'blocked',
          title: isTl ? 'Nasa Blocklist Mo' : 'On Your Blocklist',
          detail:
              '${item.category}${item.label.isNotEmpty ? ' · ${item.label}' : ''} — ${isTl ? 'Awtomatikong iba-block ng CallBlock.' : 'Automatically silenced by Guardia CallBlock.'}',
        );
      }
    }
    for (final item in _blocklist) {
      if (item.isPrefix &&
          matchesBlockedPrefix(trimmed, item.normalizedPrefix)) {
        return OfflineNumberLookup(
          rawInput: trimmed,
          status: 'blocked',
          title: isTl
              ? 'Tugma sa Blocked Prefix (${item.displayNumber})'
              : 'Matches Blocked Prefix (${item.displayNumber})',
          detail:
              '${item.category}${item.label.isNotEmpty ? ' · ${item.label}' : ''} — ${isTl ? 'Awtomatikong iba-block dahil sa prefix rule.' : 'Automatically silenced by your wildcard prefix rule.'}',
          badgeLabel: 'PREFIX',
        );
      }
    }

    // 2. Check user Approved List
    for (final item in _approved) {
      if (item.normalizedDigits.isNotEmpty && item.normalizedDigits == norm) {
        return OfflineNumberLookup(
          rawInput: trimmed,
          status: 'approved',
          title: isTl ? 'Nasa Approved List Mo' : 'On Your Approved List',
          detail: item.label.isNotEmpty
              ? item.label
              : (isTl
                    ? 'Laging pinapayagan ang tawag mula dito.'
                    : 'Always allowed through CallBlock.'),
        );
      }
    }

    // 3. Check official PH hotlines & verified directory (CICC 1326, NTC 1682,
    //    PAGCOR, Easytrip, Autosweep, major PH banks & agencies)
    bool matchesOfficialDigits(String candidate) {
      if (candidate.length < 4 || norm.isEmpty) return false;
      if (candidate == norm) return true;
      return norm.length >= 7 && candidate.endsWith(norm);
    }

    for (final h in LearnContent.officialHotlines) {
      final d = normalizePhoneDigits(h.dialNumber ?? h.contactDisplay);
      if (matchesOfficialDigits(d)) {
        return OfflineNumberLookup(
          rawInput: trimmed,
          status: 'official',
          title: '${h.agency} (${isTl ? 'Opisyal' : 'Verified Official'})',
          detail: '${h.role} · ${h.contactDisplay}',
        );
      }
    }
    for (final inst in RescueAndTrainerData.verifiedDirectory) {
      final d = normalizePhoneDigits(inst.hotline);
      if (matchesOfficialDigits(d)) {
        return OfflineNumberLookup(
          rawInput: trimmed,
          status: 'official',
          title: '${inst.name} (${isTl ? 'Opisyal' : 'Verified Official'})',
          detail: '${inst.hotline} · ${inst.officialDomain}',
        );
      }
    }
    for (final extra in kExtraOfficialPhHotlines) {
      final d = normalizePhoneDigits(extra.hotline);
      if (matchesOfficialDigits(d)) {
        return OfflineNumberLookup(
          rawInput: trimmed,
          status: 'official',
          title: '${extra.name} (${isTl ? 'Opisyal' : 'Verified Official'})',
          detail: '${extra.hotline} · ${extra.domain} · ${extra.role}',
        );
      }
    }

    // 4. High-risk overseas scam country code check (+855, +95, +856, +234, +881/882...)
    final scamCountry = matchHighRiskScamCountry(trimmed);
    if (scamCountry != null) {
      return OfflineNumberLookup(
        rawInput: trimmed,
        status: 'danger',
        title: isTl
            ? 'High-Risk Scam Country (${scamCountry.prefix} · ${scamCountry.country})'
            : 'High-Risk Scam Country (${scamCountry.prefix} · ${scamCountry.country})',
        detail: isTl
            ? 'Madalas gamitin ang prefix na ito sa Wangiri missed-call traps, task scams, at overseas scam hubs. Huwag tumawag pabalik — puwede mong i-block ang buong prefix.'
            : 'Frequently linked to Wangiri callback traps, task scams, and overseas scam hubs. Do not call back — block the entire country prefix in one tap.',
        badgeLabel: scamCountry.prefix,
        suggestedBlockPrefix: '${scamCountry.prefix}*',
        suggestedBlockNote: scamCountry.country,
      );
    }

    // 5. Other international non-PH prefix check
    final compact = trimmed.replaceAll(RegExp(r'[\s\-()]'), '');
    if ((compact.startsWith('+') && !compact.startsWith('+63')) ||
        (compact.startsWith('00') &&
            !compact.startsWith('0063') &&
            compact.length > 2)) {
      return OfflineNumberLookup(
        rawInput: trimmed,
        status: 'caution',
        title: isTl
            ? 'International Number (Hindi PH)'
            : 'International Caller (Non-PH)',
        detail: isTl
            ? 'Mag-ingat sa missed-call / Wangiri, pekeng trabaho, o impostor na tawag mula sa ibang bansa.'
            : 'Watch out for Wangiri callback traps, fake job recruiters, or foreign spoofed calls.',
      );
    }

    // 6. PH Mobile & Landline carrier / region identification
    final carrier = identifyPhCarrierPrefix(norm);
    final isPhMobile =
        (norm.startsWith('09') && norm.length == 11) ||
        (carrier != null && carrier.startsWith('PH Mobile'));
    if (isPhMobile) {
      final carrierLine = carrier ?? 'PH Mobile (${norm.substring(0, 4)})';
      return OfflineNumberLookup(
        rawInput: trimmed,
        status: 'caution',
        title: 'Personal PH Mobile Number',
        badgeLabel: carrierLine,
        detail: isTl
            ? '$carrierLine — Hindi tumatawag ang bangko, GCash, o Maya gamit ang personal na mobile number para humingi ng OTP o MPIN. Mag-ingat kung nagpapanggap na support.'
            : '$carrierLine — Banks, GCash, and Maya never call from personal 09xx numbers to ask for your OTP or MPIN. Verify inside the official app.',
      );
    }
    if (carrier != null) {
      return OfflineNumberLookup(
        rawInput: trimmed,
        status: 'caution',
        title: carrier,
        badgeLabel: 'PH Landline',
        detail: isTl
            ? 'Wala sa Verified Official Directory ang numerong ito. Puwedeng ma-spoof ang landline caller ID — ibaba at tawagan ang opisyal na hotline sa likod ng card o loob ng app.'
            : 'Not matched in Guardia\'s Verified Official Directory. Landline caller IDs can be spoofed — hang up and dial the official hotline on your card or app.',
      );
    }

    return OfflineNumberLookup(
      rawInput: trimmed,
      status: 'neutral',
      title: isTl ? 'Walang lokal na record' : 'No local record found',
      detail: isTl
          ? 'Wala pa sa Blocklist o Verified PH Directory. Puwede mo itong idagdag sa Blocklist o Approved List sa ibaba.'
          : 'Not in your Blocklist or Verified PH Directory yet. You can block or approve it below.',
    );
  }

  void _openSmartDialerSheet() {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    final initialDigits = _lookupController.text.replaceAll(
      RegExp(r'[^0-9+*#]'),
      '',
    );
    final isTl = widget.settings.language == AppLanguage.taglish;
    final haptics = widget.settings.hapticsEnabled;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        var digits = initialDigits;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final palette = ctx.palette;
            final lookup = digits.length >= 3
                ? _evaluateOfflineLookup(digits)
                : null;
            final (Color badgeFg, Color badgeBg) = switch (lookup?.status) {
              'blocked' || 'danger' => (palette.riskHigh, palette.riskHighTint),
              'approved' ||
              'official' => (palette.riskLow, palette.riskLowTint),
              'caution' => (palette.riskMedium, palette.riskMediumTint),
              _ => (palette.muted, palette.tint),
            };

            void append(String ch) {
              if (digits.length >= 24) return;
              if (haptics) HapticFeedback.selectionClick();
              setSheetState(() => digits += ch);
            }

            void backspace() {
              if (digits.isEmpty) return;
              if (haptics) HapticFeedback.selectionClick();
              setSheetState(
                () => digits = digits.substring(0, digits.length - 1),
              );
            }

            Future<void> pasteDigits() async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (!sheetCtx.mounted) return;
              final clean = (data?.text ?? '').replaceAll(
                RegExp(r'[^0-9+*#]'),
                '',
              );
              if (clean.isEmpty) return;
              if (haptics) HapticFeedback.selectionClick();
              setSheetState(() {
                digits = clean.length > 24 ? clean.substring(0, 24) : clean;
              });
            }

            Widget dialKey(String main, [String sub = '', String? longChar]) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4.5),
                  child: Material(
                    color: palette.tint,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => append(main),
                      onLongPress: longChar != null
                          ? () => append(longChar)
                          : null,
                      child: SizedBox(
                        height: 58,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              main,
                              style: AppTypography.title.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: palette.ink,
                                height: 1.05,
                              ),
                            ),
                            if (sub.isNotEmpty)
                              Text(
                                sub,
                                style: AppTypography.monoSmall.copyWith(
                                  fontSize: 9.5,
                                  letterSpacing: 0.8,
                                  color: palette.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header: Live offline caller badge + Native Phone App shortcut
                        Row(
                          children: [
                            Expanded(
                              child: lookup != null
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: badgeBg,
                                        borderRadius: AppRadius.borderPill,
                                      ),
                                      child: Text(
                                        lookup.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.label.copyWith(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: badgeFg,
                                        ),
                                      ),
                                    )
                                  : Text(
                                      isTl
                                          ? 'Guardia Dialer'
                                          : 'Guardia Dialer',
                                      style: AppTypography.label.copyWith(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.muted,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 8),
                            SpringButton(
                              onPressed: () {
                                Navigator.of(sheetCtx).pop();
                                unawaited(
                                  widget.androidBridge.openSystemDialer(),
                                );
                              },
                              haptic: haptics,
                              borderRadius: AppRadius.borderPill,
                              semanticLabel: 'Open Phone app',
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.tint,
                                  borderRadius: AppRadius.borderPill,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PixelIcon(
                                      'external-link',
                                      size: 13,
                                      color: palette.inkSoft,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isTl ? 'Phone app' : 'Phone app',
                                      style: AppTypography.meta.copyWith(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: palette.inkSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Dialed number display + Paste / Backspace
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: palette.canvas,
                            borderRadius: AppRadius.borderLg,
                            border: Border.all(color: palette.line),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 36,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        digits.isEmpty
                                            ? (isTl
                                                  ? 'Mag-dial ng numero…'
                                                  : 'Enter a number…')
                                            : digits,
                                        style: AppTypography.h1.copyWith(
                                          fontSize: digits.isEmpty ? 18 : 28,
                                          fontWeight: digits.isEmpty
                                              ? FontWeight.w500
                                              : FontWeight.w800,
                                          letterSpacing: digits.isEmpty
                                              ? 0
                                              : 1.1,
                                          color: digits.isEmpty
                                              ? palette.muted
                                              : palette.ink,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (digits.isEmpty)
                                IconButton(
                                  tooltip: 'Paste',
                                  onPressed: pasteDigits,
                                  icon: PixelIcon(
                                    'clipboard-paste',
                                    size: 19,
                                    color: palette.muted,
                                  ),
                                )
                              else
                                GestureDetector(
                                  onLongPress: () {
                                    if (haptics) HapticFeedback.mediumImpact();
                                    setSheetState(() => digits = '');
                                  },
                                  child: IconButton(
                                    tooltip: 'Backspace',
                                    onPressed: backspace,
                                    icon: PixelIcon(
                                      'x-circle',
                                      size: 20,
                                      color: palette.muted,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // 4x3 Dialpad Grid
                        Row(
                          children: [
                            dialKey('1'),
                            dialKey('2', 'ABC'),
                            dialKey('3', 'DEF'),
                          ],
                        ),
                        Row(
                          children: [
                            dialKey('4', 'GHI'),
                            dialKey('5', 'JKL'),
                            dialKey('6', 'MNO'),
                          ],
                        ),
                        Row(
                          children: [
                            dialKey('7', 'PQRS'),
                            dialKey('8', 'TUV'),
                            dialKey('9', 'WXYZ'),
                          ],
                        ),
                        Row(
                          children: [
                            dialKey('*'),
                            dialKey('0', '+', '+'),
                            dialKey('#'),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Bottom Call / Block / SMS row
                        Row(
                          children: [
                            if (digits.isNotEmpty) ...[
                              SpringButton(
                                onPressed: () {
                                  final target = digits;
                                  Navigator.of(sheetCtx).pop();
                                  unawaited(
                                    _addNumber(
                                      toBlocklist: true,
                                      prefillNumber: target,
                                    ),
                                  );
                                },
                                haptic: haptics,
                                borderRadius: AppRadius.borderPill,
                                semanticLabel: isTl ? 'I-block' : 'Block',
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: palette.riskHighTint,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: PixelIcon(
                                    'shield-ban',
                                    size: 20,
                                    color: palette.riskHigh,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: SpringButton(
                                onPressed: () {
                                  final target = digits;
                                  Navigator.of(sheetCtx).pop();
                                  if (target.isEmpty) {
                                    unawaited(
                                      widget.androidBridge.openSystemDialer(),
                                    );
                                  } else {
                                    unawaited(_dialNumber(target));
                                  }
                                },
                                haptic: haptics,
                                borderRadius: AppRadius.borderPill,
                                semanticLabel: isTl ? 'Tawagan' : 'Call',
                                child: Container(
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: digits.isNotEmpty
                                        ? const Color(0xFF16A34A)
                                        : palette.ctaFill,
                                    borderRadius: AppRadius.borderPill,
                                  ),
                                  alignment: Alignment.center,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      PixelIcon(
                                        'phone-call',
                                        size: 19,
                                        color: digits.isNotEmpty
                                            ? Colors.white
                                            : palette.ctaInk,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        digits.isNotEmpty
                                            ? (isTl ? 'Tawagan' : 'Call')
                                            : (isTl
                                                  ? 'Buksan Dialer'
                                                  : 'Open Dialer'),
                                        style: AppTypography.label.copyWith(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: digits.isNotEmpty
                                              ? Colors.white
                                              : palette.ctaInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (digits.isNotEmpty) ...[
                              const SizedBox(width: 10),
                              SpringButton(
                                onPressed: () {
                                  final target = digits;
                                  Navigator.of(sheetCtx).pop();
                                  unawaited(_openSmsComposer(target));
                                },
                                haptic: haptics,
                                borderRadius: AppRadius.borderPill,
                                semanticLabel: 'Message',
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: palette.tint,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: PixelIcon(
                                    'message-square',
                                    size: 20,
                                    color: palette.ink,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _quickBlockPrefix({
    required String prefix,
    String label = '',
    String category = 'Overseas / Wangiri',
  }) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.mediumImpact();
    final cleanPrefix = prefix.trim().endsWith('*')
        ? prefix.trim()
        : '${prefix.trim()}*';
    final entry = CallRuleNumber(
      id: 'cr_${DateTime.now().microsecondsSinceEpoch}',
      number: cleanPrefix,
      label: label,
      category: category,
      addedAt: DateTime.now(),
      isPrefix: true,
    );
    final key = entry.normalizedPrefix;
    if (key.isEmpty) return;

    final nextBlocked = [
      entry,
      ..._blocklist.where((e) => !(e.isPrefix && e.normalizedPrefix == key)),
    ];
    setState(() {
      _blocklist = nextBlocked;
      _activeTab = _CallBlockTab.blocklist;
    });
    await widget.store.saveCallBlocklist(nextBlocked);
    await _syncToNative();
    if (_lookupController.text.trim().isNotEmpty) {
      _runOfflineLookup(_lookupController.text);
    }
  }

  Future<void> _clearBlockedLogs() async {
    if (_screenedLogs.isEmpty) return;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final screenedCount = _screenedLogs.length;
    final confirmed = await showConfirmModal(
      context: context,
      title: isTl ? 'Burahin ang Call Log?' : 'Clear Blocked Call Log?',
      message: isTl
          ? 'Buburahin nito ang lahat ng $screenedCount naka-record na na-block na tawag sa device. Mananatili ang iyong Blocklist at Smart Block rules.'
          : 'This removes all $screenedCount locally recorded blocked calls from Guardia. Your Blocklist and Smart Block rules stay untouched.',
      confirmLabel: isTl ? 'Burahin Lahat' : 'Clear Log',
      cancelLabel: isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    await widget.androidBridge.clearNativeBlockedCallLogs();
    if (!mounted) return;
    setState(() {
      _screenedLogs = const [];
      if (!_callLogStatus.hasPermission) {
        _logs = const [];
      }
    });
    if (_callLogStatus.hasPermission) {
      await _refreshNativeStatusAndLogs();
    }
  }

  Future<void> _addNumber({
    required bool toBlocklist,
    String? prefillNumber,
    bool initialPrefixMode = false,
  }) async {
    final isTl = widget.settings.language == AppLanguage.taglish;
    final result =
        await showModalBottomSheet<
          ({String number, String label, String category, bool isPrefix})
        >(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => _AddCallRuleSheet(
            toBlocklist: toBlocklist,
            isTaglish: isTl,
            prefillNumber: prefillNumber,
            initialPrefixMode: initialPrefixMode,
          ),
        );

    if (result == null || result.number.isEmpty || !mounted) return;
    final effectivePrefix =
        toBlocklist && (result.isPrefix || result.number.trim().endsWith('*'));
    final formattedNumber = effectivePrefix
        ? (result.number.trim().endsWith('*')
              ? result.number.trim()
              : '${result.number.trim()}*')
        : result.number.trim();
    final entry = CallRuleNumber(
      id: 'cr_${DateTime.now().microsecondsSinceEpoch}',
      number: formattedNumber,
      label: result.label,
      category: result.category,
      addedAt: DateTime.now(),
      isPrefix: effectivePrefix,
    );

    if (toBlocklist) {
      final key = entry.isPrefix
          ? entry.normalizedPrefix
          : entry.normalizedDigits;
      final nextBlocked = [
        entry,
        ..._blocklist.where((e) {
          if (e.isPrefix != entry.isPrefix) return true;
          final otherKey = e.isPrefix ? e.normalizedPrefix : e.normalizedDigits;
          return otherKey != key;
        }),
      ];
      final nextApproved = entry.isPrefix
          ? _approved
          : _approved
                .where((e) => e.normalizedDigits != entry.normalizedDigits)
                .toList();
      setState(() {
        _blocklist = nextBlocked;
        _approved = nextApproved;
        _activeTab = _CallBlockTab.blocklist;
      });
      await widget.store.saveCallBlocklist(nextBlocked);
      await widget.store.saveApprovedCallers(nextApproved);
    } else {
      final norm = entry.normalizedDigits;
      final nextApproved = [
        entry,
        ..._approved.where((e) => e.normalizedDigits != norm),
      ];
      final nextBlocked = _blocklist
          .where((e) => e.isPrefix || e.normalizedDigits != norm)
          .toList();
      setState(() {
        _approved = nextApproved;
        _blocklist = nextBlocked;
        _activeTab = _CallBlockTab.approved;
      });
      await widget.store.saveApprovedCallers(nextApproved);
      await widget.store.saveCallBlocklist(nextBlocked);
    }
    await _syncToNative();
    if (_lookupController.text.trim().isNotEmpty) {
      _runOfflineLookup(_lookupController.text);
    }
  }

  Future<void> _removeRule(
    CallRuleNumber entry, {
    required bool isBlock,
  }) async {
    if (widget.settings.hapticsEnabled) HapticFeedback.lightImpact();
    if (isBlock) {
      final next = _blocklist.where((e) => e.id != entry.id).toList();
      setState(() => _blocklist = next);
      await widget.store.saveCallBlocklist(next);
    } else {
      final next = _approved.where((e) => e.id != entry.id).toList();
      setState(() => _approved = next);
      await widget.store.saveApprovedCallers(next);
    }
    await _syncToNative();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.settings.language == AppLanguage.taglish;
    final haptics = widget.settings.hapticsEnabled;
    final blockedPrefixCount = _blocklist.where((e) => e.isPrefix).length;
    final enabledSmartSwitches =
        (_blockSettings.blockBlocklist ? 1 : 0) +
        (_blockSettings.blockUnknownHidden ? 1 : 0) +
        (_blockSettings.blockScamCountries ? 1 : 0) +
        (_blockSettings.blockInternational ? 1 : 0);
    final activeRulesCount = enabledSmartSwitches + _blocklist.length;

    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              18,
              8,
              18,
              FloatingPillNav.bottomClearance(context, extra: 88),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Bar: Guard-Dog Logo + CallBlock + Settings gear
                    Row(
                      children: [
                        const GuardiaBrandMark(),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'CallBlock',
                            style: AppTypography.h1.copyWith(
                              fontSize: 22,
                              color: palette.ink,
                            ),
                          ),
                        ),
                        if (widget.onOpenSettings != null)
                          IconButton(
                            tooltip: 'Settings',
                            onPressed: widget.onOpenSettings,
                            icon: PixelIcon(
                              'settings',
                              size: 20,
                              color: palette.ink,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Call Screening Status / Activation Banner
                    StaggeredBlurReveal(
                      index: 0,
                      child: _screeningStatus.isDefaultScreening
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: ProtectionStatusPill(
                                label: isTl
                                    ? 'Aktibo ang Call Screening · Offline'
                                    : 'Call Screening Active · Offline',
                                iconName: 'shield-check',
                                tone: GuardiaTone.success,
                              ),
                            )
                          : SurfaceCard(
                              padding: const EdgeInsets.all(14),
                              borderColor: palette.riskMediumBorder,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const TintedIconBadge(
                                        iconName: 'shield-alert',
                                        size: 36,
                                        iconSize: 17,
                                        tone: GuardiaTone.warning,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              isTl
                                                  ? 'I-enable ang Call Screening'
                                                  : 'Enable Call Screening',
                                              style: AppTypography.label
                                                  .copyWith(
                                                    fontSize: 14.5,
                                                    color: palette.ink,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _callLogStatus.supported
                                                  ? (isTl
                                                        ? 'Itakda ang Guardia bilang Caller ID & Spam app para awtomatikong tahimikin ang blocked at scam calls nang offline.'
                                                        : 'Set Guardia as your Caller ID & Spam app to automatically silence blocked and spam calls offline.')
                                                  : (isTl
                                                        ? 'Itakda ang Guardia bilang Caller ID & Spam app para awtomatikong tahimikin ang blocked at scam calls nang offline (walang READ_CALL_LOG).'
                                                        : 'Set Guardia as your Caller ID & Spam app to automatically silence blocked and spam calls offline (zero READ_CALL_LOG).'),
                                              style: AppTypography.meta
                                                  .copyWith(
                                                    fontSize: 12.5,
                                                    color: palette.muted,
                                                    height: 1.4,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  PrimaryButton(
                                    label: isTl
                                        ? 'Gawing Call Screening App'
                                        : 'Set as Call Screening App',
                                    leadingIcon: 'phone-off',
                                    minHeight: 44,
                                    onPressed: _enableCallScreening,
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),

                    // Compact CallBlock Stats Row
                    StaggeredBlurReveal(
                      index: 0,
                      child: BentoMetricStrip(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        animateCountUp: false,
                        items: [
                          BentoMetricItem(
                            label: isTl ? 'Na-block' : 'Blocked',
                            value: '${_logs.where((e) => e.wasBlocked).length}',
                            tone: _logs.any((e) => e.wasBlocked)
                                ? GuardiaTone.danger
                                : GuardiaTone.neutral,
                            onTap: () => setState(
                              () => _activeTab = _CallBlockTab.recent,
                            ),
                          ),
                          BentoMetricItem(
                            label: isTl ? 'Active Rules' : 'Active Rules',
                            value: '$activeRulesCount',
                            tone: GuardiaTone.brand,
                            onTap: () => setState(
                              () => _activeTab = _CallBlockTab.blocklist,
                            ),
                          ),
                          BentoMetricItem(
                            label: isTl ? 'Prefixes' : 'Prefixes',
                            value: '$blockedPrefixCount',
                            tone: blockedPrefixCount > 0
                                ? GuardiaTone.warning
                                : GuardiaTone.neutral,
                            onTap: () => setState(
                              () => _activeTab = _CallBlockTab.blocklist,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Smart Block Rules Card
                    StaggeredBlurReveal(
                      index: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          EditorialSectionHeader(
                            title: isTl ? 'Smart Block' : 'Smart Block',
                            leadingIcon: 'shield-ban',
                          ),
                          const SizedBox(height: 6),
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                _RuleSwitchRow(
                                  title: isTl
                                      ? 'I-block ang nasa Blocklist mo'
                                      : 'Block numbers on my Blocklist',
                                  subtitle: blockedPrefixCount > 0
                                      ? (isTl
                                            ? '${_blocklist.length} naka-save · $blockedPrefixCount wildcard prefix'
                                            : '${_blocklist.length} saved rules · $blockedPrefixCount wildcard ${blockedPrefixCount == 1 ? 'prefix' : 'prefixes'}')
                                      : (isTl
                                            ? '${_blocklist.length} naka-save na numero'
                                            : '${_blocklist.length} saved blocked ${_blocklist.length == 1 ? 'number' : 'numbers'}'),
                                  value: _blockSettings.blockBlocklist,
                                  onChanged: (v) => _updateBlockSettings(
                                    _blockSettings.copyWith(blockBlocklist: v),
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: palette.line,
                                ),
                                _RuleSwitchRow(
                                  title: isTl
                                      ? 'Nakatagong / Unknown caller ID'
                                      : 'Hidden / unknown caller IDs',
                                  subtitle: isTl
                                      ? 'Tahimik na tanggihan ang pribadong walang number'
                                      : 'Silence calls with no caller ID',
                                  value: _blockSettings.blockUnknownHidden,
                                  onChanged: (v) => _updateBlockSettings(
                                    _blockSettings.copyWith(
                                      blockUnknownHidden: v,
                                    ),
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: palette.line,
                                ),
                                _RuleSwitchRow(
                                  title: 'High-risk scam country codes',
                                  subtitle: isTl
                                      ? '+855, +95, +856, +234, +881/882… · I-block ang Wangiri at overseas scam hubs (lusot pa rin ang Approved contacts)'
                                      : '+855, +95, +856, +234, +881/882… · Block common Wangiri & overseas scam-hub prefixes (Approved contacts still ring)',
                                  value: _blockSettings.blockScamCountries,
                                  onChanged: (v) => _updateBlockSettings(
                                    _blockSettings.copyWith(
                                      blockScamCountries: v,
                                    ),
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: palette.line,
                                ),
                                _RuleSwitchRow(
                                  title: isTl
                                      ? 'International numbers (hindi +63)'
                                      : 'International numbers (non-PH)',
                                  subtitle: isTl
                                      ? 'Proteksyon laban sa overseas scam & Wangiri calls'
                                      : 'Block overseas scam & Wangiri callback traps',
                                  value: _blockSettings.blockInternational,
                                  onChanged: (v) => _updateBlockSettings(
                                    _blockSettings.copyWith(
                                      blockInternational: v,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Offline Number Lookup
                    StaggeredBlurReveal(
                      index: 1,
                      child: SurfaceCard(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              isTl
                                  ? 'Suriin ang Numero'
                                  : 'Check a Caller Number',
                              style: AppTypography.label.copyWith(
                                fontSize: 14,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _lookupController,
                                    keyboardType: TextInputType.phone,
                                    onChanged: _runOfflineLookup,
                                    style: AppTypography.body.copyWith(
                                      fontSize: 15,
                                      color: palette.ink,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: '0917..., 1326, or +855...',
                                      isDense: true,
                                      prefixIcon: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: PixelIcon(
                                          'search',
                                          size: 17,
                                          color: palette.muted,
                                        ),
                                      ),
                                      filled: true,
                                      fillColor: palette.canvas,
                                      border: OutlineInputBorder(
                                        borderRadius: AppRadius.borderMd,
                                        borderSide: BorderSide(
                                          color: palette.line,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: AppRadius.borderMd,
                                        borderSide: BorderSide(
                                          color: palette.line,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_lookupResult != null) ...[
                              const SizedBox(height: 10),
                              _buildLookupResultCard(
                                _lookupResult!,
                                palette,
                                isTl,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3-Segment Tabs: Recent Blocked | Blocklist | Approved
                    StaggeredBlurReveal(
                      index: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: Row(
                              children: [
                                GuardiaFilterChip(
                                  iconName: 'phone-off',
                                  label: isTl ? 'Log' : 'Recent Calls',
                                  count: _logs.length,
                                  selected: _activeTab == _CallBlockTab.recent,
                                  hapticsEnabled: haptics,
                                  onTap: () => setState(
                                    () => _activeTab = _CallBlockTab.recent,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GuardiaFilterChip(
                                  iconName: 'shield-ban',
                                  label: 'Blocklist',
                                  count: _blocklist.length,
                                  alert: _blocklist.isNotEmpty,
                                  selected:
                                      _activeTab == _CallBlockTab.blocklist,
                                  hapticsEnabled: haptics,
                                  onTap: () => setState(
                                    () => _activeTab = _CallBlockTab.blocklist,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GuardiaFilterChip(
                                  iconName: 'shield-check',
                                  label: isTl ? 'Approved' : 'Approved',
                                  count: _approved.length,
                                  selected:
                                      _activeTab == _CallBlockTab.approved,
                                  hapticsEnabled: haptics,
                                  onTap: () => setState(
                                    () => _activeTab = _CallBlockTab.approved,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildListBody(palette, isTl),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Floating Dialer + Block/Approve Number action pair
          Positioned(
            right: 18,
            bottom: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton(
                  heroTag: 'callblock_dialer_fab',
                  tooltip: 'Dialer',
                  backgroundColor: palette.surface,
                  foregroundColor: palette.ink,
                  elevation: 4,
                  shape: CircleBorder(
                    side: BorderSide(color: palette.lineStrong, width: 1),
                  ),
                  onPressed: _openSmartDialerSheet,
                  child: PixelIcon('phone-call', size: 20, color: palette.ink),
                ),
                const SizedBox(width: 10),
                FloatingActionButton.extended(
                  heroTag: 'callblock_add_fab',
                  backgroundColor: palette.ctaFill,
                  foregroundColor: palette.ctaInk,
                  elevation: 4,
                  onPressed: () => _addNumber(
                    toBlocklist: _activeTab != _CallBlockTab.approved,
                  ),
                  icon: PixelIcon(
                    _activeTab == _CallBlockTab.approved
                        ? 'shield-check'
                        : 'phone-off',
                    size: 18,
                    color: palette.ctaInk,
                  ),
                  label: Text(
                    _activeTab == _CallBlockTab.approved
                        ? (isTl ? 'I-approve #' : 'Approve #')
                        : (isTl ? 'I-block #' : 'Block #'),
                    style: AppTypography.label.copyWith(color: palette.ctaInk),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLookupResultCard(
    OfflineNumberLookup res,
    AppPalette palette,
    bool isTl,
  ) {
    final (Color accent, Color tint, Color border) = switch (res.status) {
      'blocked' || 'danger' => (
        palette.riskHigh,
        palette.riskHighTint,
        palette.riskHighBorder,
      ),
      'approved' || 'official' => (
        palette.riskLow,
        palette.riskLowTint,
        palette.riskLowBorder,
      ),
      'caution' => (
        palette.riskMedium,
        palette.riskMediumTint,
        palette.riskMediumBorder,
      ),
      _ => (palette.ink, palette.tint, palette.line),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: border.withValues(alpha: 0.75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  res.title,
                  style: AppTypography.label.copyWith(
                    fontSize: 13.5,
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (res.badgeLabel != null && res.badgeLabel!.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface.withValues(alpha: 0.85),
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    res.badgeLabel!,
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            res.detail,
            style: AppTypography.meta.copyWith(
              fontSize: 12.5,
              color: palette.ink,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (res.suggestedBlockPrefix != null)
                _InlineActionChip(
                  label: isTl
                      ? 'I-block ang Prefix (${res.suggestedBlockPrefix})'
                      : 'Block Prefix (${res.suggestedBlockPrefix})',
                  color: palette.riskHigh,
                  filled: true,
                  onTap: () => _quickBlockPrefix(
                    prefix: res.suggestedBlockPrefix!,
                    label: res.suggestedBlockNote ?? '',
                    category: 'Overseas / Wangiri',
                  ),
                ),
              if (res.status != 'blocked')
                _InlineActionChip(
                  label: isTl ? 'I-block' : 'Block',
                  color: palette.riskHigh,
                  onTap: () => _addNumber(
                    toBlocklist: true,
                    prefillNumber: res.rawInput,
                  ),
                ),
              if (res.status != 'approved')
                _InlineActionChip(
                  label: isTl ? 'I-approve' : 'Approve',
                  color: palette.riskLow,
                  onTap: () => _addNumber(
                    toBlocklist: false,
                    prefillNumber: res.rawInput,
                  ),
                ),
              if (widget.onAskAiAboutNumber != null)
                _InlineActionChip(
                  label: isTl ? 'Itanong kay Guardia' : 'Ask Guardia',
                  color: palette.ink,
                  onTap: () => widget.onAskAiAboutNumber!(
                    'Check if this caller number is suspicious in the Philippines: ${res.rawInput}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatCallDuration(int seconds) {
    if (seconds <= 0) return '';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    if (mins >= 60) {
      final hrs = mins ~/ 60;
      final remMins = mins % 60;
      return '${hrs}h ${remMins}m';
    }
    if (mins > 0) return '${mins}m ${secs}s';
    return '${secs}s';
  }

  String _formatRelativeCallTime(DateTime ts, bool isTl) {
    final diff = DateTime.now().difference(ts);
    if (diff.inSeconds < 60) return isTl ? 'Ngayon lang' : 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${ts.month}/${ts.day}';
  }

  String _formatCallSubtitle(BlockedCallLogEntry entry, bool isTl) {
    if (entry.wasBlocked) {
      final reason = entry.reason.trim().isNotEmpty
          ? entry.reason.trim()
          : (isTl ? 'Na-block na tawag' : 'Blocked call');
      return '$reason · ${_formatRelativeCallTime(entry.timestamp, isTl)}';
    }
    final typeLabel = switch (entry.callType) {
      'outgoing' => isTl ? 'Papalabas' : 'Outgoing',
      'missed' => isTl ? 'Missed call' : 'Missed',
      'rejected' => isTl ? 'Tinanggihan' : 'Declined',
      'voicemail' => 'Voicemail',
      _ => isTl ? 'Papasok' : 'Incoming',
    };
    final parts = <String>[typeLabel];
    final dur = _formatCallDuration(entry.durationSeconds);
    if (dur.isNotEmpty) parts.add(dur);
    parts.add(_formatRelativeCallTime(entry.timestamp, isTl));
    return parts.join(' · ');
  }

  ({String iconName, GuardiaTone tone}) _callRowBadge(
    BlockedCallLogEntry entry,
  ) {
    if (entry.wasBlocked || entry.callType == 'blocked') {
      return (iconName: 'phone-off', tone: GuardiaTone.danger);
    }
    return switch (entry.callType) {
      'missed' ||
      'rejected' => (iconName: 'phone-missed', tone: GuardiaTone.warning),
      'outgoing' => (iconName: 'phone-outgoing', tone: GuardiaTone.neutral),
      _ => (iconName: 'phone-incoming', tone: GuardiaTone.success),
    };
  }

  List<BlockedCallLogEntry> _filteredRecentLogs() {
    return switch (_recentFilter) {
      _RecentCallFilter.all => _logs,
      _RecentCallFilter.blocked =>
        _logs.where((e) => e.wasBlocked || e.callType == 'blocked').toList(),
      _RecentCallFilter.missed =>
        _logs
            .where(
              (e) =>
                  !e.wasBlocked &&
                  (e.callType == 'missed' || e.callType == 'rejected'),
            )
            .toList(),
      _RecentCallFilter.incoming =>
        _logs.where((e) => !e.wasBlocked && e.callType == 'incoming').toList(),
      _RecentCallFilter.outgoing =>
        _logs.where((e) => !e.wasBlocked && e.callType == 'outgoing').toList(),
    };
  }

  Widget _buildListBody(AppPalette palette, bool isTl) {
    switch (_activeTab) {
      case _CallBlockTab.recent:
        final showCallLogPrompt =
            _callLogStatus.supported && !_callLogStatus.hasPermission;
        final hasMixedTypes =
            _callLogStatus.hasPermission || _logs.any((e) => !e.wasBlocked);
        final visibleLogs = hasMixedTypes ? _filteredRecentLogs() : _logs;

        final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 20;
        final enableCallLogButton = SpringButton(
          onPressed: _requestFullCallLogAccess,
          borderRadius: AppRadius.borderPill,
          child: Container(
            alignment: isLargeText ? Alignment.center : null,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: palette.ctaFill,
              borderRadius: AppRadius.borderPill,
            ),
            child: Text(
              isTl ? 'Payagan' : 'Enable',
              style: AppTypography.label.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.ctaInk,
              ),
            ),
          ),
        );

        final optInCard = showCallLogPrompt
            ? Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SurfaceCard(
                  padding: const EdgeInsets.all(13),
                  borderColor: palette.brandBorder,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const TintedIconBadge(
                            iconName: 'phone-call',
                            size: 36,
                            iconSize: 17,
                            tone: GuardiaTone.brand,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTl
                                      ? 'Ipakita ang buong call history'
                                      : 'Show full call history',
                                  style: AppTypography.label.copyWith(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isTl
                                      ? 'Tingnan lahat ng incoming, outgoing, missed, at blocked calls nang offline.'
                                      : 'View all incoming, outgoing, missed & blocked calls locally.',
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!isLargeText) ...[
                            const SizedBox(width: 8),
                            enableCallLogButton,
                          ],
                        ],
                      ),
                      if (isLargeText) ...[
                        const SizedBox(height: 10),
                        enableCallLogButton,
                      ],
                    ],
                  ),
                ),
              )
            : const SizedBox.shrink();

        if (_logs.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              optInCard,
              SurfaceCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 18,
                ),
                child: Column(
                  children: [
                    PixelIcon(
                      _callLogStatus.hasPermission ? 'phone-call' : 'phone-off',
                      size: 28,
                      color: palette.muted,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _callLogStatus.hasPermission
                          ? (isTl
                                ? 'Wala pang tawag sa history'
                                : 'No calls in history yet')
                          : (isTl
                                ? 'Wala pang na-block na tawag'
                                : 'No blocked calls yet'),
                      style: AppTypography.label.copyWith(
                        fontSize: 15,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _callLogStatus.hasPermission
                          ? (isTl
                                ? 'Lalabas dito ang lahat ng iyong incoming, outgoing, missed, at blocked calls.'
                                : 'All incoming, outgoing, missed, and blocked calls on this device appear here.')
                          : (isTl
                                ? 'Lalabas dito ang mga tawag na sinasala ng Guardia CallBlock.'
                                : 'Calls blocked by your Blocklist or Smart Block rules appear here privately.'),
                      textAlign: TextAlign.center,
                      style: AppTypography.meta.copyWith(
                        color: palette.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        final haptics = widget.settings.hapticsEnabled;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            optInCard,
            if (hasMixedTypes) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    GuardiaFilterChip(
                      iconName: 'phone-call',
                      label: isTl ? 'Lahat' : 'All',
                      count: _logs.length,
                      selected: _recentFilter == _RecentCallFilter.all,
                      hapticsEnabled: haptics,
                      onTap: () =>
                          setState(() => _recentFilter = _RecentCallFilter.all),
                    ),
                    const SizedBox(width: 6),
                    GuardiaFilterChip(
                      iconName: 'phone-off',
                      label: isTl ? 'Blocked' : 'Blocked',
                      count: _logs
                          .where((e) => e.wasBlocked || e.callType == 'blocked')
                          .length,
                      alert: _logs.any((e) => e.wasBlocked),
                      selected: _recentFilter == _RecentCallFilter.blocked,
                      hapticsEnabled: haptics,
                      onTap: () => setState(
                        () => _recentFilter = _RecentCallFilter.blocked,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GuardiaFilterChip(
                      iconName: 'phone-missed',
                      label: 'Missed',
                      count: _logs
                          .where(
                            (e) =>
                                !e.wasBlocked &&
                                (e.callType == 'missed' ||
                                    e.callType == 'rejected'),
                          )
                          .length,
                      selected: _recentFilter == _RecentCallFilter.missed,
                      hapticsEnabled: haptics,
                      onTap: () => setState(
                        () => _recentFilter = _RecentCallFilter.missed,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GuardiaFilterChip(
                      iconName: 'phone-incoming',
                      label: isTl ? 'Papasok' : 'Incoming',
                      count: _logs
                          .where(
                            (e) => !e.wasBlocked && e.callType == 'incoming',
                          )
                          .length,
                      selected: _recentFilter == _RecentCallFilter.incoming,
                      hapticsEnabled: haptics,
                      onTap: () => setState(
                        () => _recentFilter = _RecentCallFilter.incoming,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GuardiaFilterChip(
                      iconName: 'phone-outgoing',
                      label: isTl ? 'Papalabas' : 'Outgoing',
                      count: _logs
                          .where(
                            (e) => !e.wasBlocked && e.callType == 'outgoing',
                          )
                          .length,
                      selected: _recentFilter == _RecentCallFilter.outgoing,
                      hapticsEnabled: haptics,
                      onTap: () => setState(
                        () => _recentFilter = _RecentCallFilter.outgoing,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    hasMixedTypes
                        ? (isTl
                              ? '${visibleLogs.length} tawag sa call history (lokal)'
                              : '${visibleLogs.length} ${visibleLogs.length == 1 ? 'call' : 'calls'} in history (local)')
                        : (isTl
                              ? '${_logs.length} na-block na tawag (lokal)'
                              : '${_logs.length} blocked ${_logs.length == 1 ? 'call' : 'calls'} logged locally'),
                    style: AppTypography.meta.copyWith(
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                ),
                if (_screenedLogs.isNotEmpty)
                  TextButton.icon(
                    onPressed: _clearBlockedLogs,
                    style: TextButton.styleFrom(
                      foregroundColor: palette.riskHigh,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: PixelIcon('trash', size: 14, color: palette.riskHigh),
                    label: Text(
                      hasMixedTypes
                          ? (isTl ? 'Burahin Screened Log' : 'Clear Screened')
                          : (isTl ? 'Burahin ang Log' : 'Clear Log'),
                      style: AppTypography.label.copyWith(
                        fontSize: 12,
                        color: palette.riskHigh,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (visibleLogs.isEmpty)
              SurfaceCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 22,
                  horizontal: 16,
                ),
                child: Text(
                  isTl
                      ? 'Walang tawag sa napiling filter.'
                      : 'No calls match this filter.',
                  textAlign: TextAlign.center,
                  style: AppTypography.meta.copyWith(
                    color: palette.muted,
                    fontSize: 13,
                  ),
                ),
              )
            else
              SurfaceCard(
                padding: EdgeInsets.zero,
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (var i = 0; i < visibleLogs.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, indent: 56, color: palette.line),
                        Builder(
                          builder: (_) {
                            final entry = visibleLogs[i];
                            final digits = entry.number.replaceAll(
                              RegExp(r'[^\d]'),
                              '',
                            );
                            final badge = _callRowBadge(entry);
                            final hasContact =
                                entry.contactName != null &&
                                entry.contactName!.trim().isNotEmpty;
                            return ListTile(
                              onTap: () => _showCallLogActions(entry),
                              leading: TintedIconBadge(
                                iconName: badge.iconName,
                                size: 38,
                                iconSize: 17,
                                tone: badge.tone,
                              ),
                              title: Text(
                                hasContact
                                    ? entry.contactName!.trim()
                                    : entry.number,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label.copyWith(
                                  color: palette.ink,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (hasContact)
                                    Text(
                                      entry.number,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.monoSmall.copyWith(
                                        fontSize: 11.5,
                                        color: palette.inkSoft,
                                      ),
                                    ),
                                  Text(
                                    _formatCallSubtitle(entry, isTl),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.meta.copyWith(
                                      color: entry.wasBlocked
                                          ? palette.riskHigh
                                          : palette.muted,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: digits.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: isTl ? 'Tawagan' : 'Call',
                                      onPressed: () =>
                                          _dialNumber(entry.number),
                                      icon: PixelIcon(
                                        'phone-call',
                                        size: 18,
                                        color: palette.inkSoft,
                                      ),
                                    ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );

      case _CallBlockTab.blocklist:
        return _buildRuleList(
          items: _blocklist,
          isBlock: true,
          palette: palette,
          isTl: isTl,
        );

      case _CallBlockTab.approved:
        return _buildRuleList(
          items: _approved,
          isBlock: false,
          palette: palette,
          isTl: isTl,
        );
    }
  }

  Widget _buildRuleList({
    required List<CallRuleNumber> items,
    required bool isBlock,
    required AppPalette palette,
    required bool isTl,
  }) {
    if (items.isEmpty) {
      return SurfaceCard(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
        child: Column(
          children: [
            PixelIcon(
              isBlock ? 'shield-ban' : 'shield-check',
              size: 28,
              color: palette.muted,
            ),
            const SizedBox(height: 10),
            Text(
              isBlock
                  ? (isTl
                        ? 'Walang laman ang Blocklist'
                        : 'Your Blocklist is empty')
                  : (isTl
                        ? 'Walang laman ang Approved List'
                        : 'No approved numbers yet'),
              style: AppTypography.label.copyWith(
                fontSize: 15,
                color: palette.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isBlock
                  ? (isTl
                        ? 'Magdagdag ng scammer number o wildcard prefix (hal. 0917555* o +855*) para awtomatikong tahimikin.'
                        : 'Add scammer numbers or wildcard prefixes (e.g. 0917555* or +855*) to silence them automatically.')
                  : (isTl
                        ? 'Magdagdag ng pamilya o pinagkakatiwalaang number na laging makakatawag.'
                        : 'Add family or trusted contacts that should never be blocked.'),
              textAlign: TextAlign.center,
              style: AppTypography.meta.copyWith(
                color: palette.muted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 14),
            SecondaryButton(
              label: isBlock
                  ? (isTl ? 'Magdagdag ng Numero' : 'Add Number')
                  : (isTl ? 'Mag-approve ng Numero' : 'Approve Number'),
              minHeight: 40,
              onPressed: () => _addNumber(toBlocklist: isBlock),
            ),
          ],
        ),
      );
    }

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 56, color: palette.line),
            ListTile(
              leading: TintedIconBadge(
                iconName: isBlock ? 'shield-ban' : 'shield-check',
                size: 38,
                iconSize: 17,
                tone: isBlock ? GuardiaTone.danger : GuardiaTone.success,
              ),
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      items[i].displayNumber,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(color: palette.ink),
                    ),
                  ),
                  if (isBlock && items[i].isPrefix) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.riskHighTint,
                        borderRadius: AppRadius.borderSm,
                        border: Border.all(
                          color: palette.riskHighBorder,
                          width: 0.75,
                        ),
                      ),
                      child: Text(
                        'PREFIX',
                        style: AppTypography.monoSmall.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: palette.riskHigh,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              subtitle: Text(
                '${items[i].category}${items[i].label.isNotEmpty ? ' · ${items[i].label}' : ''}',
                style: AppTypography.meta.copyWith(color: palette.muted),
              ),
              trailing: IconButton(
                tooltip: isTl ? 'Alisin' : 'Remove',
                onPressed: () => _removeRule(items[i], isBlock: isBlock),
                icon: PixelIcon('trash', size: 17, color: palette.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddCallRuleSheet extends StatefulWidget {
  const _AddCallRuleSheet({
    required this.toBlocklist,
    required this.isTaglish,
    this.prefillNumber,
    this.initialPrefixMode = false,
  });

  final bool toBlocklist;
  final bool isTaglish;
  final String? prefillNumber;
  final bool initialPrefixMode;

  @override
  State<_AddCallRuleSheet> createState() => _AddCallRuleSheetState();
}

class _AddCallRuleSheetState extends State<_AddCallRuleSheet> {
  late final TextEditingController _numCtrl;
  late final TextEditingController _noteCtrl;
  late String _category;
  late bool _isPrefix;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final prefill = widget.prefillNumber?.trim() ?? '';
    _isPrefix =
        widget.toBlocklist &&
        (widget.initialPrefixMode || prefill.endsWith('*'));
    _numCtrl = TextEditingController(text: prefill);
    _noteCtrl = TextEditingController();
    _category = widget.toBlocklist ? 'Scam' : 'Trusted';
  }

  @override
  void dispose() {
    _numCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _handleNumberChanged(String value) {
    final trimmed = value.trim();
    if (widget.toBlocklist && trimmed.endsWith('*') && !_isPrefix) {
      setState(() {
        _isPrefix = true;
        _validationError = null;
      });
    } else if (_validationError != null) {
      setState(() => _validationError = null);
    }
  }

  void _togglePrefixMode(bool enabled) {
    setState(() {
      _isPrefix = enabled;
      _validationError = null;
      final current = _numCtrl.text.trim();
      if (enabled && current.isNotEmpty && !current.endsWith('*')) {
        _numCtrl.text = '$current*';
        _numCtrl.selection = TextSelection.collapsed(
          offset: _numCtrl.text.length,
        );
      } else if (!enabled && current.endsWith('*')) {
        _numCtrl.text = current.substring(0, current.length - 1);
        _numCtrl.selection = TextSelection.collapsed(
          offset: _numCtrl.text.length,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.isTaglish;
    final toBlocklist = widget.toBlocklist;
    final categories = toBlocklist
        ? const [
            'Scam',
            'Gambling / Spam',
            'Loan Harassment',
            'Fake Bank',
            'Telemarketer',
            'Overseas / Wangiri',
          ]
        : const ['Trusted', 'Family', 'Work', 'Delivery'];

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.lineStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                toBlocklist
                    ? (isTl ? 'Idagdag sa Blocklist' : 'Add to Blocklist')
                    : (isTl
                          ? 'Idagdag sa Approved List'
                          : 'Add to Approved List'),
                style: AppTypography.title.copyWith(
                  fontSize: 18,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _numCtrl,
                keyboardType: TextInputType.phone,
                autofocus: widget.prefillNumber == null,
                onChanged: _handleNumberChanged,
                style: AppTypography.body.copyWith(color: palette.ink),
                decoration: InputDecoration(
                  labelText: _isPrefix
                      ? (isTl
                            ? 'Prefix na iba-block (hal. 0917555* o +855*)'
                            : 'Number prefix (e.g. 0917555* or +855*)')
                      : (isTl ? 'Numero ng telepono' : 'Phone number'),
                  hintText: _isPrefix
                      ? '0917555* or +855*'
                      : '0917 123 4567 or +63...',
                  errorText: _validationError,
                  filled: true,
                  fillColor: palette.canvas,
                  border: OutlineInputBorder(borderRadius: AppRadius.borderMd),
                ),
              ),
              if (toBlocklist) ...[
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: palette.canvas,
                    borderRadius: AppRadius.borderMd,
                    border: Border.all(color: palette.line),
                  ),
                  child: _RuleSwitchRow(
                    title: isTl
                        ? 'I-block ang buong prefix (wildcard *)'
                        : 'Block whole prefix (wildcard *)',
                    subtitle: isTl
                        ? 'Hal. 0917555* o +855* — iba-block lahat ng numerong nagsisimula rito'
                        : 'e.g. 0917555* or +855* — silence all numbers starting with this prefix',
                    value: _isPrefix,
                    onChanged: _togglePrefixMode,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _noteCtrl,
                style: AppTypography.body.copyWith(color: palette.ink),
                decoration: InputDecoration(
                  labelText: isTl
                      ? 'Pangalan / Paalala (opsyonal)'
                      : 'Label / Note (optional)',
                  hintText: toBlocklist
                      ? 'e.g. Fake GCash agent'
                      : 'e.g. Mom / Courier',
                  filled: true,
                  fillColor: palette.canvas,
                  border: OutlineInputBorder(borderRadius: AppRadius.borderMd),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in categories)
                    ChoiceChip(
                      label: Text(c),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: toBlocklist
                    ? (_isPrefix
                          ? (isTl ? 'I-block ang Prefix' : 'Block Prefix')
                          : (isTl ? 'I-block ang Numero' : 'Block Number'))
                    : (isTl ? 'I-save sa Approved' : 'Save as Approved'),
                backgroundColor: toBlocklist ? palette.riskHigh : null,
                foregroundColor: toBlocklist ? Colors.white : null,
                minHeight: 50,
                onPressed: () {
                  final raw = _numCtrl.text.trim();
                  if (raw.isEmpty) return;
                  final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
                  final effectivePrefix =
                      toBlocklist && (_isPrefix || raw.endsWith('*'));
                  if (effectivePrefix && digitsOnly.length < 2) {
                    setState(() {
                      _validationError = isTl
                          ? 'Maglagay ng kahit 2 digits para sa prefix (hal. +95* o 0917555*).'
                          : 'Enter at least 2 digits for a prefix rule (e.g. +95* or 0917555*).';
                    });
                    return;
                  }
                  if (!effectivePrefix && digitsOnly.isEmpty) {
                    setState(() {
                      _validationError = isTl
                          ? 'Maglagay ng wastong numero.'
                          : 'Enter a valid phone number.';
                    });
                    return;
                  }
                  Navigator.of(context).pop((
                    number: raw,
                    label: _noteCtrl.text.trim(),
                    category: _category,
                    isPrefix: effectivePrefix,
                  ));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleSwitchRow extends StatelessWidget {
  const _RuleSwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7.5),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.label.copyWith(
                      fontSize: 14,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTypography.meta.copyWith(
                      fontSize: 11.5,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Switch.adaptive(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _InlineActionChip extends StatelessWidget {
  const _InlineActionChip({
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SpringButton(
      onPressed: onTap,
      borderRadius: AppRadius.borderPill,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: filled ? color : palette.surface,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: filled ? color : color.withValues(alpha: 0.35),
          ),
        ),
        child: Text(
          label,
          style: AppTypography.label.copyWith(
            fontSize: 12,
            color: filled ? Colors.white : color,
          ),
        ),
      ),
    );
  }
}
