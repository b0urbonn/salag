import 'dart:async';
import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/models/web_guard_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/storage/local_store.dart';
import '../theme/app_tokens.dart';
import '../widgets/confirm_modal.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/info_tip_button.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import '../widgets/web_guard/web_guard_extensions.dart';
import 'phone_adware_guard_screen.dart';
import 'pro_paywall_screen.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

/// Guardia **Web Guard** — 100% on-device Android `VpnService` DNS sinkhole
/// for blocking distracting sites, PH illegal gambling/scatter domains, and
/// gibberish/burner scam domains with zero remote VPN servers.
class WebGuardScreen extends StatefulWidget {
  const WebGuardScreen({
    super.key,
    required this.settings,
    required this.store,
    required this.androidBridge,
    this.officialDomains = const <String>{},
    this.onStatusChanged,
    this.onOpenAdwareGuard,
    this.focusLockDurationSeconds = 30,
  });

  final AppSettings settings;
  final LocalStore store;
  final AndroidBridge androidBridge;
  final Set<String> officialDomains;
  final ValueChanged<WebGuardStatus>? onStatusChanged;
  final VoidCallback? onOpenAdwareGuard;

  /// Cooldown length for Focus Lock confirmation dialogs (default 30 seconds).
  final int focusLockDurationSeconds;

  @override
  State<WebGuardScreen> createState() => _WebGuardScreenState();
}

