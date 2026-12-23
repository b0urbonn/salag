import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/app.dart';
import 'package:hinto_muna/core/data/scam_spotter_data.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/rules/link_xray.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/screens/call_guard_screen.dart';
import 'package:hinto_muna/screens/learn_history_screen.dart';
import 'package:hinto_muna/widgets/floating_pill_nav.dart';

class _SpyBridge extends AndroidBridge {
  String? openedUrl;
  String? dialedNumber;

  @override
  Future<bool> openExternalUrl(String url) async {
    openedUrl = url;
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LinkXray offline domain autopsy', () {
    test('detects lookalike GCash domain, defangs safely, and builds VirusTotal URL', () {
      final report = LinkXray.inspect('https://gcash.com.verify-account.xyz/login');
      expect(report.isOfficial, isFalse);
      expect(report.impersonatedBrand, 'GCash');
      expect(report.officialDomain, 'gcash.com');
      expect(report.registrableDomain, 'verify-account.xyz');
      expect(report.defangedHost, 'gcash[.]com[.]verify-account[.]xyz');
      expect(
        report.virusTotalUrl,
        'https://www.virustotal.com/gui/domain/gcash.com.verify-account.xyz',
      );
    });

    test('recognizes verified PH official domains cleanly', () {
      final report = LinkXray.inspect('https://www.bpi.com.ph/advisories');
      expect(report.isOfficial, isTrue);
      expect(report.registrableDomain, 'bpi.com.ph');
    });

    test('identifies URL shorteners and raw IP URLs', () {
      final short = LinkXray.inspect('bit.ly/claim-ayuda-ph');
      expect(short.isShortener, isTrue);

      final ip = LinkXray.inspect('http://185.220.101.4/gcash');
      expect(ip.isIpAddress, isTrue);
      expect(ip.virusTotalUrl, contains('/ip-address/185.220.101.4'));
    });
  });

  testWidgets('Result Link X-Ray VirusTotal handoff + Emergency Rescue Kit + Scam Spotter',
      (tester) async {
    final analyzer = ScamAnalyzer.fromJsonString(
      File('assets/rules/scam_rules_ph.json').readAsStringSync(),
    );
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _SpyBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        skipOnboarding: true,
      ),
    );
    await _pumpFrames(tester);

    // 1. Trigger Fake GCash -> check Link X-Ray + VirusTotal external browser handoff
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
    await _pumpFrames(tester);

    expect(find.text('LINK X-RAY'), findsOneWidget);
    final vtBtn = find.text('Check on VirusTotal');
    await tester.scrollUntilVisible(
      vtBtn,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(vtBtn);
    await _pumpFrames(tester, ms: 250);
    expect(
      bridge.openedUrl,
      'https://www.virustotal.com/gui/domain/gcash-verify.xyz',
    );

    // 2. Open Emergency Panic Rescue Kit directly from ResultScreen
    final rescueBtn = find.textContaining('Rescue Kit');
    await tester.scrollUntilVisible(
      rescueBtn,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(rescueBtn);
    await _pumpFrames(tester);

    expect(find.text('Emergency Rescue'), findsOneWidget);
    expect(RescueAndTrainerData.rescueScenarios.length, 4);

    // Return to shell -> open Learn tab -> launch Real or Scam? 60s Challenge
    await tester.tap(find.text('Back'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Back'));
    await _pumpFrames(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.text('Learn'),
      ),
    );
    await _pumpFrames(tester);

    expect(find.text('Real or Scam?'), findsOneWidget);
    expect(find.text('VERIFIED PH DIRECTORY'), findsOneWidget);
    expect(
      RescueAndTrainerData.spotterQuestions.length,
      greaterThanOrEqualTo(16),
    );

    // Verify Learn Hub category chips & Call Guard wiring
    expect(find.text('Calls & Deepfakes'), findsOneWidget);
    expect(find.text('Payments & APKs'), findsOneWidget);
    expect(find.text('Texts & Links'), findsOneWidget);

    await tester.tap(find.text('Payments & APKs'));
    await _pumpFrames(tester, ms: 250);
    expect(find.textContaining('Fake GCash'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Calls & Deepfakes'));
    await _pumpFrames(tester, ms: 250);
    final learnScrollable = find
        .descendant(
          of: find.byType(LearnScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final openCallGuardBtn = find.text('Open Call Guard').first;
    await tester.scrollUntilVisible(
      openCallGuardBtn,
      200,
      scrollable: learnScrollable,
    );
    await tester.tap(openCallGuardBtn);
    await _pumpFrames(tester);
    expect(find.byType(CallGuardScreen), findsOneWidget);
  });
}
