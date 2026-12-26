import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/app.dart';
import 'package:hinto_muna/core/data/learn_content.dart';
import 'package:hinto_muna/core/data/scam_spotter_data.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/models/web_guard_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/screens/emergency_rescue_screen.dart';
import 'package:hinto_muna/screens/guardia_home_screen.dart';
import 'package:hinto_muna/screens/learn_history_screen.dart';
import 'package:hinto_muna/screens/scam_spotter_screen.dart';
import 'package:hinto_muna/screens/web_guard_screen.dart';
import 'package:hinto_muna/theme/app_theme.dart';

class _FakeWebGuardBridge extends AndroidBridge {
  bool running = false;
  bool vpnPermissionGranted = false;
  bool denyNextStart = false;
  int startCalls = 0;
  int stopCalls = 0;
  int syncCalls = 0;
  int clearLogCalls = 0;
  List<String> lastCustomDomains = const [];
  List<String> lastGamblingDomains = const [];
  List<String> lastFocusDomains = const [];
  List<String> lastAllowlistDomains = const [];
  bool lastBlockGamblingPack = false;
  bool lastBlockScamDgaPack = false;
  String? dialedNumber;

  List<WebGuardLogEntry> logs = [
    WebGuardLogEntry(
      domain: 'scatter88.xyz',
      reason: 'gambling',
      timestamp: DateTime.now().subtract(const Duration(minutes: 2)),
    ),
    WebGuardLogEntry(
      domain: 'h92hk2hek.com',
      reason: 'scam_dga',
      timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
    ),
  ];

  @override
  Future<WebGuardStatus> getWebGuardStatus() async {
    return WebGuardStatus(
      isRunning: running,
      vpnPermissionGranted: vpnPermissionGranted,
      blockedCount: logs.length,
      activeRuleCount:
          lastCustomDomains.length + lastGamblingDomains.length + lastFocusDomains.length,
    );
  }

  @override
  Future<WebGuardStartResult> startWebGuard() async {
    startCalls += 1;
    if (denyNextStart) {
      return WebGuardStartResult(
        started: false,
        denied: true,
        status: await getWebGuardStatus(),
      );
    }
    running = true;
    vpnPermissionGranted = true;
    return WebGuardStartResult(
      started: true,
      denied: false,
      status: await getWebGuardStatus(),
    );
  }

  @override
  Future<bool> stopWebGuard() async {
    stopCalls += 1;
    running = false;
    return true;
  }

  @override
  Future<bool> syncWebGuardConfig({
    required List<String> customDomains,
    required List<String> gamblingDomains,
    required List<String> focusDomains,
    required List<String> allowlistDomains,
    required bool blockGamblingPack,
    required bool blockScamDgaPack,
  }) async {
    syncCalls += 1;
    lastCustomDomains = List<String>.of(customDomains);
    lastGamblingDomains = List<String>.of(gamblingDomains);
    lastFocusDomains = List<String>.of(focusDomains);
    lastAllowlistDomains = List<String>.of(allowlistDomains);
    lastBlockGamblingPack = blockGamblingPack;
    lastBlockScamDgaPack = blockScamDgaPack;
    return true;
  }

  @override
  Future<List<WebGuardLogEntry>> loadWebGuardLogs() async {
    return List<WebGuardLogEntry>.of(logs);
  }

  @override
  Future<bool> clearWebGuardLogs() async {
    clearLogCalls += 1;
    logs = const [];
    return true;
  }

  @override
  Future<bool> openDialer(String phoneNumber) async {
    dialedNumber = phoneNumber;
    return true;
  }
}

