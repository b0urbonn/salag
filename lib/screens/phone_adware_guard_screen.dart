import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/oem_ad_kill_guides.dart';
import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../core/models/web_guard_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/info_tip_button.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

/// Guardia **Phone Adware & Auto-Install Cleaner** — minimal, scannable layout
/// with all technical explanations tucked cleanly behind `i` info sheets.
class PhoneAdwareGuardScreen extends StatefulWidget {
  const PhoneAdwareGuardScreen({
    super.key,
    required this.settings,
    required this.androidBridge,
    this.onOpenWebGuard,
  });

  final AppSettings settings;
  final AndroidBridge androidBridge;
  final VoidCallback? onOpenWebGuard;

  @override
  State<PhoneAdwareGuardScreen> createState() => _PhoneAdwareGuardScreenState();
}

class _PhoneAdwareGuardScreenState extends State<PhoneAdwareGuardScreen>
    with WidgetsBindingObserver {
  OemAdwareScanResult _scan = const OemAdwareScanResult();
  bool _scanning = true;
  String _selectedBrandFamily = 'generic';
  bool _adbExpanded = false;

  bool get _isTl => widget.settings.language == AppLanguage.taglish;
  bool get _haptics => widget.settings.hapticsEnabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_runScan());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_runScan(silent: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _runScan({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _scanning = true);
    }
    final result = await widget.androidBridge.scanOemAdwarePackages();
    if (!mounted) return;
    setState(() {
      _scan = result;
      _scanning = false;
      if (_selectedBrandFamily == 'generic' || !silent) {
        _selectedBrandFamily = result.brandFamily;
      }
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    showGuardiaSnackBar(context, SnackBar(content: Text(message)));
  }

  Future<void> _openSettings(String target, {String? packageName}) async {
    if (_haptics) HapticFeedback.selectionClick();
    final opened = await widget.androidBridge.openAndroidSettingsTarget(
      target,
      packageName: packageName,
    );
    if (!opened && mounted) {
      _showSnack(
        _isTl
            ? 'Hindi mabuksan nang direkta sa device mo.'
            : 'Could not open this Android setting directly.',
      );
    }
  }

  Future<void> _uninstallApp(DetectedAdwareApp app) async {
    if (_haptics) HapticFeedback.mediumImpact();
    await widget.androidBridge.requestUninstallPackage(app.packageName);
  }

  Future<void> _copyAdbCommands(OemAdKillGuide guide) async {
    if (guide.adbCommands.isEmpty) return;
    if (_haptics) HapticFeedback.lightImpact();
    await Clipboard.setData(ClipboardData(text: guide.adbCommands.join('\n')));
    _showSnack(
      _isTl
          ? 'Nakopya ang ${guide.adbCommands.length} ADB commands.'
          : 'Copied ${guide.adbCommands.length} ADB commands.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(widget.settings.language);
    final isTl = _isTl;
    final guides = orderedOemGuidesForBrand(_scan.brandFamily);
    final activeGuide = guides.firstWhere(
      (g) => g.brandFamily == _selectedBrandFamily,
      orElse: () => guides.first,
    );

    final ghostApps = _scan.detectedApps
        .where((a) => a.isGhostAdware)
        .toList(growable: false);
    final oemApps = _scan.detectedApps
        .where((a) => !a.isGhostAdware)
        .toList(growable: false);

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
            bottom: MediaQuery.paddingOf(context).bottom + 28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Compact Matte Carbon Header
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
                              child: Text(
                                isTl
                                    ? 'Adware at Auto-Install Guard'
                                    : 'Adware & Auto-Install Guard',
                                style: AppTypography.h1.copyWith(
                                  fontSize: 19.5,
                                  color: GuardiaHeroCanopy.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Tooltip(
                              message: isTl ? 'Paano gumagana' : 'How it works',
                              child: SpringButton(
                                onPressed: () => showGuardiaInfoSheet(
                                  context: context,
                                  title: isTl
                                      ? 'Adware at Auto-Install Guard'
                                      : 'Adware & Auto-Install Guard',
                                  iconName: 'shield-search',
                                  tone: GuardiaTone.warning,
                                  isTaglish: isTl,
                                  details: isTl
                                      ? [
                                          'Sinusuri nito nang 100% lokal ang mga kilalang OEM auto-installers (Digital Turbine, AppCloud, Palm Store, Xiaomi MSA, HeyTap, Vivo) at nakatagong pop-up adware APKs (sa Direct Edition).',
                                          'Gamitin ang 3-Step Audit sa ibaba para patayin ang full-screen pop-up permissions, unknown app installs, at browser notification spam.',
                                        ]
                                      : [
                                          'Locally inspects known OEM auto-installers (Digital Turbine, AppCloud, Palm Store, Xiaomi MSA, HeyTap, Vivo) and hidden pop-up adware APKs on Direct Edition.',
                                          'Use the 3-Step Audit below to revoke full-screen pop-up permissions, unknown APK installs, and browser notification spam.',
                                        ],
                                ),
                                haptic: _haptics,
                                borderRadius: AppRadius.borderPill,
                                child: Container(
                                  width: 38,
                                  height: 38,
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
                                    size: 17,
                                    color: GuardiaHeroCanopy.ink,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Tooltip(
                              message: isTl ? 'Suriin ulit' : 'Re-scan',
                              child: SpringButton(
                                onPressed: _scanning ? null : () => _runScan(),
                                haptic: _haptics,
                                borderRadius: AppRadius.borderPill,
                                semanticLabel: isTl ? 'Suriin ulit' : 'Re-scan',
                                child: Container(
                                  width: 38,
                                  height: 38,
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
                                    'refresh-cw',
                                    size: 16,
                                    color: GuardiaHeroCanopy.ink,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _ScanSummaryStrip(
                          scanning: _scanning,
                          activeFound: _scan.activeThreatCount,
                          ghostCount: _scan.ghostAdwareCount,
                          browserCount: _scan.installedBrowsers.length,
                          isTaglish: isTl,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 2. Clean Minimal Sections
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // A. Hidden Ghost Adware APKs (Direct Edition only)
                        if (ghostApps.isNotEmpty) ...[
                          StaggeredBlurReveal(
                            index: 0,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                EditorialSectionHeader(
                                  title: isTl
                                      ? 'Nakatagong Adware'
                                      : 'Hidden Adware APKs',
                                  count: ghostApps.length,
                                ),
                                const SizedBox(height: 8),
                                SurfaceCard(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  borderColor: palette.riskHighBorder,
                                  child: Column(
                                    children: [
                                      for (
                                        var i = 0;
                                        i < ghostApps.length;
                                        i++
                                      ) ...[
                                        if (i > 0)
                                          Divider(
                                            height: 1,
                                            color: palette.line,
                                          ),
                                        _DetectedAppRow(
                                          app: ghostApps[i],
                                          isTaglish: isTl,
                                          hapticsEnabled: _haptics,
                                          onOpenAppInfo: () => _openSettings(
                                            'app_info',
                                            packageName:
                                                ghostApps[i].packageName,
                                          ),
                                          onUninstall: () =>
                                              _uninstallApp(ghostApps[i]),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // B. Detected OEM Auto-Installers & System Ad Engines
                        StaggeredBlurReveal(
                          index: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              EditorialSectionHeader(
                                title: isTl
                                    ? 'OEM Auto-Installers'
                                    : 'OEM Auto-Installers',
                                count: oemApps.length,
                              ),
                              const SizedBox(height: 8),
                              SurfaceCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                child: _scanning
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 18,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: palette.ink,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              isTl
                                                  ? 'Sinusuri...'
                                                  : 'Scanning...',
                                              style: AppTypography.meta
                                                  .copyWith(
                                                    color: palette.muted,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : oemApps.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        child: Row(
                                          children: [
                                            const TintedIconBadge(
                                              iconName: 'shield-check',
                                              size: 32,
                                              iconSize: 16,
                                              radius: 9,
                                              tone: GuardiaTone.success,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                isTl
                                                    ? 'Walang nakitang OEM auto-installer'
                                                    : 'No known OEM auto-installers found',
                                                style: AppTypography.label
                                                    .copyWith(
                                                      fontSize: 13.5,
                                                      color: palette.ink,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : Column(
                                        children: [
                                          for (
                                            var i = 0;
                                            i < oemApps.length;
                                            i++
                                          ) ...[
                                            if (i > 0)
                                              Divider(
                                                height: 1,
                                                color: palette.line,
                                              ),
                                            _DetectedAppRow(
                                              app: oemApps[i],
                                              isTaglish: isTl,
                                              hapticsEnabled: _haptics,
                                              onOpenAppInfo: () =>
                                                  _openSettings(
                                                    'app_info',
                                                    packageName:
                                                        oemApps[i].packageName,
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // C. 3-Step Quick Audit (Minimal rows + `i` info buttons)
                        StaggeredBlurReveal(
                          index: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              EditorialSectionHeader(
                                title: isTl
                                    ? '3-Step Quick Audit'
                                    : '3-Step Quick Audit',
                              ),
                              const SizedBox(height: 8),
                              SurfaceCard(
                                padding: EdgeInsets.zero,
                                child: ClipRRect(
                                  borderRadius: AppRadius.borderLg,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _AuditShortcutRow(
                                        iconName: 'layers',
                                        tone: GuardiaTone.danger,
                                        title: '1. Display over other apps',
                                        subtitle: isTl
                                            ? 'Pop-up ad apps'
                                            : 'Full-screen pop-up apps',
                                        infoDetails: isTl
                                            ? const [
                                                'I-off ang hindi kilalang "Cleaner", "Booster", "Flashlight", o blank-icon apps na nagpapalabas ng full-screen ads sa buong phone.',
                                              ]
                                            : const [
                                                'Turn OFF unfamiliar "Cleaner", "Booster", "Flashlight", PDF, or blank-icon apps that pop full-screen ads over your screen.',
                                              ],
                                        isTaglish: isTl,
                                        hapticsEnabled: _haptics,
                                        onTap: () => _openSettings('overlay'),
                                      ),
                                      Divider(
                                        height: 1,
                                        indent: 58,
                                        color: palette.line,
                                      ),
                                      _AuditShortcutRow(
                                        iconName: 'download',
                                        tone: GuardiaTone.warning,
                                        title: '2. Install unknown apps',
                                        subtitle: isTl
                                            ? 'Auto-APK installs'
                                            : 'Block silent APK drops',
                                        infoDetails: isTl
                                            ? const [
                                                'I-off ang "Allow from this source" para sa Chrome, Facebook, Messenger, at File Manager para walang kusang APK install mula sa scam links.',
                                              ]
                                            : const [
                                                'Turn OFF "Allow from this source" for Chrome, Facebook, Messenger, and File Managers so websites cannot auto-drop APKs.',
                                              ],
                                        isTaglish: isTl,
                                        hapticsEnabled: _haptics,
                                        onTap: () =>
                                            _openSettings('unknown_sources'),
                                      ),
                                      Divider(
                                        height: 1,
                                        indent: 58,
                                        color: palette.line,
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const TintedIconBadge(
                                                  iconName: 'globe',
                                                  size: 32,
                                                  iconSize: 15,
                                                  radius: 9,
                                                  tone: GuardiaTone.brand,
                                                ),
                                                const SizedBox(width: 11),
                                                Expanded(
                                                  child: Text(
                                                    isTl
                                                        ? '3. Browser Notification Spam'
                                                        : '3. Browser Notification Spam',
                                                    style: AppTypography.label
                                                        .copyWith(
                                                          fontSize: 14,
                                                          color: palette.ink,
                                                        ),
                                                  ),
                                                ),
                                                GuardiaInfoIconButton(
                                                  title: isTl
                                                      ? 'Browser Notification Spam'
                                                      : 'Browser Notification Spam',
                                                  details: isTl
                                                      ? const [
                                                          'I-tap ang browser sa ibaba para patayin ang mga pekeng "Virus detected!" o "GCash prize!" site notifications.',
                                                        ]
                                                      : const [
                                                          'Tap your browser below to silence fake "Virus detected!" or "You won a prize!" spam site notifications.',
                                                        ],
                                                  iconName: 'globe',
                                                  isTaglish: isTl,
                                                  hapticsEnabled: _haptics,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                for (final browser
                                                    in _scan.installedBrowsers)
                                                  SpringButton(
                                                    onPressed: () =>
                                                        _openSettings(
                                                          'app_notifications',
                                                          packageName: browser
                                                              .packageName,
                                                        ),
                                                    haptic: _haptics,
                                                    borderRadius:
                                                        AppRadius.borderPill,
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 12,
                                                            vertical: 7,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: palette.canvas,
                                                        borderRadius: AppRadius
                                                            .borderPill,
                                                        border: Border.all(
                                                          color: palette.line,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        browser.displayName,
                                                        style: AppTypography
                                                            .label
                                                            .copyWith(
                                                              fontSize: 12.5,
                                                              color:
                                                                  palette.ink,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                if (_scan
                                                    .installedBrowsers
                                                    .isEmpty)
                                                  SecondaryButton(
                                                    label: 'Chrome',
                                                    minHeight: 38,
                                                    onPressed: () => _openSettings(
                                                      'app_notifications',
                                                      packageName:
                                                          'com.android.chrome',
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
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // D. Compact Brand Guide (Tap any step or `i` for full instructions!)
                        StaggeredBlurReveal(
                          index: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              EditorialSectionHeader(
                                title: isTl ? 'Gabay sa Brand' : 'Brand Guide',
                              ),
                              const SizedBox(height: 8),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final g in guides) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: SpringButton(
                                          onPressed: () {
                                            if (_haptics) {
                                              HapticFeedback.selectionClick();
                                            }
                                            setState(() {
                                              _selectedBrandFamily =
                                                  g.brandFamily;
                                              _adbExpanded = false;
                                            });
                                          },
                                          haptic: false,
                                          borderRadius: AppRadius.borderPill,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  _selectedBrandFamily ==
                                                      g.brandFamily
                                                  ? palette.ink
                                                  : palette.surface,
                                              borderRadius:
                                                  AppRadius.borderPill,
                                              border: Border.all(
                                                color:
                                                    _selectedBrandFamily ==
                                                        g.brandFamily
                                                    ? palette.ink
                                                    : palette.line,
                                              ),
                                            ),
                                            child: Text(
                                              g.brandLabel,
                                              style: AppTypography.label
                                                  .copyWith(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        _selectedBrandFamily ==
                                                            g.brandFamily
                                                        ? palette.ctaInk
                                                        : palette.inkSoft,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              SurfaceCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (
                                      var i = 0;
                                      i < activeGuide.steps.length;
                                      i++
                                    ) ...[
                                      if (i > 0)
                                        Divider(height: 1, color: palette.line),
                                      InkWell(
                                        onTap: () => showGuardiaInfoSheet(
                                          context: context,
                                          title: activeGuide.steps[i].title(
                                            isTl,
                                          ),
                                          details: [
                                            activeGuide.steps[i].detail(isTl),
                                          ],
                                          iconName: 'settings',
                                          isTaglish: isTl,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 11,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${i + 1}. ${activeGuide.steps[i].title(isTl)}',
                                                  style: AppTypography.label
                                                      .copyWith(
                                                        fontSize: 13.5,
                                                        color: palette.ink,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              PixelIcon(
                                                'info',
                                                size: 15,
                                                color: palette.muted,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (activeGuide.adbCommands.isNotEmpty) ...[
                                      Divider(height: 1, color: palette.line),
                                      InkWell(
                                        onTap: () => setState(
                                          () => _adbExpanded = !_adbExpanded,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          child: Row(
                                            children: [
                                              PixelIcon(
                                                'cpu',
                                                size: 14,
                                                color: palette.muted,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'ADB Debloat (No Root)',
                                                  style: AppTypography.meta
                                                      .copyWith(
                                                        fontSize: 12.5,
                                                        color: palette.muted,
                                                      ),
                                                ),
                                              ),
                                              PixelIcon(
                                                'chevron-down',
                                                size: 15,
                                                color: palette.muted,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (_adbExpanded) ...[
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: palette.canvas,
                                            borderRadius: AppRadius.borderMd,
                                            border: Border.all(
                                              color: palette.lineStrong,
                                            ),
                                          ),
                                          child: SelectableText(
                                            activeGuide.adbCommands.join('\n'),
                                            style: AppTypography.monoSmall
                                                .copyWith(
                                                  fontSize: 11.5,
                                                  height: 1.45,
                                                  color: palette.ink,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        SecondaryButton(
                                          label: isTl ? 'Kopyahin' : 'Copy',
                                          leadingIcon: 'clipboard-copy',
                                          minHeight: 40,
                                          onPressed: () =>
                                              _copyAdbCommands(activeGuide),
                                        ),
                                        const SizedBox(height: 4),
                                      ],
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
        ),
      ),
    );
  }
}

class _ScanSummaryStrip extends StatelessWidget {
  const _ScanSummaryStrip({
    required this.scanning,
    required this.activeFound,
    required this.ghostCount,
    required this.browserCount,
    required this.isTaglish,
  });

  final bool scanning;
  final int activeFound;
  final int ghostCount;
  final int browserCount;
  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final items = <({String label, String value})>[
      (
        label: isTaglish ? 'OEM' : 'OEM',
        value: scanning ? '…' : '$activeFound',
      ),
      (
        label: isTaglish ? 'Hidden' : 'Hidden',
        value: scanning ? '…' : '$ghostCount',
      ),
      (label: 'Browsers', value: scanning ? '…' : '$browserCount'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: GuardiaHeroCanopy.glassBorder, width: 0.75),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 24,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: Colors.white.withValues(alpha: 0.14),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  const SizedBox(height: 2),
                  Text(
                    items[i].value,
                    style: AppTypography.monoScore.copyWith(
                      fontSize: 17,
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
  }
}

class _DetectedAppRow extends StatelessWidget {
  const _DetectedAppRow({
    required this.app,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onOpenAppInfo,
    this.onUninstall,
  });

  final DetectedAdwareApp app;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onOpenAppInfo;
  final VoidCallback? onUninstall;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final badgeTone = app.isGhostAdware
        ? GuardiaTone.danger
        : (app.isEnabled ? GuardiaTone.warning : GuardiaTone.neutral);
    final statusLabel = app.isGhostAdware
        ? 'RISK'
        : (app.isEnabled ? 'ACTIVE' : 'OFF');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TintedIconBadge(
                iconName: app.isGhostAdware
                    ? 'alert-triangle'
                    : (app.isAutoInstaller ? 'download' : 'package'),
                size: 32,
                iconSize: 15,
                radius: 9,
                tone: badgeTone,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                    Text(
                      app.vendor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 11.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeTone == GuardiaTone.danger
                      ? palette.riskHighTint
                      : (badgeTone == GuardiaTone.warning
                            ? palette.riskMediumTint
                            : palette.tint),
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  statusLabel,
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: badgeTone == GuardiaTone.danger
                        ? palette.riskHigh
                        : (badgeTone == GuardiaTone.warning
                              ? palette.riskMedium
                              : palette.muted),
                  ),
                ),
              ),
              GuardiaInfoIconButton(
                title: app.displayName,
                monoSubtitle: app.packageName,
                iconName: app.isGhostAdware ? 'alert-triangle' : 'package',
                tone: badgeTone,
                isTaglish: isTaglish,
                hapticsEnabled: hapticsEnabled,
                details: [
                  if (app.note.isNotEmpty) app.note,
                  isTaglish
                      ? 'Vendor: ${app.vendor} · I-tap ang App Info para i-Disable o alisin ang notifications.'
                      : 'Vendor: ${app.vendor} · Tap App Info to Disable, Force Stop, or revoke notifications.',
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              SecondaryButton(
                label: 'App Info',
                leadingIcon: 'settings',
                minHeight: 36,
                onPressed: onOpenAppInfo,
              ),
              if (onUninstall != null)
                SecondaryButton(
                  label: isTaglish ? 'I-uninstall' : 'Uninstall',
                  leadingIcon: 'trash',
                  foregroundColor: palette.riskHigh,
                  borderColor: palette.riskHighBorder,
                  minHeight: 36,
                  onPressed: onUninstall,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AuditShortcutRow extends StatelessWidget {
  const _AuditShortcutRow({
    required this.iconName,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.infoDetails,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final String iconName;
  final GuardiaTone tone;
  final String title;
  final String subtitle;
  final List<String> infoDetails;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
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
            GuardiaInfoIconButton(
              title: title,
              details: infoDetails,
              iconName: iconName,
              tone: tone,
              isTaglish: isTaglish,
              hapticsEnabled: hapticsEnabled,
            ),
            PixelIcon('external-link', size: 14, color: palette.muted),
          ],
        ),
      ),
    );
  }
}