class _WebGuardScreenState extends State<WebGuardScreen>
    with WidgetsBindingObserver {
  static const Color _crimsonAccent = Color(0xFFD91E2A);

  final TextEditingController _siteController = TextEditingController();
  final TextEditingController _allowlistController = TextEditingController();

  WebGuardSettings _webSettings = const WebGuardSettings();
  WebGuardStatus _status = const WebGuardStatus();
  List<WebGuardRule> _customRules = const [];
  List<String> _allowlist = const [];
  List<WebGuardLogEntry> _logs = const [];
  List<WebGuardFilterListInfo> _filterLists = const [];
  Set<String> _officialDomains = const <String>{};

  List<String> _parsedSites = const [];
  String? _allowlistPreview;
  bool _isToggling = false;
  bool _isTestingDns = false;
  bool _isRefreshingLists = false;
  WebGuardDnsSelfTestResult? _dnsSelfTestResult;
  int _selectedTab = 0; // 0 = Blocked, 1 = Packs, 2 = Log
  bool _allowlistExpanded = false;

  bool get _isTl => widget.settings.language == AppLanguage.taglish;
  bool get _haptics => widget.settings.hapticsEnabled;

  int get _enabledShieldPackCount =>
      (_webSettings.blockGamblingPack ? 1 : 0) +
      (_webSettings.blockScamDgaPack ? 1 : 0) +
      (_webSettings.blockAutoInstallPack ? 1 : 0) +
      (_webSettings.blockMalvertisingPack ? 1 : 0) +
      (_status.isDirectEdition && _webSettings.blockAdsTrackersPack ? 1 : 0) +
      _webSettings.focusSocialIds.length;

  @override
  void initState() {
    super.initState();
    _officialDomains = widget.officialDomains.isNotEmpty
        ? widget.officialDomains
        : kBundledOfficialPhDomains;
    WidgetsBinding.instance.addObserver(this);
    _siteController.addListener(_onSiteInputChanged);
    _allowlistController.addListener(_onAllowlistInputChanged);
    unawaited(_loadAll());
  }

  @override
  void didUpdateWidget(covariant WebGuardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.officialDomains.isNotEmpty &&
        widget.officialDomains != oldWidget.officialDomains) {
      _officialDomains = widget.officialDomains;
    }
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
    _siteController.removeListener(_onSiteInputChanged);
    _allowlistController.removeListener(_onAllowlistInputChanged);
    _siteController.dispose();
    _allowlistController.dispose();
    super.dispose();
  }

  /// Splits the quick-add field into individual domains so users can paste a
  /// whole list (one per line, or comma/space separated) at once.
  List<String> _parseSiteTokens() {
    final tokens = _siteController.text
        .split(RegExp(r'[\s,;]+'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty);
    final seen = <String>{};
    final out = <String>[];
    for (final token in tokens) {
      final normalized = normalizeWebGuardDomain(token);
      if (normalized != null && seen.add(normalized)) {
        out.add(normalized);
      }
    }
    return out;
  }

  void _onSiteInputChanged() {
    _parsedSites = _parseSiteTokens();
    setState(() {});
  }

  void _onAllowlistInputChanged() {
    final next = normalizeWebGuardDomain(_allowlistController.text);
    if (next != _allowlistPreview) {
      setState(() => _allowlistPreview = next);
    } else {
      setState(() {});
    }
  }

  Future<void> _loadAll() async {
    final results = await Future.wait<Object>([
      widget.store.loadWebGuardSettings(),
      widget.store.loadWebGuardBlocklist(),
      widget.store.loadWebGuardAllowlist(),
      widget.androidBridge.getWebGuardStatus(),
      widget.androidBridge.loadWebGuardLogs(),
    ]);
    if (!mounted) return;
    final loadedSettings = results[0] as WebGuardSettings;
    final loadedRules = List<WebGuardRule>.of(results[1] as List<WebGuardRule>);
    final loadedAllowlist = List<String>.of(results[2] as List<String>);
    final loadedStatus = results[3] as WebGuardStatus;
    final loadedLogs = List<WebGuardLogEntry>.of(
      results[4] as List<WebGuardLogEntry>,
    );
    final loadedFilterLists = loadedStatus.isDirectEdition
        ? await widget.androidBridge.getWebGuardFilterLists()
        : const <WebGuardFilterListInfo>[];
    if (!mounted) return;

    setState(() {
      _webSettings = loadedSettings;
      _customRules = loadedRules;
      _allowlist = loadedAllowlist;
      _status = loadedStatus;
      _logs = loadedLogs;
      _filterLists = loadedFilterLists;
    });
    widget.onStatusChanged?.call(loadedStatus);
    unawaited(_syncNativeConfig());
  }

  Future<void> _refreshFilterLists({String? listId}) async {
    if (!_status.isDirectEdition || _isRefreshingLists) return;
    if (!await showProPaywall(context, isTaglish: _isTl)) return;
    if (!mounted) return;
    if (_haptics) HapticFeedback.lightImpact();
    setState(() => _isRefreshingLists = true);
    try {
      final res = await widget.androidBridge.refreshWebGuardFilterLists(
        id: listId,
      );
      final nextStatus = await widget.androidBridge.getWebGuardStatus();
      if (!mounted) return;
      setState(() {
        if (res.lists.isNotEmpty) _filterLists = res.lists;
        _status = nextStatus;
      });
      widget.onStatusChanged?.call(nextStatus);
      if (res.updatedCount > 0) {
        _showSnack(
          _isTl
              ? 'Na-update ang ${res.updatedCount} filterlist (${nextStatus.adsFullRuleCount} kabuuang rules).'
              : 'Updated ${res.updatedCount} filterlist${res.updatedCount == 1 ? '' : 's'} (${nextStatus.adsFullRuleCount} active rules).',
        );
      } else if (res.failedCount > 0 && res.unchangedCount == 0) {
        _showSnack(
          _isTl
              ? 'Hindi ma-download ang filterlist. Suriin ang internet connection.'
              : 'Could not download filterlists. Check your internet connection.',
        );
      } else {
        _showSnack(
          _isTl
              ? 'Up to date na ang lahat ng filterlists.'
              : 'All enabled filterlists are already up to date.',
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshingLists = false);
    }
  }

  Future<void> _toggleFilterList(
    WebGuardFilterListInfo list,
    bool enabled,
  ) async {
    if (!_status.isDirectEdition) return;
    if (enabled && !await showProPaywall(context, isTaglish: _isTl)) return;
    if (!mounted) return;
    if (_haptics) HapticFeedback.selectionClick();
    final updatedLists = await widget.androidBridge.toggleWebGuardFilterList(
      id: list.id,
      enabled: enabled,
    );
    final nextStatus = await widget.androidBridge.getWebGuardStatus();
    if (!mounted) return;
    setState(() {
      if (updatedLists.isNotEmpty) _filterLists = updatedLists;
      _status = nextStatus;
    });
    widget.onStatusChanged?.call(nextStatus);
    if (enabled && list.domainCount == 0) {
      unawaited(_refreshFilterLists(listId: list.id));
    }
  }

  Future<void> _promptAddCustomFilterList() async {
    if (!_status.isDirectEdition) return;
    if (!await showProPaywall(context, isTaglish: _isTl)) return;
    if (!mounted) return;
    final isTl = _isTl;
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final palette = context.palette;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.surface,
        title: Text(
          isTl ? 'Magdagdag ng Filterlist URL' : 'Add Custom Filterlist URL',
          style: AppTypography.title.copyWith(fontSize: 17, color: palette.ink),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: isTl
                    ? 'Pangalan (hal. HaGeZi TIF)'
                    : 'Name (e.g. HaGeZi TIF)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: urlCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'https://... (.txt / hosts / ABP)',
                hintText: 'https://cdn.jsdelivr.net/gh/...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isTl ? 'Kanselahin' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isTl ? 'Idagdag' : 'Add & Fetch'),
          ),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final url = urlCtrl.text.trim();
    nameCtrl.dispose();
    urlCtrl.dispose();
    if (submitted != true || !mounted) return;
    if (url.isEmpty) return;

    setState(() => _isRefreshingLists = true);
    try {
      final res = await widget.androidBridge.addCustomWebGuardFilterList(
        name: name.isEmpty ? 'Custom List' : name,
        url: url,
      );
      final nextStatus = await widget.androidBridge.getWebGuardStatus();
      if (!mounted) return;
      if (res.ok) {
        setState(() {
          if (res.lists.isNotEmpty) _filterLists = res.lists;
          _status = nextStatus;
        });
        widget.onStatusChanged?.call(nextStatus);
        _showSnack(
          isTl
              ? 'Naidagdag ang custom filterlist.'
              : 'Custom filterlist added.',
        );
      } else {
        _showSnack(
          res.error ??
              (isTl
                  ? 'Hindi valid ang HTTPS filterlist URL.'
                  : 'Please enter a valid public https:// filterlist URL.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshingLists = false);
    }
  }

  Future<void> _removeCustomFilterList(WebGuardFilterListInfo list) async {
    if (!mounted) return;
    final confirmed = await showConfirmModal(
      context: context,
      title: _isTl ? 'Alisin ang filterlist?' : 'Remove custom filterlist?',
      message: _isTl
          ? 'Aalisin ang "${list.name}" sa iyong online ad-block lists.'
          : 'Remove "${list.name}" from your online filterlists?',
      confirmLabel: _isTl ? 'Alisin' : 'Remove',
      cancelLabel: _isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final updated = await widget.androidBridge.removeCustomWebGuardFilterList(
      list.id,
    );
    final nextStatus = await widget.androidBridge.getWebGuardStatus();
    if (!mounted) return;
    setState(() {
      _filterLists = updated;
      _status = nextStatus;
    });
    widget.onStatusChanged?.call(nextStatus);
  }

  Future<void> _refreshNativeStatusAndLogs() async {
    final results = await Future.wait<Object>([
      widget.androidBridge.getWebGuardStatus(),
      widget.androidBridge.loadWebGuardLogs(),
    ]);
    if (!mounted) return;
    final nextStatus = results[0] as WebGuardStatus;
    final nextLogs = List<WebGuardLogEntry>.of(
      results[1] as List<WebGuardLogEntry>,
    );
    setState(() {
      _status = nextStatus;
      _logs = nextLogs;
    });
    widget.onStatusChanged?.call(nextStatus);
  }

  Future<void> _syncNativeConfig() async {
    final customDomains = _customRules
        .map((r) => r.domain)
        .toList(growable: false);
    final gamblingDomains = _webSettings.blockGamblingPack
        ? kGamblingPresetDomains
        : const <String>[];
    final focusDomains = computeFocusDomains(_webSettings.focusSocialIds);
    final allowlistDomains = buildEffectiveWebGuardAllowlist(
      userAllowlist: _allowlist,
      officialDomains: _officialDomains,
      customBlockedDomains: customDomains,
      focusBlockedDomains: focusDomains,
    );

    await widget.androidBridge.syncWebGuardConfig(
      customDomains: customDomains,
      gamblingDomains: gamblingDomains,
      focusDomains: focusDomains,
      allowlistDomains: allowlistDomains,
      blockGamblingPack: _webSettings.blockGamblingPack,
      blockScamDgaPack: _webSettings.blockScamDgaPack,
      blockAutoInstallPack: _webSettings.blockAutoInstallPack,
      blockMalvertisingPack: _webSettings.blockMalvertisingPack,
      blockAdsTrackersPack:
          _status.isDirectEdition && _webSettings.blockAdsTrackersPack,
    );

    final refreshed = await widget.androidBridge.getWebGuardStatus();
    if (!mounted) return;
    final effectiveStatus = refreshed.activeRuleCount > 0 || refreshed.isRunning
        ? refreshed
        : refreshed.copyWith(
            activeRuleCount: totalActiveRuleCount(
              customRules: _customRules,
              settings: _webSettings,
              status: refreshed,
            ),
          );
    setState(() => _status = effectiveStatus);
    widget.onStatusChanged?.call(effectiveStatus);
  }

  Future<void> _openAdwareCleaner() async {
    if (widget.onOpenAdwareGuard != null) {
      widget.onOpenAdwareGuard!.call();
      return;
    }
    if (!await showProPaywall(context, isTaglish: _isTl)) return;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhoneAdwareGuardScreen(
          settings: widget.settings,
          androidBridge: widget.androidBridge,
        ),
      ),
    );
  }

  Future<void> _pauseForMinutes(int minutes) async {
    final allowed = await _guardWithFocusLock(
      _isTl
          ? 'I-pause ang Web Guard nang $minutes minuto'
          : 'Pause Web Guard for $minutes minutes',
    );
    if (!allowed || !mounted) return;
    if (_haptics) HapticFeedback.lightImpact();
    final nextStatus = await widget.androidBridge.pauseWebGuard(minutes);
    if (!mounted) return;
    setState(() {
      _status = nextStatus;
      _dnsSelfTestResult = null;
    });
    widget.onStatusChanged?.call(nextStatus);
    _showSnack(
      _isTl
          ? 'Pansamantalang naka-pause ang Web Guard nang ${minutes}m.'
          : 'Web Guard paused for ${minutes}m.',
    );
  }

  Future<void> _resumeNow() async {
    if (_haptics) HapticFeedback.lightImpact();
    final nextStatus = await widget.androidBridge.pauseWebGuard(0);
    if (!mounted) return;
    setState(() {
      _status = nextStatus;
      _dnsSelfTestResult = null;
    });
    widget.onStatusChanged?.call(nextStatus);
    _showSnack(_isTl ? 'Aktibo na ulit ang Web Guard.' : 'Web Guard resumed.');
  }

  Future<void> _runDnsSelfTest() async {
    if (_isTestingDns) return;
    if (_haptics) HapticFeedback.selectionClick();
    setState(() => _isTestingDns = true);
    try {
      final res = await widget.androidBridge.runWebGuardDnsSelfTest();
      if (!mounted) return;
      setState(() => _dnsSelfTestResult = res);
    } finally {
      if (mounted) setState(() => _isTestingDns = false);
    }
  }

  Future<void> _toggleAutoInstallPack(bool next) async {
    if (!next) {
      final allowed = await _guardWithFocusLock(
        _isTl
            ? 'I-off ang Auto-Installer & Bloatware Shield'
            : 'Disable Auto-Installer & Bloatware Shield',
      );
      if (!allowed || !mounted) return;
    }
    if (_haptics) HapticFeedback.selectionClick();
    final updated = _webSettings.copyWith(blockAutoInstallPack: next);
    setState(() => _webSettings = updated);
    await widget.store.saveWebGuardSettings(updated);
    await _syncNativeConfig();
  }

  Future<void> _toggleMalvertisingPack(bool next) async {
    if (!next) {
      final allowed = await _guardWithFocusLock(
        _isTl
            ? 'I-off ang Pop-Up Adware & Malvertising Shield'
            : 'Disable Pop-Up Adware & Malvertising Shield',
      );
      if (!allowed || !mounted) return;
    }
    if (_haptics) HapticFeedback.selectionClick();
    final updated = _webSettings.copyWith(blockMalvertisingPack: next);
    setState(() => _webSettings = updated);
    await widget.store.saveWebGuardSettings(updated);
    await _syncNativeConfig();
  }

  Future<void> _toggleAdsTrackersPack(bool next) async {
    if (!_status.isDirectEdition) return;
    if (!next) {
      final allowed = await _guardWithFocusLock(
        _isTl
            ? 'I-off ang Full Website & In-App Ad Blocker'
            : 'Disable Full Website & In-App Ad Blocker',
      );
      if (!allowed || !mounted) return;
    }
    if (_haptics) HapticFeedback.selectionClick();
    final updated = _webSettings.copyWith(blockAdsTrackersPack: next);
    setState(() => _webSettings = updated);
    await widget.store.saveWebGuardSettings(updated);
    await _syncNativeConfig();
  }

  Future<void> _allowDomainFromLog(String domain) async {
    final normalized =
        normalizeWebGuardDomain(domain) ?? domain.trim().toLowerCase();
    if (normalized.isEmpty) return;
    final allowed = await _guardWithFocusLock(
      _isTl ? 'Payagan ang $normalized' : 'Allow $normalized',
    );
    if (!allowed || !mounted) return;
    if (_haptics) HapticFeedback.lightImpact();

    final nextAllowlist = [
      normalized,
      ..._allowlist.where((d) => d != normalized),
    ];
    setState(() => _allowlist = nextAllowlist);
    await widget.store.saveWebGuardAllowlist(nextAllowlist);
    await _syncNativeConfig();
    if (!mounted) return;
    showGuardiaSnackBar(
      context,
      SnackBar(
        content: Text(
          _isTl
              ? 'Idinagdag ang $normalized sa Allowlist.'
              : 'Added $normalized to Allowlist.',
        ),
        action: SnackBarAction(
          label: _isTl ? 'I-undo' : 'Undo',
          onPressed: () => unawaited(_removeAllowlistDomain(normalized)),
        ),
      ),
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    showGuardiaSnackBar(context, SnackBar(content: Text(message)));
  }

  Future<bool> _guardWithFocusLock(String actionDescription) async {
    if (!_webSettings.focusLockEnabled || !_status.isRunning) {
      return true;
    }
    if (_haptics) HapticFeedback.mediumImpact();
    final confirmed = await _showFocusLockDialog(
      context: context,
      isTaglish: _isTl,
      actionDescription: actionDescription,
      durationSeconds: widget.focusLockDurationSeconds,
    );
    return confirmed;
  }

  Future<void> _toggleWebGuard(bool enable) async {
    if (_isToggling) return;
    if (_haptics) HapticFeedback.lightImpact();

    if (enable) {
      if (!_webSettings.vpnDisclosureAccepted) {
        final accepted = await _showVpnDisclosureDialog(
          context: context,
          isTaglish: _isTl,
        );
        if (!accepted || !mounted) return;
        final updatedSettings = _webSettings.copyWith(
          vpnDisclosureAccepted: true,
        );
        setState(() => _webSettings = updatedSettings);
        await widget.store.saveWebGuardSettings(updatedSettings);
      }

      setState(() => _isToggling = true);
      try {
        await _syncNativeConfig();
        final startResult = await widget.androidBridge.startWebGuard();
        if (!mounted) return;
        final nextStatus = startResult.status;
        setState(() => _status = nextStatus);
        widget.onStatusChanged?.call(nextStatus);

        if (startResult.started || nextStatus.isRunning) {
          unawaited(_refreshNativeStatusAndLogs());
          _showSnack(
            _isTl
                ? 'Aktibo na ang Web Guard sa device mo.'
                : 'Web Guard is now active on your device.',
          );
        } else if (startResult.denied) {
          _showSnack(
            _isTl
                ? 'Kailangan ang local VPN permission para ma-filter ang DNS sa device.'
                : 'Local VPN permission is required to filter DNS on-device.',
          );
        } else {
          _showSnack(
            _isTl
                ? 'Hindi pa ma-start ang Web Guard sa device na ito.'
                : 'Could not start Web Guard on this device.',
          );
        }
      } finally {
        if (mounted) setState(() => _isToggling = false);
      }
    } else {
      final allowed = await _guardWithFocusLock(
        _isTl ? 'I-off ang Web Guard' : 'Turn off Web Guard',
      );
      if (!allowed || !mounted) return;

      setState(() => _isToggling = true);
      try {
        await widget.androidBridge.stopWebGuard();
        final refreshed = await widget.androidBridge.getWebGuardStatus();
        if (!mounted) return;
        final nextStatus = refreshed.copyWith(isRunning: false);
        setState(() => _status = nextStatus);
        widget.onStatusChanged?.call(nextStatus);
        _showSnack(_isTl ? 'Naka-off na ang Web Guard.' : 'Web Guard stopped.');
      } finally {
        if (mounted) setState(() => _isToggling = false);
      }
    }
  }

  Future<void> _addCustomSite() async {
    final parsed = _parseSiteTokens();
    if (parsed.isEmpty) {
      _showSnack(
        _isTl
            ? 'Maglagay ng valid na website domain (hal. tiktok.com).'
            : 'Enter a valid website domain (e.g. tiktok.com).',
      );
      return;
    }
    if (_haptics) HapticFeedback.lightImpact();

    final existing = _customRules.map((r) => r.domain).toSet();
    final fresh = parsed.where((d) => !existing.contains(d)).toList();
    final alreadyBlocked = parsed.length - fresh.length;
    if (fresh.isEmpty) {
      _showSnack(
        _isTl
            ? 'Naka-block na lahat ng na-enter na sites.'
            : 'All entered sites are already blocked.',
      );
      _siteController.clear();
      setState(() => _parsedSites = const []);
      return;
    }

    final now = DateTime.now();
    final newRules = [
      for (final domain in fresh)
        WebGuardRule(
          id: 'wg_${now.microsecondsSinceEpoch}_${domain.hashCode}',
          domain: domain,
          label: '',
          addedAt: now,
        ),
      ..._customRules,
    ];
    final nextAllowlist = _allowlist
        .where((d) => !fresh.contains(d))
        .toList(growable: false);

    _siteController.clear();

    setState(() {
      _customRules = newRules;
      _allowlist = nextAllowlist;
      _parsedSites = const [];
    });

    await widget.store.saveWebGuardBlocklist(newRules);
    await widget.store.saveWebGuardAllowlist(nextAllowlist);
    await _syncNativeConfig();

    final skippedNote = alreadyBlocked > 0
        ? (_isTl
              ? ' ($alreadyBlocked nakasama na)'
              : ' ($alreadyBlocked already listed)')
        : '';
    _showSnack(
      fresh.length == 1
          ? (_isTl
                ? 'Naka-block na ang ${fresh.first} at lahat ng subdomain nito.$skippedNote'
                : 'Blocked ${fresh.first} & all subdomains.$skippedNote')
          : (_isTl
                ? 'Na-block ang ${fresh.length} site kasama ang lahat ng subdomain.$skippedNote'
                : 'Blocked ${fresh.length} sites incl. all subdomains.$skippedNote'),
    );
  }

  Future<void> _removeCustomRule(WebGuardRule rule) async {
    final allowed = await _guardWithFocusLock(
      _isTl ? 'Alisin ang ${rule.domain}' : 'Remove ${rule.domain}',
    );
    if (!allowed || !mounted) return;
    if (_haptics) HapticFeedback.lightImpact();

    final nextRules = _customRules
        .where((r) => r.id != rule.id)
        .toList(growable: false);
    setState(() => _customRules = nextRules);
    await widget.store.saveWebGuardBlocklist(nextRules);
    await _syncNativeConfig();
  }

  Future<void> _toggleGamblingPack(bool next) async {
    if (!next) {
      final allowed = await _guardWithFocusLock(
        _isTl
            ? 'I-off ang Gambling & Scatter Pack'
            : 'Disable Gambling & Scatter Pack',
      );
      if (!allowed || !mounted) return;
    }
    if (_haptics) HapticFeedback.selectionClick();
    final updated = _webSettings.copyWith(blockGamblingPack: next);
    setState(() => _webSettings = updated);
    await widget.store.saveWebGuardSettings(updated);
    await _syncNativeConfig();
  }

  Future<void> _toggleScamDgaPack(bool next) async {
    if (!next) {
      final allowed = await _guardWithFocusLock(
        _isTl
            ? 'I-off ang Scam & Burner Domain Shield'
            : 'Disable Scam & Burner Domain Shield',
      );
      if (!allowed || !mounted) return;
    }
    if (_haptics) HapticFeedback.selectionClick();
    final updated = _webSettings.copyWith(blockScamDgaPack: next);
    setState(() => _webSettings = updated);
    await widget.store.saveWebGuardSettings(updated);
    await _syncNativeConfig();
  }

  Future<void> _toggleFocusSocialPack(String packId) async {
    final pack = kFocusSocialPacks[packId];
    if (pack == null) return;
    final currentlyBlocked = _webSettings.focusSocialIds.contains(packId);
    if (currentlyBlocked) {
      final allowed = await _guardWithFocusLock(
        _isTl
            ? 'I-unblock ang ${pack.displayName}'
            : 'Unblock ${pack.displayName}',
      );
      if (!allowed || !mounted) return;
    }
    if (_haptics) HapticFeedback.selectionClick();
    final nextSet = Set<String>.of(_webSettings.focusSocialIds);
    if (currentlyBlocked) {
      nextSet.remove(packId);
    } else {
      nextSet.add(packId);
    }
    final updated = _webSettings.copyWith(focusSocialIds: nextSet);
    setState(() => _webSettings = updated);
    await widget.store.saveWebGuardSettings(updated);
    await _syncNativeConfig();
  }

  Future<void> _toggleFocusLock(bool next) async {
    if (!next) {
      final allowed = await _guardWithFocusLock(
        _isTl ? 'I-off ang Focus Lock' : 'Turn off Focus Lock',
      );
      if (!allowed || !mounted) return;
    }
    if (_haptics) HapticFeedback.selectionClick();
    final updated = _webSettings.copyWith(focusLockEnabled: next);
    setState(() => _webSettings = updated);
    await widget.store.saveWebGuardSettings(updated);
  }

  Future<void> _addAllowlistDomain() async {
    final normalized = normalizeWebGuardDomain(_allowlistController.text);
    if (normalized == null) {
      _showSnack(
        _isTl
            ? 'Maglagay ng valid na domain para sa allowlist (hal. myworksite.com).'
            : 'Enter a valid domain for your allowlist (e.g. myworksite.com).',
      );
      return;
    }
    if (_haptics) HapticFeedback.lightImpact();

    final nextAllowlist = [
      normalized,
      ..._allowlist.where((d) => d != normalized),
    ];
    _allowlistController.clear();
    setState(() {
      _allowlist = nextAllowlist;
      _allowlistPreview = null;
    });
    await widget.store.saveWebGuardAllowlist(nextAllowlist);
    await _syncNativeConfig();

    _showSnack(
      _isTl
          ? 'Laging pinapayagan na ang $normalized.'
          : '$normalized is now always allowed.',
    );
  }

  Future<void> _removeAllowlistDomain(String domain) async {
    if (_haptics) HapticFeedback.lightImpact();
    final nextAllowlist = _allowlist
        .where((d) => d != domain)
        .toList(growable: false);
    setState(() => _allowlist = nextAllowlist);
    await widget.store.saveWebGuardAllowlist(nextAllowlist);
    await _syncNativeConfig();
  }

  Future<void> _clearLogs() async {
    if (_logs.isEmpty) return;
    final confirmed = await showConfirmModal(
      context: context,
      title: _isTl ? 'Burahin ang Web Guard Log?' : 'Clear Blocked Log?',
      message: _isTl
          ? 'Buburahin nito ang ${_logs.length} naka-record na na-block na website attempt sa device. Mananatili ang iyong mga block rule.'
          : 'This removes ${_logs.length} locally recorded blocked attempts from this device. Your blocking rules stay active.',
      confirmLabel: _isTl ? 'Burahin Lahat' : 'Clear Log',
      cancelLabel: _isTl ? 'Kanselahin' : 'Cancel',
      iconName: 'trash',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    if (_haptics) HapticFeedback.lightImpact();
    await widget.androidBridge.clearWebGuardLogs();
    if (!mounted) return;
    setState(() => _logs = const []);
  }

  String _formatRelativeTime(DateTime ts) {
    final diff = DateTime.now().difference(ts);
    if (diff.inSeconds < 60) {
      return _isTl ? 'Ngayon lang' : 'Just now';
    }
    if (diff.inMinutes < 60) {
      return _isTl ? '${diff.inMinutes}m nakalipas' : '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return _isTl ? '${diff.inHours}h nakalipas' : '${diff.inHours}h ago';
    }
    return _isTl ? '${diff.inDays}d nakalipas' : '${diff.inDays}d ago';
  }

  ({String label, GuardiaTone tone}) _reasonChipMeta(String rawReason) {
    final lower = rawReason.trim().toLowerCase();
    if (lower.contains('auto_install') || lower.contains('bloat')) {
      return (
        label: _isTl ? 'Auto-Install' : 'Auto-Install',
        tone: GuardiaTone.danger,
      );
    }
    if (lower.contains('malvert') || lower.contains('popup')) {
      return (label: _isTl ? 'Pop-Up' : 'Pop-Up', tone: GuardiaTone.danger);
    }
    if (lower.contains('ad_tracker') || lower == 'ads') {
      return (
        label: _isTl ? 'Ads/Tracker' : 'Ad/Tracker',
        tone: GuardiaTone.warning,
      );
    }
    if (lower.contains('gambl') || lower.contains('scatter')) {
      return (label: _isTl ? 'Sugal' : 'Gambling', tone: GuardiaTone.danger);
    }
    if (lower.contains('scam') ||
        lower.contains('dga') ||
        lower.contains('phish') ||
        lower.contains('burner')) {
      return (label: 'Scam', tone: GuardiaTone.warning);
    }
    if (lower.contains('focus') || lower.contains('social')) {
      return (label: 'Focus', tone: GuardiaTone.brand);
    }
    return (label: 'Custom', tone: GuardiaTone.neutral);
  }

  Future<void> _showHowItWorksSheet() async {
    if (_haptics) HapticFeedback.selectionClick();
    final palette = context.palette;
    final isTl = _isTl;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomPad = MediaQuery.paddingOf(ctx).bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPad + 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.lineStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const TintedIconBadge(
                      iconName: 'globe',
                      size: 38,
                      iconSize: 18,
                      radius: 11,
                      tone: GuardiaTone.brand,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isTl
                            ? 'Paano gumagana ang Web Guard?'
                            : 'How Web Guard works',
                        style: AppTypography.h2.copyWith(
                          fontSize: 18,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _HelpTipItem(
                  iconName: 'shield-check',
                  tone: GuardiaTone.success,
                  title: isTl
                      ? 'Gumagana sa LAHAT ng browser at apps'
                      : 'Works across ALL browsers & apps',
                  body: isTl
                      ? 'Hindi lang sa Chrome — harang ang blocked domains sa Chrome, Brave, Samsung Internet, Firefox, Edge, Messenger links, TikTok, YouTube, at iba pang apps sa buong phone gamit ang lokal na Android DNS filter.'
                      : 'Not just Chrome — blocks domains system-wide across Chrome, Brave, Samsung Internet, Firefox, Edge, Messenger in-app links, TikTok, YouTube, and other apps via Android’s local DNS filter.',
                ),
                const SizedBox(height: 10),
                _HelpTipItem(
                  iconName: 'info',
                  tone: GuardiaTone.warning,
                  title: isTl
                      ? 'Bumubukas pa rin sa browser? (Secure / Private DNS)'
                      : 'Still opens in a browser? (Secure / Private DNS)',
                  body: isTl
                      ? '1) Sa Chrome: Settings → Privacy and security → i-off ang "Use secure DNS".\n2) Sa Android Settings → Network & internet → Private DNS → itakda sa "Off" o "Automatic" para hindi ma-bypass ang lokal na DNS filter.'
                      : '1) In Chrome: Settings → Privacy and security → turn off "Use secure DNS".\n2) In Android Settings → Network & internet → Private DNS → set to "Off" or "Automatic" so browsers don’t bypass local DNS.',
                ),
                const SizedBox(height: 10),
                _HelpTipItem(
                  iconName: 'alert-circle',
                  tone: GuardiaTone.neutral,
                  title: isTl
                      ? 'Saklaw at limitasyon ng DNS filtering'
                      : 'What DNS filtering blocks (and cannot block)',
                  body: isTl
                      ? 'Harang ang third-party pop-ups, scam redirectors, OEM auto-installers, at external ad servers sa lahat ng browser at apps. Hindi maaalis ng DNS mag-isa ang first-party ads na galing sa mismong domain ng app (hal. YouTube in-app video ads o Facebook feed sponsored posts).'
                      : 'Blocks third-party pop-ups, scam redirectors, OEM auto-installers & external ad/tracker servers system-wide. DNS alone cannot strip first-party ads served from the same host as content (e.g. YouTube in-app video ads or Facebook/TikTok sponsored posts).',
                ),
                const SizedBox(height: 10),
                _HelpTipItem(
                  iconName: 'lock',
                  tone: GuardiaTone.neutral,
                  title: isTl
                      ? '100% sa device lang · Walang remote VPN'
                      : '100% on-device · Zero remote VPN',
                  body: isTl
                      ? 'Walang remote VPN server at walang browsing history na lumalabas sa phone mo. Tanging DNS lookup lang ang dumadaan sa local filter — hindi bumabagal ang internet mo.'
                      : 'No external VPN server and zero browsing history leaves your phone. Only DNS lookups pass through the local filter, so your internet speed stays untouched.',
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: isTl ? 'Sige, naintindihan' : 'Got it',
                  minHeight: 46,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Bottom sheet shown when a custom blocked site row is tapped — shows the
  /// rule details and offers a one-tap unblock.
  Future<void> _showRuleDetails(WebGuardRule rule) async {
    if (_haptics) HapticFeedback.selectionClick();
    final palette = context.palette;
    final isTl = _isTl;
    final locked = _webSettings.focusLockEnabled;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomPad = MediaQuery.paddingOf(ctx).bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPad + 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.lineStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const TintedIconBadge(
                      iconName: 'shield-ban',
                      size: 38,
                      iconSize: 18,
                      radius: 11,
                      tone: GuardiaTone.danger,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isTl ? 'Site na na-block' : 'Blocked site',
                        style: AppTypography.h2.copyWith(
                          fontSize: 18,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: palette.canvas,
                    borderRadius: AppRadius.borderMd,
                    border: Border.all(color: palette.line),
                  ),
                  child: Text(
                    rule.domain,
                    style: AppTypography.mono.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  iconName: 'clock',
                  label: isTl ? 'Na-block' : 'Blocked',
                  value: _formatRelativeTime(rule.addedAt),
                ),
                _DetailRow(
                  iconName: 'globe',
                  label: isTl ? 'Saklaw' : 'Covers',
                  value: isTl
                      ? 'Domain + lahat ng subdomain'
                      : 'Domain + all subdomains',
                ),
                if (rule.label.isNotEmpty)
                  _DetailRow(
                    iconName: 'info',
                    label: isTl ? 'Label' : 'Label',
                    value: rule.label,
                  ),
                _DetailRow(
                  iconName: 'smartphone-otp',
                  label: isTl ? 'Gumagana sa' : 'Applies to',
                  value: isTl
                      ? 'Lahat ng browser at apps sa phone'
                      : 'All browsers & apps on this phone',
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: locked
                      ? (isTl
                            ? 'I-unblock (Focus Lock: hintayin ang 30s)'
                            : 'Unblock (Focus Lock: wait 30s)')
                      : (isTl ? 'I-unblock ang site' : 'Unblock this site'),
                  leadingIcon: 'shield-check',
                  minHeight: 48,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    unawaited(_removeCustomRule(rule));
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Full-height sheet listing every custom blocked site with its own scroll
  /// and search — keeps the Blocked tab compact even with hundreds of rules.
  Future<void> _showBlockedSitesSheet() async {
    final palette = context.palette;
    final isTl = _isTl;
    final locked = _webSettings.focusLockEnabled;
    var query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomPad = MediaQuery.paddingOf(ctx).bottom;
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.85;
        return SafeArea(
          top: false,
          child: SizedBox(
            height: maxHeight,
            child: StatefulBuilder(
              builder: (ctx, setSheetState) {
                final q = query.trim().toLowerCase();
                final rules = q.isEmpty
                    ? _customRules
                    : _customRules
                          .where(
                            (r) =>
                                r.domain.toLowerCase().contains(q) ||
                                r.label.toLowerCase().contains(q),
                          )
                          .toList(growable: false);
                return Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.lineStrong,
                        borderRadius: AppRadius.borderPill,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                      child: Row(
                        children: [
                          const TintedIconBadge(
                            iconName: 'shield-ban',
                            size: 38,
                            iconSize: 18,
                            radius: 11,
                            tone: GuardiaTone.danger,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTl
                                      ? 'Mga na-block na site'
                                      : 'Blocked sites',
                                  style: AppTypography.h2.copyWith(
                                    fontSize: 18,
                                    color: palette.ink,
                                  ),
                                ),
                                Text(
                                  '${_customRules.length} ${isTl ? 'site' : 'sites'}',
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: TextField(
                        onChanged: (v) => setSheetState(() => query = v),
                        style: AppTypography.body.copyWith(
                          fontSize: 15,
                          color: palette.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: isTl
                              ? 'Mag-search ng site…'
                              : 'Search sites…',
                          hintStyle: AppTypography.bodyMuted.copyWith(
                            fontSize: 14,
                            color: palette.muted,
                          ),
                          prefixIcon: PixelIcon(
                            'search',
                            size: 18,
                            color: palette.muted,
                          ),
                          filled: true,
                          fillColor: palette.canvas,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.borderMd,
                            borderSide: BorderSide(
                              color: palette.line,
                              width: 1,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.borderMd,
                            borderSide: BorderSide(
                              color: palette.line,
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: AppRadius.borderMd,
                            borderSide: BorderSide(
                              color: palette.brand,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: rules.isEmpty
                          ? Center(
                              child: Text(
                                q.isEmpty
                                    ? (isTl
                                          ? 'Wala pang na-block na site'
                                          : 'No blocked sites yet')
                                    : (isTl
                                          ? 'Walang tugmang site'
                                          : 'No matching sites'),
                                style: AppTypography.bodyMuted.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: EdgeInsets.fromLTRB(
                                12,
                                0,
                                12,
                                bottomPad + 16,
                              ),
                              itemCount: rules.length,
                              separatorBuilder: (_, _) =>
                                  Divider(height: 1, color: palette.line),
                              itemBuilder: (_, i) => _CustomRuleRow(
                                rule: rules[i],
                                isTaglish: isTl,
                                locked: locked && _status.isRunning,
                                onTap: () =>
                                    unawaited(_showRuleDetails(rules[i])),
                                onRemove: () => unawaited(
                                  _removeCustomRule(
                                    rules[i],
                                  ).then((_) => setSheetState(() {})),
                                ),
                              ),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// Full-height sheet listing every custom allowlisted domain with its own
  /// scroll and search — mirrors the blocked-sites viewer.
  Future<void> _showAllowlistSheet() async {
    final palette = context.palette;
    final isTl = _isTl;
    var query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomPad = MediaQuery.paddingOf(ctx).bottom;
        final maxHeight = MediaQuery.sizeOf(ctx).height * 0.85;
        return SafeArea(
          top: false,
          child: SizedBox(
            height: maxHeight,
            child: StatefulBuilder(
              builder: (ctx, setSheetState) {
                final q = query.trim().toLowerCase();
                final domains = q.isEmpty
                    ? _allowlist
                    : _allowlist
                          .where((d) => d.toLowerCase().contains(q))
                          .toList(growable: false);
                return Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.lineStrong,
                        borderRadius: AppRadius.borderPill,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                      child: Row(
                        children: [
                          const TintedIconBadge(
                            iconName: 'shield-check',
                            size: 38,
                            iconSize: 18,
                            radius: 11,
                            tone: GuardiaTone.success,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTl
                                      ? 'Custom na pinapayagan'
                                      : 'Custom allowed sites',
                                  style: AppTypography.h2.copyWith(
                                    fontSize: 18,
                                    color: palette.ink,
                                  ),
                                ),
                                Text(
                                  '${_allowlist.length} ${isTl ? 'site' : 'sites'}',
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: TextField(
                        onChanged: (v) => setSheetState(() => query = v),
                        style: AppTypography.body.copyWith(
                          fontSize: 15,
                          color: palette.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: isTl
                              ? 'Mag-search ng site…'
                              : 'Search sites…',
                          hintStyle: AppTypography.bodyMuted.copyWith(
                            fontSize: 14,
                            color: palette.muted,
                          ),
                          prefixIcon: PixelIcon(
                            'search',
                            size: 18,
                            color: palette.muted,
                          ),
                          filled: true,
                          fillColor: palette.canvas,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.borderMd,
                            borderSide: BorderSide(
                              color: palette.line,
                              width: 1,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.borderMd,
                            borderSide: BorderSide(
                              color: palette.line,
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: AppRadius.borderMd,
                            borderSide: BorderSide(
                              color: palette.brand,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: domains.isEmpty
                          ? Center(
                              child: Text(
                                q.isEmpty
                                    ? (isTl
                                          ? 'Wala pang custom na pinapayagan'
                                          : 'No custom allowed sites yet')
                                    : (isTl
                                          ? 'Walang tugmang site'
                                          : 'No matching sites'),
                                style: AppTypography.bodyMuted.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: EdgeInsets.fromLTRB(
                                12,
                                0,
                                12,
                                bottomPad + 16,
                              ),
                              itemCount: domains.length,
                              separatorBuilder: (_, _) =>
                                  Divider(height: 1, color: palette.line),
                              itemBuilder: (_, i) {
                                final domain = domains[i];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      PixelIcon(
                                        'globe',
                                        size: 16,
                                        color: palette.muted,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          domain,
                                          style: AppTypography.mono.copyWith(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: palette.ink,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: isTl
                                            ? 'Alisin sa allowlist'
                                            : 'Remove from allowlist',
                                        onPressed: () => unawaited(
                                          _removeAllowlistDomain(
                                            domain,
                                          ).then((_) => setSheetState(() {})),
                                        ),
                                        icon: PixelIcon(
                                          'trash',
                                          size: 17,
                                          color: palette.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// Centered popup shown when a log row is tapped — full details of the
  /// blocked attempt plus a quick allow / re-block action.
  Future<void> _showLogDetails(WebGuardLogEntry entry) async {
    if (_haptics) HapticFeedback.selectionClick();
    final palette = context.palette;
    final isTl = _isTl;
    final reasonMeta = _reasonChipMeta(entry.reason);
    final alreadyAllowed = _allowlist.any(
      (a) => matchesBlockedDomain(entry.domain, a),
    );
    final ts = entry.timestamp;
    String two(int v) => v.toString().padLeft(2, '0');
    final clock =
        '${two(ts.hour)}:${two(ts.minute)}:${two(ts.second)} · ${_formatRelativeTime(ts)}';

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    TintedIconBadge(
                      iconName: 'shield-ban',
                      size: 38,
                      iconSize: 18,
                      radius: 11,
                      tone: reasonMeta.tone == GuardiaTone.neutral
                          ? GuardiaTone.danger
                          : reasonMeta.tone,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isTl ? 'Na-block na site' : 'Blocked site',
                        style: AppTypography.h2.copyWith(
                          fontSize: 17,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: palette.canvas,
                    borderRadius: AppRadius.borderMd,
                    border: Border.all(color: palette.line),
                  ),
                  child: Text(
                    entry.domain,
                    style: AppTypography.mono.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _DetailRow(
                  iconName: 'clock',
                  label: isTl ? 'Oras' : 'Time',
                  value: clock,
                ),
                _DetailRow(
                  iconName: 'list-checks',
                  label: isTl ? 'Dahilan' : 'Reason',
                  value: reasonMeta.label,
                ),
                if (entry.vendor.isNotEmpty)
                  _DetailRow(
                    iconName: 'cpu',
                    label: isTl ? 'Vendor' : 'Vendor',
                    value: entry.vendor,
                  ),
                const SizedBox(height: 14),
                if (alreadyAllowed)
                  PrimaryButton(
                    label: isTl
                        ? 'I-block ulit ang site'
                        : 'Block this site again',
                    leadingIcon: 'shield-ban',
                    minHeight: 46,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      unawaited(_removeAllowlistDomain(entry.domain));
                    },
                  )
                else
                  PrimaryButton(
                    label: isTl ? 'Idagdag sa Allowlist' : 'Add to Allowlist',
                    leadingIcon: 'shield-check',
                    minHeight: 46,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      unawaited(_allowDomainFromLog(entry.domain));
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBlockedTab(
    AppPalette palette,
    bool isTl,
    bool isRunning,
    bool hasRawSiteInput,
    bool hasRawAllowInput,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Compact Quick-Add Site Bar (single clean input + inline Block button)
        SurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stackButton =
                      constraints.maxWidth < 310 || textScale >= 1.45;
                  final field = TextField(
                    controller: _siteController,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.done,
                    maxLines: 4,
                    minLines: 1,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _addCustomSite(),
                    style: AppTypography.body.copyWith(
                      fontSize: 16,
                      color: palette.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: isTl
                          ? 'URL o site — pwede mag-paste ng listahan'
                          : 'URL or site — paste a whole list',
                      hintStyle: AppTypography.bodyMuted.copyWith(
                        fontSize: 15,
                        color: palette.muted,
                      ),
                      filled: true,
                      fillColor: palette.canvas,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      suffixIcon: hasRawSiteInput
                          ? IconButton(
                              tooltip: isTl ? 'Burahin' : 'Clear',
                              onPressed: () => _siteController.clear(),
                              icon: PixelIcon(
                                'x-circle',
                                size: 17,
                                color: palette.muted,
                              ),
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.borderMd,
                        borderSide: BorderSide(color: palette.line, width: 1),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: AppRadius.borderMd,
                        borderSide: BorderSide(color: palette.line, width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: AppRadius.borderMd,
                        borderSide: BorderSide(
                          color: palette.brand,
                          width: 1.5,
                        ),
                      ),
                    ),
                  );
                  final button = PrimaryButton(
                    label: isTl ? 'I-block' : 'Block Site',
                    fullWidth: stackButton,
                    minHeight: 48,
                    backgroundColor: _parsedSites.isNotEmpty
                        ? _crimsonAccent
                        : null,
                    foregroundColor: _parsedSites.isNotEmpty
                        ? Colors.white
                        : null,
                    onPressed: _parsedSites.isNotEmpty ? _addCustomSite : null,
                  );
                  if (stackButton) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [field, const SizedBox(height: 10), button],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: field),
                      const SizedBox(width: 10),
                      button,
                    ],
                  );
                },
              ),
              if (hasRawSiteInput) ...[
                const SizedBox(height: 8),
                if (_parsedSites.isNotEmpty)
                  Row(
                    children: [
                      PixelIcon(
                        'check-circle',
                        size: 14,
                        color: palette.riskLow,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _parsedSites.length == 1
                              ? (isTl
                                    ? 'Iba-block ang ${_parsedSites.first} at lahat ng subdomain'
                                    : 'Will block ${_parsedSites.first} & all subdomains')
                              : (isTl
                                    ? '${_parsedSites.length} site ang irere-block kasama ang lahat ng subdomain'
                                    : 'Will block ${_parsedSites.length} sites incl. all subdomains'),
                          style: AppTypography.meta.copyWith(
                            fontSize: 12,
                            color: palette.riskLow,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      PixelIcon(
                        'alert-circle',
                        size: 14,
                        color: palette.riskMedium,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isTl
                              ? 'Maglagay ng valid na domain tulad ng scatter88.xyz'
                              : 'Enter a valid domain like scatter88.xyz',
                          style: AppTypography.meta.copyWith(
                            fontSize: 12,
                            color: palette.riskMedium,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. My Blocked Sites — compact entry card; the full list opens in its
        // own scrollable viewer so large lists don't stretch this page.
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: _customRules.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const TintedIconBadge(
                        iconName: 'globe',
                        size: 36,
                        iconSize: 17,
                        radius: 10,
                        tone: GuardiaTone.neutral,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isTl
                                  ? 'Wala pang custom blocked site'
                                  : 'No custom blocked sites yet',
                              style: AppTypography.label.copyWith(
                                fontSize: 14,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isTl
                                  ? 'Gumagana sa lahat ng browser at apps. Saklaw ang subdomains.'
                                  : 'Blocks across all browsers & apps, including subdomains.',
                              style: AppTypography.meta.copyWith(
                                fontSize: 12.5,
                                color: palette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : InkWell(
                  onTap: () {
                    if (_haptics) HapticFeedback.selectionClick();
                    unawaited(_showBlockedSitesSheet());
                  },
                  borderRadius: AppRadius.borderLg,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        const TintedIconBadge(
                          iconName: 'shield-ban',
                          size: 34,
                          iconSize: 16,
                          radius: 10,
                          tone: GuardiaTone.danger,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isTl ? 'Mga na-block na site' : 'Blocked sites',
                                style: AppTypography.label.copyWith(
                                  fontSize: 14,
                                  color: palette.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_customRules.length} ${isTl ? 'site · domain + subdomains' : 'sites · domain + subdomains'}',
                                style: AppTypography.meta.copyWith(
                                  fontSize: 12,
                                  color: palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PixelIcon(
                          'chevron-right',
                          size: 18,
                          color: palette.muted,
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 12),

        // 3. Compact Collapsible Always-Allowed (Allowlist) Accordion
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: AppRadius.borderLg,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InkWell(
                    onTap: () {
                      if (_haptics) HapticFeedback.selectionClick();
                      setState(() => _allowlistExpanded = !_allowlistExpanded);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const TintedIconBadge(
                            iconName: 'shield-check',
                            size: 32,
                            iconSize: 15,
                            radius: 9,
                            tone: GuardiaTone.success,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isTl
                                      ? 'Allowlist (Laging Pinapayagan)'
                                      : 'Always Allowed (Exceptions)',
                                  style: AppTypography.label.copyWith(
                                    fontSize: 14,
                                    color: palette.ink,
                                  ),
                                ),
                                Text(
                                  isTl
                                      ? '110 opisyal na PH sites + ${_allowlist.length} custom'
                                      : '110 official PH sites + ${_allowlist.length} custom',
                                  style: AppTypography.meta.copyWith(
                                    fontSize: 12,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedRotation(
                            turns: _allowlistExpanded ? 0.5 : 0.0,
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : AppDurations.selection,
                            child: PixelIcon(
                              'chevron-down',
                              size: 16,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_allowlistExpanded) ...[
                    Divider(height: 1, color: palette.line),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final textScale = MediaQuery.textScalerOf(
                                context,
                              ).scale(1.0);
                              final stackButton =
                                  constraints.maxWidth < 310 ||
                                  textScale >= 1.45;
                              final field = TextField(
                                controller: _allowlistController,
                                keyboardType: TextInputType.url,
                                textInputAction: TextInputAction.done,
                                autocorrect: false,
                                enableSuggestions: false,
                                onSubmitted: (_) => _addAllowlistDomain(),
                                style: AppTypography.body.copyWith(
                                  fontSize: 16,
                                  color: palette.ink,
                                ),
                                decoration: InputDecoration(
                                  hintText: isTl
                                      ? 'hal. myworksite.com'
                                      : 'e.g. myworksite.com',
                                  hintStyle: AppTypography.bodyMuted.copyWith(
                                    fontSize: 15,
                                    color: palette.muted,
                                  ),
                                  filled: true,
                                  fillColor: palette.canvas,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  suffixIcon: hasRawAllowInput
                                      ? IconButton(
                                          tooltip: isTl ? 'Burahin' : 'Clear',
                                          onPressed: () =>
                                              _allowlistController.clear(),
                                          icon: PixelIcon(
                                            'x-circle',
                                            size: 17,
                                            color: palette.muted,
                                          ),
                                        )
                                      : null,
                                  border: OutlineInputBorder(
                                    borderRadius: AppRadius.borderMd,
                                    borderSide: BorderSide(
                                      color: palette.line,
                                      width: 1,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: AppRadius.borderMd,
                                    borderSide: BorderSide(
                                      color: palette.line,
                                      width: 1,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: AppRadius.borderMd,
                                    borderSide: BorderSide(
                                      color: palette.brand,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              );
                              final button = SecondaryButton(
                                label: isTl ? 'Payagan' : 'Allow',
                                fullWidth: stackButton,
                                minHeight: 46,
                                onPressed: _allowlistPreview != null
                                    ? _addAllowlistDomain
                                    : null,
                              );
                              if (stackButton) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    field,
                                    const SizedBox(height: 8),
                                    button,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: field),
                                  const SizedBox(width: 8),
                                  button,
                                ],
                              );
                            },
                          ),
                          if (_allowlist.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            InkWell(
                              onTap: () {
                                if (_haptics) HapticFeedback.selectionClick();
                                unawaited(_showAllowlistSheet());
                              },
                              borderRadius: AppRadius.borderMd,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.canvas,
                                  borderRadius: AppRadius.borderMd,
                                  border: Border.all(color: palette.line),
                                ),
                                child: Row(
                                  children: [
                                    PixelIcon(
                                      'list-checks',
                                      size: 16,
                                      color: palette.muted,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${_allowlist.length} ${isTl ? 'custom na pinapayagan' : 'custom allowed sites'}',
                                        style: AppTypography.body.copyWith(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: palette.ink,
                                        ),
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
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPacksTab(AppPalette palette, bool isTl) {
    final autoCount = _status.autoInstallRuleCount > 0
        ? _status.autoInstallRuleCount
        : 141;
    final malCount = _status.malvertisingRuleCount > 0
        ? _status.malvertisingRuleCount
        : 219;
    final adsCount = _status.adsFullRuleCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 0. Phone Adware & Auto-Install Cleaner Card
        WebGuardAdwareCleanerCard(
          isTaglish: isTl,
          isDirectEdition: _status.isDirectEdition,
          hapticsEnabled: _haptics,
          onTap: _openAdwareCleaner,
        ),
        const SizedBox(height: 12),

        // 1. Shield Packs (Auto-Installer, Pop-Up Malvertising, Direct Full Ads, Gambling, Scam DGA)
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: AppRadius.borderLg,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PackSwitchRow(
                    iconName: 'download',
                    tone: GuardiaTone.danger,
                    title: 'OEM Auto-Installer & Bloat Shield',
                    subtitle: '$autoCount rules',
                    infoDetails: [
                      isTl
                          ? 'Hinaharang ang mga network endpoint ng Digital Turbine, AppCloud, Palm Store, Xiaomi MSA, HeyTap, at Vivo auto-installers.'
                          : 'Blocks network endpoints for Digital Turbine, ironSource AppCloud, Palm Store, Xiaomi MSA, HeyTap, and Vivo silent auto-installers.',
                      isTl
                          ? 'Hindi naaapektuhan ang OS updates, Play Store, at 110 opisyal na PH banks.'
                          : 'OS updates, Play Store downloads, and 110 official PH banks stay untouched.',
                    ],
                    isTaglish: isTl,
                    hapticsEnabled: _haptics,
                    value: _webSettings.blockAutoInstallPack,
                    onChanged: _toggleAutoInstallPack,
                  ),
                  Divider(height: 1, indent: 56, color: palette.line),
                  _PackSwitchRow(
                    iconName: 'alert-triangle',
                    tone: GuardiaTone.danger,
                    title: 'Pop-Up Adware & Malvertising Shield',
                    subtitle: '$malCount rules',
                    infoDetails: [
                      isTl
                          ? 'Hinaharang ang malisyosong pop-under networks, pekeng "virus detected" redirectors, push-notification spam, at browser cryptojackers.'
                          : 'Blocks malicious pop-under networks, fake-virus redirectors, push-notification spam, and silent browser cryptojackers.',
                    ],
                    isTaglish: isTl,
                    hapticsEnabled: _haptics,
                    value: _webSettings.blockMalvertisingPack,
                    onChanged: _toggleMalvertisingPack,
                  ),
                  if (_status.isDirectEdition) ...[
                    Divider(height: 1, indent: 56, color: palette.line),
                    _PackSwitchRow(
                      iconName: 'shield-ban',
                      tone: GuardiaTone.warning,
                      title: 'Full Website & In-App Ad Blocker',
                      subtitle: _status.onlineFilterListCount > 0
                          ? '${adsCount > 0 ? '$adsCount' : '28,136'} rules · ${_status.onlineFilterListCount} online ${_status.onlineFilterListCount == 1 ? 'list' : 'lists'}'
                          : '${adsCount > 0 ? '$adsCount' : '28,136'} rules · Direct',
                      infoDetails: [
                        isTl
                            ? 'Direct Edition: Hinaharang ang third-party website banners, pop-ups, in-app ad SDKs, at cross-app trackers sa buong phone.'
                            : 'Direct Edition: Blocks third-party website banners, pop-ups, in-app ad SDKs, and cross-app trackers system-wide.',
                        isTl
                            ? 'Ligtas ang opisyal na PH banks at e-wallets. I-enable ang Online Filterlists sa ibaba para sa updated na HaGeZi & AdGuard lists nang walang server.'
                            : 'Official PH banks & e-wallets stay exempt. Use Online Filterlists below to fetch fresh HaGeZi & AdGuard lists directly with zero server.',
                      ],
                      isTaglish: isTl,
                      hapticsEnabled: _haptics,
                      value: _webSettings.blockAdsTrackersPack,
                      onChanged: _toggleAdsTrackersPack,
                    ),
                  ],
                  Divider(height: 1, indent: 56, color: palette.line),
                  _PackSwitchRow(
                    iconName: 'shield-ban',
                    tone: GuardiaTone.danger,
                    title: 'Illegal Gambling & Scatter Pack',
                    subtitle:
                        '${kGamblingPresetDomains.length} sites + keywords',
                    infoDetails: [
                      isTl
                          ? 'Hinaharang ang mga kilalang online casino, JILI, scatter, slots, at e-sabong domains.'
                          : 'Blocks known illegal online casino, JILI, scatter, slots, and e-sabong domains.',
                    ],
                    isTaglish: isTl,
                    hapticsEnabled: _haptics,
                    value: _webSettings.blockGamblingPack,
                    onChanged: _toggleGamblingPack,
                  ),
                  Divider(height: 1, indent: 56, color: palette.line),
                  _PackSwitchRow(
                    iconName: 'shield-alert',
                    tone: GuardiaTone.warning,
                    title: 'Scam & Burner Domain Shield',
                    subtitle: isTl
                        ? 'Gibberish at spoof links'
                        : 'Gibberish & spoof links',
                    infoDetails: [
                      isTl
                          ? 'Hinaharang ang random burner domains (tulad ng h92hk2hek.com), pekeng PH bank/e-wallet spoofs, at high-abuse TLDs.'
                          : 'Blocks random DGA burner domains (like h92hk2hek.com), fake PH bank/e-wallet spoofs, and high-abuse TLDs.',
                    ],
                    isTaglish: isTl,
                    hapticsEnabled: _haptics,
                    value: _webSettings.blockScamDgaPack,
                    onChanged: _toggleScamDgaPack,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 1b. Zero-Server Online Filterlists Directory (Direct edition ONLY)
        if (_status.isDirectEdition) ...[
          WebGuardOnlineFilterListsCard(
            lists: _filterLists,
            isRefreshing: _isRefreshingLists,
            isTaglish: isTl,
            hapticsEnabled: _haptics,
            onRefreshAll: () => unawaited(_refreshFilterLists()),
            onToggleList: (list, enabled) =>
                unawaited(_toggleFilterList(list, enabled)),
            onAddCustomList: () => unawaited(_promptAddCustomFilterList()),
            onRemoveCustomList: (list) =>
                unawaited(_removeCustomFilterList(list)),
          ),
          const SizedBox(height: 12),
        ],

        // 2. Focus / Distraction Blocker (compact chip grid)
        SurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const TintedIconBadge(
                    iconName: 'zap',
                    size: 32,
                    iconSize: 15,
                    radius: 9,
                    tone: GuardiaTone.brand,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Focus Blocker',
                      style: AppTypography.label.copyWith(
                        fontSize: 14.5,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  GuardiaInfoIconButton(
                    title: 'Focus Blocker',
                    iconName: 'zap',
                    isTaglish: isTl,
                    hapticsEnabled: _haptics,
                    details: [
                      isTl
                          ? 'I-tap ang anumang app chip para i-block ito sa lahat ng browser at apps.'
                          : 'Tap any app chip to block its domains across all browsers & apps.',
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pack in kFocusSocialPacks.values)
                    _FocusSocialChip(
                      label: pack.displayName,
                      selected: _webSettings.focusSocialIds.contains(pack.id),
                      hapticsEnabled: _haptics,
                      onTap: () => _toggleFocusSocialPack(pack.id),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Anti-Impulse Focus Lock (compact 1-row card)
        SurfaceCard(
          padding: EdgeInsets.zero,
          borderColor: _webSettings.focusLockEnabled
              ? palette.riskHighBorder
              : null,
          child: ClipRRect(
            borderRadius: AppRadius.borderLg,
            child: Material(
              type: MaterialType.transparency,
              child: _PackSwitchRow(
                iconName: 'lock',
                tone: _webSettings.focusLockEnabled
                    ? GuardiaTone.danger
                    : GuardiaTone.neutral,
                title: 'Focus Lock (30s wait)',
                subtitle: isTl
                    ? 'Anti-impulse cooldown'
                    : 'Anti-impulse cooldown',
                infoDetails: [
                  isTl
                      ? 'Maghihintay ng 30 segundo bago mo mai-off ang Web Guard o makapag-unblock ng site.'
                      : 'Adds a 30-second countdown before turning off Web Guard or unblocking a site.',
                ],
                isTaglish: isTl,
                hapticsEnabled: _haptics,
                value: _webSettings.focusLockEnabled,
                onChanged: _toggleFocusLock,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogTab(AppPalette palette, bool isTl) {
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                isTl
                    ? 'Lokal sa phone mo lang'
                    : 'Stored privately on this device',
                style: AppTypography.meta.copyWith(
                  fontSize: 12.5,
                  color: palette.muted,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  GhostButton(
                    label: isTl ? 'I-refresh' : 'Refresh',
                    leadingIcon: 'refresh-cw',
                    minHeight: 36,
                    onPressed: () {
                      if (_haptics) HapticFeedback.selectionClick();
                      unawaited(_refreshNativeStatusAndLogs());
                    },
                  ),
                  if (_logs.isNotEmpty)
                    GhostButton(
                      label: isTl ? 'Burahin' : 'Clear Log',
                      leadingIcon: 'trash',
                      destructive: true,
                      minHeight: 36,
                      onPressed: _clearLogs,
                    ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: palette.line),
          ),
          if (_logs.isEmpty)
            GuardiaEmptyState(
              compact: true,
              iconName: 'shield-check',
              tone: GuardiaTone.success,
              title: isTl
                  ? 'Wala pang na-block na site'
                  : 'No blocked attempts yet',
              description: isTl
                  ? 'Kapag may hinarang na domain sa anumang browser o app, lilitaw ito rito.'
                  : 'Blocked domains from any browser or app appear privately here.',
            )
          else
            Container(
              decoration: BoxDecoration(
                color: palette.canvas,
                borderRadius: AppRadius.borderLg,
                border: Border.all(color: palette.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < _logs.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: palette.line),
                    _TerminalLogRow(
                      entry: _logs[i],
                      reasonMeta: _reasonChipMeta(_logs[i].reason),
                      relativeTime: _formatRelativeTime(_logs[i].timestamp),
                      isTaglish: isTl,
                      alreadyAllowed: _allowlist.any(
                        (a) => matchesBlockedDomain(_logs[i].domain, a),
                      ),
                      onAllowDomain: () => _allowDomainFromLog(_logs[i].domain),
                      onTap: () => unawaited(_showLogDetails(_logs[i])),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = _isTl;
    final isRunning = _status.isRunning;
    final hasRawSiteInput = _siteController.text.trim().isNotEmpty;
    final hasRawAllowInput = _allowlistController.text.trim().isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: palette.surface,
        systemNavigationBarIconBrightness: palette.isDark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Compact Matte Carbon Canopy Header
              GuardiaHeroCanopy(
                solidColor: const Color(0xFF141417),
                showRadarRings: false,
                bottomRadius: 24,
                includeSafeAreaTop: true,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Tooltip(
                              message: strings.back,
                              child: SpringButton(
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                haptic: _haptics,
                                borderRadius: AppRadius.borderPill,
                                semanticLabel: strings.back,
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: GuardiaHeroCanopy.glassFill,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: GuardiaHeroCanopy.glassBorder,
                                      width: 0.75,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const PixelIcon(
                                    'arrow-right',
                                    size: 18,
                                    color: GuardiaHeroCanopy.ink,
                                    flipX: true,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Web Guard',
                                    style: AppTypography.h1.copyWith(
                                      fontSize: 22,
                                      color: GuardiaHeroCanopy.ink,
                                    ),
                                  ),
                                  _CanopyStatusPill(
                                    active: isRunning,
                                    label: isRunning ? 'ACTIVE' : 'OFF',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: isTl
                                  ? 'Paano gumagana & DNS tip'
                                  : 'How it works & DNS tip',
                              child: SpringButton(
                                onPressed: _showHowItWorksSheet,
                                haptic: _haptics,
                                borderRadius: AppRadius.borderPill,
                                semanticLabel: isTl
                                    ? 'Paano gumagana & DNS tip'
                                    : 'How it works & DNS tip',
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: GuardiaHeroCanopy.glassFill,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: GuardiaHeroCanopy.glassBorder,
                                      width: 0.75,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const PixelIcon(
                                    'info',
                                    size: 18,
                                    color: GuardiaHeroCanopy.ink,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Master ON/OFF Control Panel inside canopy
                        _CanopyMasterToggleCard(
                          isRunning: isRunning,
                          isToggling: _isToggling,
                          isTaglish: isTl,
                          focusLockActive:
                              _webSettings.focusLockEnabled && isRunning,
                          onToggle: _toggleWebGuard,
                        ),
                        const SizedBox(height: 10),

                        // Compact 3-stat strip inside canopy
                        _CanopyStatStrip(
                          blockedCount: _status.blockedCount,
                          mySitesCount: _customRules.length,
                          shieldPacksCount: _enabledShieldPackCount,
                          isTaglish: isTl,
                        ),
                        if (isRunning) ...[
                          const SizedBox(height: 10),
                          WebGuardQuickControlsBar(
                            status: _status,
                            isTaglish: isTl,
                            isTestingDns: _isTestingDns,
                            hapticsEnabled: _haptics,
                            onPauseMinutes: _pauseForMinutes,
                            onResumeNow: _resumeNow,
                            onRunDnsSelfTest: _runDnsSelfTest,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // 2. Clean 3-Tab Segmented Switcher + Focused Active Panel
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_dnsSelfTestResult != null) ...[
                          WebGuardDnsSelfTestBanner(
                            result: _dnsSelfTestResult!,
                            isTaglish: isTl,
                            onOpenNetworkSettings: () => widget.androidBridge
                                .openAndroidSettingsTarget('private_dns'),
                            onDismiss: () =>
                                setState(() => _dnsSelfTestResult = null),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _WebGuardSegmentBar(
                          selectedIndex: _selectedTab,
                          blockedCount: _customRules.length,
                          packsCount: _enabledShieldPackCount,
                          logCount: _logs.length,
                          isTaglish: isTl,
                          hapticsEnabled: _haptics,
                          onSelect: (idx) {
                            setState(() => _selectedTab = idx);
                            if (idx == 2) {
                              unawaited(_refreshNativeStatusAndLogs());
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        StaggeredBlurReveal(
                          index: 0,
                          child: switch (_selectedTab) {
                            0 => _buildBlockedTab(
                              palette,
                              isTl,
                              isRunning,
                              hasRawSiteInput,
                              hasRawAllowInput,
                            ),
                            1 => _buildPacksTab(palette, isTl),
                            _ => _buildLogTab(palette, isTl),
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
      ),
    );
  }
}

class _WebGuardSegmentBar extends StatelessWidget {
  const _WebGuardSegmentBar({
    required this.selectedIndex,
    required this.blockedCount,
    required this.packsCount,
    required this.logCount,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onSelect,
  });

  final int selectedIndex;
  final int blockedCount;
  final int packsCount;
  final int logCount;
  final bool isTaglish;
  final bool hapticsEnabled;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final items = <({String label, int count})>[
      (label: isTaglish ? 'Sites' : 'Blocked', count: blockedCount),
      (label: 'Packs', count: packsCount),
      (label: 'Log', count: logCount),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadius.borderLg,
        border: Border.all(color: palette.line, width: 1),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: SpringButton(
                onPressed: () {
                  if (hapticsEnabled) HapticFeedback.selectionClick();
                  onSelect(i);
                },
                haptic: false,
                borderRadius: AppRadius.borderMd,
                semanticLabel: '${items[i].label} (${items[i].count})',
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppDurations.selection,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: selectedIndex == i
                        ? palette.ink
                        : Colors.transparent,
                    borderRadius: AppRadius.borderMd,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: selectedIndex == i
                                ? palette.ctaInk
                                : palette.muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: selectedIndex == i
                              ? palette.ctaInk.withValues(alpha: 0.16)
                              : palette.tint,
                          borderRadius: AppRadius.borderPill,
                        ),
                        child: Text(
                          '${items[i].count}',
                          style: AppTypography.monoSmall.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selectedIndex == i
                                ? palette.ctaInk
                                : palette.muted,
                          ),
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

class _HelpTipItem extends StatelessWidget {
  const _HelpTipItem({
    required this.iconName,
    required this.tone,
    required this.title,
    required this.body,
  });

  final String iconName;
  final GuardiaTone tone;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.canvas,
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: palette.line, width: 0.85),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TintedIconBadge(
            iconName: iconName,
            size: 32,
            iconSize: 15,
            radius: 9,
            tone: tone,
          ),
          const SizedBox(width: 11),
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
                const SizedBox(height: 4),
                Text(
                  body,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    height: 1.45,
                    color: palette.inkSoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CanopyStatusPill extends StatelessWidget {
  const _CanopyStatusPill({required this.active, required this.label});

  final bool active;
  final String label;

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? const Color(0xFF0F8A5F).withValues(alpha: 0.24)
        : GuardiaHeroCanopy.glassFill;
    final border = active
        ? const Color(0xFF34D399).withValues(alpha: 0.55)
        : GuardiaHeroCanopy.glassBorder;
    final dotColor = active
        ? const Color(0xFF34D399)
        : GuardiaHeroCanopy.inkMuted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.borderPill,
        border: Border.all(color: border, width: 0.85),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.5,
            height: 6.5,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.monoSmall.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: GuardiaHeroCanopy.ink,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class _CanopyMasterToggleCard extends StatelessWidget {
  const _CanopyMasterToggleCard({
    required this.isRunning,
    required this.isToggling,
    required this.isTaglish,
    required this.focusLockActive,
    required this.onToggle,
  });

  final bool isRunning;
  final bool isToggling;
  final bool isTaglish;
  final bool focusLockActive;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final accent = isRunning
        ? const Color(0xFF34D399)
        : const Color(0xFFD91E2A);
    final title = isRunning
        ? (isTaglish ? 'Aktibo ang Web Guard' : 'Web Guard is active')
        : (isTaglish ? 'Naka-off ang Web Guard' : 'Web Guard is off');
    final subtitle = isRunning
        ? (focusLockActive
              ? (isTaglish ? 'Focus Lock aktibo' : 'Focus Lock on')
              : (isTaglish
                    ? 'Lokal na DNS · Walang VPN'
                    : 'Local DNS · No remote VPN'))
        : (isTaglish ? 'I-tap para i-on' : 'Tap to turn on');

    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: AppRadius.borderLg,
      child: InkWell(
        onTap: isToggling ? null : () => onToggle(!isRunning),
        borderRadius: AppRadius.borderLg,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: AppRadius.borderLg,
            border: Border.all(
              color: isRunning
                  ? const Color(0xFF34D399).withValues(alpha: 0.45)
                  : GuardiaHeroCanopy.glassBorder,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.42),
                    width: 0.85,
                  ),
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  isRunning ? 'shield-check' : 'globe',
                  size: 20,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.label.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: GuardiaHeroCanopy.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        color: GuardiaHeroCanopy.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isToggling)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              else
                Semantics(
                  toggled: isRunning,
                  label: isTaglish
                      ? 'I-toggle ang Web Guard'
                      : 'Toggle Web Guard',
                  child: ExcludeSemantics(
                    child: Switch.adaptive(
                      value: isRunning,
                      activeThumbColor: Colors.white,
                      activeTrackColor: const Color(0xFF0F8A5F),
                      onChanged: onToggle,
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

class _CanopyStatStrip extends StatelessWidget {
  const _CanopyStatStrip({
    required this.blockedCount,
    required this.mySitesCount,
    required this.shieldPacksCount,
    required this.isTaglish,
  });

  final int blockedCount;
  final int mySitesCount;
  final int shieldPacksCount;
  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final items = <({String label, int value})>[
      (label: isTaglish ? 'Na-block' : 'Blocked', value: blockedCount),
      (label: isTaglish ? 'Mga Site Ko' : 'My Sites', value: mySitesCount),
      (label: 'Shield Packs', value: shieldPacksCount),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: GuardiaHeroCanopy.glassBorder, width: 0.75),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackVertical = textScale >= 1.45 || constraints.maxWidth < 270;
          if (stackVertical) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          items[i].label,
                          style: AppTypography.meta.copyWith(
                            fontSize: 12,
                            color: GuardiaHeroCanopy.inkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${items[i].value}',
                        style: AppTypography.mono.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: GuardiaHeroCanopy.ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            );
          }

          return IntrinsicHeight(
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          items[i].label.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.eyebrow.copyWith(
                            fontSize: 10,
                            color: GuardiaHeroCanopy.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${items[i].value}',
                          style: AppTypography.monoScore.copyWith(
                            fontSize: 18,
                            color: GuardiaHeroCanopy.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CustomRuleRow extends StatelessWidget {
  const _CustomRuleRow({
    required this.rule,
    required this.isTaglish,
    required this.locked,
    required this.onTap,
    required this.onRemove,
  });

  final WebGuardRule rule;
  final bool isTaglish;
  final bool locked;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final sub = rule.label.isNotEmpty
        ? '${rule.label} · ${isTaglish ? 'at subdomains' : '& subdomains'}'
        : (isTaglish
              ? 'Saklaw ang lahat ng subdomain'
              : 'Domain & all subdomains');

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.borderMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            const TintedIconBadge(
              iconName: 'shield-ban',
              size: 34,
              iconSize: 16,
              radius: 10,
              tone: GuardiaTone.danger,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rule.domain,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: locked
                  ? (isTaglish
                        ? 'Alisin (Focus Lock: 30s wait)'
                        : 'Remove (Focus Lock: 30s wait)')
                  : (isTaglish ? 'Alisin' : 'Remove'),
              onPressed: onRemove,
              icon: PixelIcon(
                locked ? 'lock' : 'trash',
                size: 17,
                color: palette.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line in the Web Guard terminal log — `HH:mm:ss BLOCK domain …`.
class _TerminalLogRow extends StatelessWidget {
  const _TerminalLogRow({
    required this.entry,
    required this.reasonMeta,
    required this.relativeTime,
    required this.isTaglish,
    required this.alreadyAllowed,
    required this.onAllowDomain,
    required this.onTap,
  });

  final WebGuardLogEntry entry;
  final ({String label, GuardiaTone tone}) reasonMeta;
  final String relativeTime;
  final bool isTaglish;
  final bool alreadyAllowed;
  final VoidCallback onAllowDomain;
  final VoidCallback onTap;

  static String _clock(DateTime ts) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(ts.hour)}:${two(ts.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final statusColor = switch (reasonMeta.tone) {
      GuardiaTone.danger => palette.riskHigh,
      GuardiaTone.warning => palette.riskMedium,
      GuardiaTone.brand => palette.brand,
      _ => palette.muted,
    };

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.borderMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          children: [
            Text(
              '[${_clock(entry.timestamp)}]',
              style: AppTypography.monoSmall.copyWith(
                fontSize: 9.5,
                color: palette.muted,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'BLOCK',
              style: AppTypography.monoSmall.copyWith(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: statusColor,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: entry.domain,
                      style: AppTypography.mono.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                    TextSpan(
                      text: '  · ${reasonMeta.label} · $relativeTime',
                      style: AppTypography.monoSmall.copyWith(
                        fontSize: 9,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            if (alreadyAllowed)
              Text(
                isTaglish ? 'pinapayagan' : 'allowed',
                style: AppTypography.monoSmall.copyWith(
                  fontSize: 9,
                  color: palette.riskLow,
                ),
              )
            else
              InkWell(
                onTap: onAllowDomain,
                borderRadius: AppRadius.borderPill,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.borderPill,
                    border: Border.all(color: palette.riskLow, width: 0.9),
                  ),
                  child: Text(
                    isTaglish ? 'Payagan' : 'Allow',
                    style: AppTypography.monoSmall.copyWith(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: palette.riskLow,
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

/// Small icon + label + value row used in the blocked-site details sheet.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.iconName,
    required this.label,
    required this.value,
  });

  final String iconName;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          PixelIcon(iconName, size: 15, color: palette.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTypography.body.copyWith(
                fontSize: 13,
                color: palette.muted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.body.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PackSwitchRow extends StatelessWidget {
  const _PackSwitchRow({
    required this.iconName,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.infoDetails = const <String>[],
    this.isTaglish = false,
    this.hapticsEnabled = true,
  });

  final String iconName;
  final GuardiaTone tone;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final List<String> infoDetails;
  final bool isTaglish;
  final bool hapticsEnabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      toggled: value,
      label: '$title. $subtitle',
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
          child: Row(
            children: [
              TintedIconBadge(
                iconName: iconName,
                size: 32,
                iconSize: 15,
                radius: 9,
                tone: value ? tone : GuardiaTone.neutral,
              ),
              const SizedBox(width: 11),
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
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (infoDetails.isNotEmpty)
                GuardiaInfoIconButton(
                  title: title,
                  details: infoDetails,
                  iconName: iconName,
                  tone: tone,
                  isTaglish: isTaglish,
                  hapticsEnabled: hapticsEnabled,
                ),
              const SizedBox(width: 2),
              ExcludeSemantics(
                child: Switch.adaptive(value: value, onChanged: onChanged),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusSocialChip extends StatelessWidget {
  const _FocusSocialChip({
    required this.label,
    required this.selected,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final bg = selected ? palette.riskHighTint : palette.canvas;
    final border = selected ? palette.riskHighBorder : palette.line;
    final fg = selected ? palette.riskHigh : palette.inkSoft;

    return Semantics(
      button: true,
      selected: selected,
      label: selected ? '$label blocked' : 'Block $label',
      child: SpringButton(
        onPressed: onTap,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : AppDurations.selection,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadius.borderPill,
            border: Border.all(
              color: border,
              width: selected ? 1.25 : palette.cardBorderWidth,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelIcon(selected ? 'shield-ban' : 'globe', size: 14, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.label.copyWith(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? palette.riskHigh : palette.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Prominent VPN Privacy Disclosure required before activating Android's
/// local `VpnService` DNS filter (Google Play VpnService policy).
Future<bool> _showVpnDisclosureDialog({
  required BuildContext context,
  required bool isTaglish,
}) async {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isTaglish ? 'Hindi muna' : 'Not now',
    barrierColor: const Color(0x590F1512),
    transitionDuration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 160),
    pageBuilder: (dialogContext, _, _) {
      final palette = dialogContext.palette;
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Material(
                color: palette.surface,
                borderRadius: AppRadius.borderXl,
                elevation: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: AppRadius.borderXl,
                    border: Border.all(
                      color: palette.line,
                      width: palette.cardBorderWidth,
                    ),
                    boxShadow: palette.floatingShadows,
                  ),
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const TintedIconBadge(
                                    iconName: 'lock',
                                    size: 44,
                                    iconSize: 21,
                                    tone: GuardiaTone.brand,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isTaglish
                                              ? 'PAHAYAG SA LOCAL VPN'
                                              : 'LOCAL VPN DISCLOSURE',
                                          style: AppTypography.eyebrow.copyWith(
                                            color: palette.isDark
                                                ? palette.brandLight
                                                : palette.brandDark,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isTaglish
                                              ? 'Bago i-on ang Web Guard'
                                              : 'Before enabling Web Guard',
                                          style: AppTypography.h2.copyWith(
                                            color: palette.ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: palette.canvas,
                                  borderRadius: AppRadius.borderMd,
                                  border: Border.all(
                                    color: palette.line,
                                    width: palette.cardBorderWidth,
                                  ),
                                ),
                                child: Text(
                                  isTaglish
                                      ? 'Gumagawa ang Guardia Web Guard ng lokal na on-device VPN tunnel para lamang i-filter ang DNS lookups ng mga website na naka-block. Walang traffic na dumadaan sa kahit anong panlabas na VPN server, walang browsing history na lumalabas sa phone mo, at puwede mo itong ihinto anumang oras sa Web Guard o sa notification bar.'
                                      : 'Guardia Web Guard creates a local on-device VPN tunnel strictly to filter DNS lookups for websites you block. Zero traffic is routed to any external VPN server, zero browsing history leaves your phone, and you can stop it anytime from Web Guard or the notification bar.',
                                  style: AppTypography.bodySoft.copyWith(
                                    fontSize: 14.5,
                                    height: 1.5,
                                    color: palette.inkSoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1, color: palette.line),
                      ),
                      PrimaryButton(
                        label: isTaglish ? 'Magpatuloy' : 'Continue',
                        leadingIcon: 'shield-check',
                        minHeight: 50,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                      ),
                      const SizedBox(height: 8),
                      SecondaryButton(
                        label: isTaglish ? 'Hindi muna' : 'Not now',
                        minHeight: 46,
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      if (disableAnimations) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 8 * curved.value,
          sigmaY: 8 * curved.value,
        ),
        child: FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// 30-second Anti-Impulse Focus Lock countdown modal.
/// Cleanly cancels its periodic timer in `dispose()` to guarantee zero timer leaks.
Future<bool> _showFocusLockDialog({
  required BuildContext context,
  required bool isTaglish,
  required String actionDescription,
  required int durationSeconds,
}) async {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isTaglish ? 'Panatilihing Naka-block' : 'Keep Blocked',
    barrierColor: const Color(0x590F1512),
    transitionDuration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 160),
    pageBuilder: (dialogContext, _, _) {
      return _FocusLockCooldownDialog(
        isTaglish: isTaglish,
        actionDescription: actionDescription,
        totalSeconds: durationSeconds < 1 ? 1 : durationSeconds,
      );
    },
    transitionBuilder: (context, animation, _, child) {
      if (disableAnimations) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result ?? false;
}

class _FocusLockCooldownDialog extends StatefulWidget {
  const _FocusLockCooldownDialog({
    required this.isTaglish,
    required this.actionDescription,
    required this.totalSeconds,
  });

  final bool isTaglish;
  final String actionDescription;
  final int totalSeconds;

  @override
  State<_FocusLockCooldownDialog> createState() =>
      _FocusLockCooldownDialogState();
}

class _FocusLockCooldownDialogState extends State<_FocusLockCooldownDialog> {
  Timer? _timer;
  late int _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.totalSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remaining <= 1) {
        timer.cancel();
        setState(() => _remaining = 0);
      } else {
        setState(() => _remaining -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTl = widget.isTaglish;
    final progress = widget.totalSeconds > 0
        ? ((widget.totalSeconds - _remaining) / widget.totalSeconds).clamp(
            0.0,
            1.0,
          )
        : 1.0;
    final canConfirm = _remaining <= 0;
    final formattedTime = '00:${_remaining.toString().padLeft(2, '0')}';

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: palette.surface,
              borderRadius: AppRadius.borderXl,
              elevation: 0,
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: AppRadius.borderXl,
                  border: Border.all(
                    color: palette.line,
                    width: palette.cardBorderWidth,
                  ),
                  boxShadow: palette.floatingShadows,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: TintedIconBadge(
                        iconName: 'lock',
                        size: 54,
                        iconSize: 24,
                        circular: true,
                        tone: canConfirm
                            ? GuardiaTone.warning
                            : GuardiaTone.danger,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isTl ? 'Huminga muna nang malalim' : 'Focus Lock',
                      textAlign: TextAlign.center,
                      style: AppTypography.h2.copyWith(color: palette.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      canConfirm
                          ? (isTl
                                ? 'Tapos na ang paghihintay. Sigurado ka bang gusto mong magpatuloy?'
                                : 'Cooldown complete. Are you sure you want to unblock?')
                          : (isTl
                                ? 'Huminga muna — maghintay ng ${_remaining}s bago kumpirmahin ang pag-unblock.'
                                : 'Take a breath — wait ${_remaining}s to confirm unblocking.'),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMuted.copyWith(
                        fontSize: 14.5,
                        color: palette.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.canvas,
                        borderRadius: AppRadius.borderMd,
                        border: Border.all(
                          color: palette.line,
                          width: palette.cardBorderWidth,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            widget.actionDescription,
                            textAlign: TextAlign.center,
                            style: AppTypography.label.copyWith(
                              fontSize: 13.5,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            formattedTime,
                            style: AppTypography.monoScore.copyWith(
                              fontSize: 26,
                              color: canConfirm
                                  ? palette.riskLow
                                  : palette.riskHigh,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: AppRadius.borderPill,
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 7,
                              backgroundColor: palette.tintStrong,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                canConfirm ? palette.riskLow : palette.riskHigh,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    PrimaryButton(
                      label: isTl ? 'Panatilihing Naka-block' : 'Keep Blocked',
                      leadingIcon: 'shield-check',
                      minHeight: 50,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: canConfirm
                          ? (isTl ? 'Kumpirmahin' : 'Confirm')
                          : (isTl
                                ? 'Kumpirmahin (${_remaining}s)'
                                : 'Confirm (${_remaining}s)'),
                      foregroundColor: canConfirm
                          ? palette.riskHigh
                          : palette.disabledInk,
                      borderColor: canConfirm
                          ? palette.riskHighBorder
                          : palette.line,
                      minHeight: 48,
                      onPressed: canConfirm
                          ? () => Navigator.of(context).pop(true)
                          : null,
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