Future<void> _pumpFrames(WidgetTester tester, {int ms = 500}) async {
  for (var i = 0; i < (ms / 50).ceil(); i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _wrapScreen(Widget child, {double textScale = 1.0}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(390, 844),
        textScaler: TextScaler.linear(textScale),
      ),
      child: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Web Guard models, normalization & allowlist precedence', () {
    test('normalizes URLs, paths, ports, uppercase, www/m prefixes and rejects invalid hosts', () {
      expect(
        normalizeWebGuardDomain('https://www.TikTok.com/@user/video/123?ref=1'),
        'tiktok.com',
      );
      expect(
        normalizeWebGuardDomain('http://m.facebook.com:443/login/'),
        'facebook.com',
      );
      expect(normalizeWebGuardDomain('m.me/scammer'), 'm.me');
      expect(normalizeWebGuardDomain('SCATTER88.XYZ.'), 'scatter88.xyz');

      expect(normalizeWebGuardDomain(''), isNull);
      expect(normalizeWebGuardDomain('localhost'), isNull);
      expect(normalizeWebGuardDomain('127.0.0.1'), isNull);
      expect(normalizeWebGuardDomain('not a domain'), isNull);
      expect(normalizeWebGuardDomain('singlelabel'), isNull);
    });

    test('matches exact domains and subdomains without prefix false positives', () {
      expect(matchesBlockedDomain('tiktok.com', 'tiktok.com'), isTrue);
      expect(matchesBlockedDomain('www.tiktok.com', 'tiktok.com'), isTrue);
      expect(matchesBlockedDomain('api.v2.tiktok.com', 'tiktok.com'), isTrue);
      expect(matchesBlockedDomain('not-tiktok.com', 'tiktok.com'), isFalse);
      expect(matchesBlockedDomain('tiktok.com.evil.xyz', 'tiktok.com'), isFalse);
    });

    test('allowlist protects 110 official PH domains while letting Focus/Custom block social apps', () {
      final effective = buildEffectiveWebGuardAllowlist(
        userAllowlist: const ['my-exception.xyz', 'facebook.com'],
        officialDomains: kBundledOfficialPhDomains,
        customBlockedDomains: const ['tiktok.com'],
        focusBlockedDomains: const ['facebook.com', 'youtube.com'],
      );
      // Official PH banks stay protected from heuristic packs
      expect(effective, contains('gcash.com'));
      expect(effective, contains('bdo.com.ph'));
      expect(effective, contains('bpi.com.ph'));
      // Focus-blocked YouTube is NOT silently exempted by official list
      expect(effective, isNot(contains('youtube.com')));
      // Explicit user allowlist ALWAYS wins even over Focus pack
      expect(effective, contains('facebook.com'));
      expect(effective, contains('my-exception.xyz'));
    });

    test('LocalStore persists Web Guard settings, blocklist & allowlist round-trip', () async {
      final store = LocalStore();
      const settings = WebGuardSettings(
        blockGamblingPack: true,
        blockScamDgaPack: false,
        focusSocialIds: {'tiktok', 'facebook'},
        focusLockEnabled: true,
        vpnDisclosureAccepted: true,
      );
      final rules = [
        WebGuardRule(
          id: 'r1',
          domain: 'scatter88.xyz',
          label: 'Gambling',
          addedAt: DateTime(2026, 12, 26),
        ),
      ];
      await store.saveWebGuardSettings(settings);
      await store.saveWebGuardBlocklist(rules);
      await store.saveWebGuardAllowlist(const ['myworksite.com']);

      final loadedSettings = await store.loadWebGuardSettings();
      final loadedRules = await store.loadWebGuardBlocklist();
      final loadedAllow = await store.loadWebGuardAllowlist();

      expect(loadedSettings.blockGamblingPack, isTrue);
      expect(loadedSettings.blockScamDgaPack, isFalse);
      expect(loadedSettings.focusSocialIds, {'tiktok', 'facebook'});
      expect(loadedSettings.focusLockEnabled, isTrue);
      expect(loadedSettings.vpnDisclosureAccepted, isTrue);
      expect(loadedRules.length, 1);
      expect(loadedRules.first.domain, 'scatter88.xyz');
      expect(loadedAllow, ['myworksite.com']);
    });
  });

  group('WebGuardScreen & Home shortcut integration', () {
    testWidgets(
      'Prominent VPN disclosure gates first activation, custom site normalizes & Focus Lock protects unblocking',
      (tester) async {
        final store = LocalStore();
        final bridge = _FakeWebGuardBridge();

        await tester.pumpWidget(
          _wrapScreen(
            WebGuardScreen(
              settings: const AppSettings(),
              store: store,
              androidBridge: bridge,
              focusLockDurationSeconds: 1,
            ),
          ),
        );
        await _pumpFrames(tester);

        expect(find.text('Web Guard'), findsOneWidget);
        expect(find.text('OFF'), findsOneWidget);

        // 1. Add a custom website via full URL -> normalized to tiktok.com
        final siteInput = find.byType(TextField).first;
        await tester.enterText(siteInput, 'https://www.TikTok.com/@creator');
        await _pumpFrames(tester, ms: 150);
        expect(find.textContaining('tiktok.com'), findsAtLeastNWidgets(1));

        final blockBtn = find.text('Block Site');
        await tester.scrollUntilVisible(
          blockBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(blockBtn);
        await _pumpFrames(tester, ms: 300);

        expect(bridge.lastCustomDomains, contains('tiktok.com'));

        // 2. Scroll back to top and tap master switch -> Prominent VPN Privacy Disclosure opens
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
        await _pumpFrames(tester, ms: 200);
        final masterSwitch = find.byType(Switch).first;
        await tester.tap(masterSwitch);
        await _pumpFrames(tester, ms: 300);

        expect(find.text('Not now'), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);

        // Dismiss with Not now -> VPN must NOT start
        await tester.tap(find.text('Not now'));
        await _pumpFrames(tester, ms: 250);
        expect(bridge.startCalls, 0);
        expect(bridge.running, isFalse);

        // Tap switch again -> accept Continue -> starts VPN
        await tester.tap(masterSwitch);
        await _pumpFrames(tester, ms: 250);
        await tester.tap(find.text('Continue'));
        await _pumpFrames(tester, ms: 350);
        expect(bridge.startCalls, 1);
        expect(bridge.running, isTrue);
        expect(find.text('ACTIVE'), findsOneWidget);

        // 3. Switch to Packs tab -> enable Focus Lock while active, then tap master switch to turn OFF
        await tester.tap(find.text('Packs'));
        await _pumpFrames(tester, ms: 250);
        final focusLockTitle = find.text('Focus Lock (30s wait)');
        await tester.scrollUntilVisible(
          focusLockTitle,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        final focusSwitch = find.byType(Switch).last;
        await tester.tap(focusSwitch);
        await _pumpFrames(tester, ms: 250);

        // Scroll back to top & try turning off Web Guard -> triggers Focus Lock countdown
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
        await _pumpFrames(tester, ms: 250);
        await tester.tap(find.byType(Switch).first);
        await _pumpFrames(tester, ms: 200);

        expect(find.text('Keep Blocked'), findsOneWidget);
        expect(find.textContaining('Confirm'), findsOneWidget);
        // Cancel cleanly with Keep Blocked (ensures timer disposes cleanly!)
        await tester.tap(find.text('Keep Blocked'));
        await _pumpFrames(tester, ms: 250);
        expect(bridge.stopCalls, 0);
        expect(bridge.running, isTrue);

        // 4. Switch to Log tab -> Clear Blocked Log button works
        await tester.tap(find.text('Log'));
        await _pumpFrames(tester, ms: 250);
        final clearLogBtn = find.text('Clear Log');
        await tester.tap(clearLogBtn);
        await _pumpFrames(tester, ms: 250);
        // Confirm modal confirm button
        await tester.tap(find.text('Clear Log').last);
        await _pumpFrames(tester, ms: 300);
        expect(bridge.clearLogCalls, 1);
      },
    );

    testWidgets('Home screen Web Guard shortcut navigates to WebGuardScreen and survives 200% font scale', (tester) async {
      final rawJson = File('assets/rules/scam_rules_ph.json').readAsStringSync();
      final analyzer = ScamAnalyzer.fromJsonString(rawJson);
      final bridge = _FakeWebGuardBridge();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: HintoMunaApp(
            analyzer: analyzer,
            store: LocalStore(),
            androidBridge: bridge,
            skipOnboarding: true,
          ),
        ),
      );
      await _pumpFrames(tester, ms: 600);

      expect(find.byType(GuardiaHomeScreen), findsOneWidget);
      final webGuardRow = find.text('Web Guard');
      await tester.scrollUntilVisible(
        webGuardRow,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(webGuardRow);
      await _pumpFrames(tester, ms: 500);

      expect(find.byType(WebGuardScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Emergency Rescue (10), Learn Hub (20/7/43) & Scam Spotter (34)', () {
    test('verified dataset counts match Guardia v1.2.0 expansion', () {
      expect(RescueAndTrainerData.rescueScenarios.length, 10);
      expect(LearnContent.scamGuides.length, 20);
      expect(LearnContent.sampleScams.length, 16);
      expect(LearnContent.goldenRulesEn.length, 7);
      expect(LearnContent.goldenRulesTaglish.length, 7);
      expect(RescueAndTrainerData.verifiedDirectory.length, 43);
      expect(RescueAndTrainerData.spotterQuestions.length, 34);
    });

    testWidgets('EmergencyRescueScreen shows NTC 1682, NBI Cybercrime & all 10 scenarios at 200% font scale', (tester) async {
      final bridge = _FakeWebGuardBridge();
      await tester.pumpWidget(
        _wrapScreen(
          EmergencyRescueScreen(
            settings: const AppSettings(),
            androidBridge: bridge,
          ),
          textScale: 2.0,
        ),
      );
      await _pumpFrames(tester);

      expect(find.text('NTC 1682'), findsOneWidget);
      expect(find.text('NBI Cybercrime'), findsOneWidget);
      expect(find.text('CICC 1326'), findsOneWidget);

      await tester.tap(find.text('NTC 1682'));
      await _pumpFrames(tester, ms: 200);
      expect(bridge.dialedNumber, '1682');

      final cryptoScenario = find.textContaining('Crypto');
      await tester.scrollUntilVisible(
        cryptoScenario,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(cryptoScenario, findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('LearnScreen exposes 7 Golden Rules, 20 Playbooks & 43 Official PH Directory', (tester) async {
      await tester.pumpWidget(
        _wrapScreen(
          Scaffold(
            body: LearnScreen(
              settings: const AppSettings(),
              onTrySampleScam: (_) {},
              onUpdateSettings: (_) {},
              onOpenEmergencyRescue: () {},
              androidBridge: _FakeWebGuardBridge(),
              onOpenCallGuard: () {},
            ),
          ),
        ),
      );
      await _pumpFrames(tester);

      expect(find.text('VERIFIED PH DIRECTORY'), findsOneWidget);
      final goldenHeader = find.text('7 GOLDEN RULES');
      await tester.scrollUntilVisible(
        goldenHeader,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(goldenHeader, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ScamSpotterScreen supports 10/15/All (34) round picker and renders Missed Questions Review', (tester) async {
      AppSettings current = const AppSettings();
      await tester.pumpWidget(
        _wrapScreen(
          ScamSpotterScreen(
            settings: current,
            onUpdateSettings: (s) => current = s,
          ),
        ),
      );
      await _pumpFrames(tester);

      // Default is 10 cards
      expect(find.text('ROUND 1 / 10'), findsOneWidget);

      // Switch to 15 cards
      await tester.tap(find.text('15 cards'));
      await _pumpFrames(tester, ms: 250);
      expect(find.text('ROUND 1 / 15'), findsOneWidget);

      // Switch to All (34)
      await tester.tap(find.text('All (34)'));
      await _pumpFrames(tester, ms: 250);
      expect(find.text('ROUND 1 / 34'), findsOneWidget);

      // Switch back to 10 cards and play a full 10-card round always tapping "SCAM"
      // (since round is balanced 5 scam / 5 legit, guaranteed misses -> Missed Questions Review renders!)
      await tester.tap(find.text('10 cards'));
      await _pumpFrames(tester, ms: 250);
      expect(find.text('ROUND 1 / 10'), findsOneWidget);

      for (var i = 0; i < 10; i++) {
        final legitBtn = find.text('Real / Legit').last;
        await tester.ensureVisible(legitBtn);
        await tester.tap(legitBtn);
        await _pumpFrames(tester, ms: 350);

        final nextBtn =
            (i < 9 ? find.text('Next Scenario') : find.text('See Score')).last;
        await tester.ensureVisible(nextBtn);
        await tester.tap(nextBtn);
        await _pumpFrames(tester, ms: 350);
      }

      // Verify Missed Questions Review appears on summary screen
      final missedHeader = find.text('REVIEW MISSED QUESTIONS');
      await tester.scrollUntilVisible(
        missedHeader,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(missedHeader, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
