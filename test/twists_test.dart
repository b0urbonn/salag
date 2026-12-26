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
import 'package:hinto_muna/core/pro/pro_entitlement.dart';
import 'package:hinto_muna/screens/call_guard_screen.dart';
import 'package:hinto_muna/screens/guardia_home_screen.dart';
import 'package:hinto_muna/screens/learn_history_screen.dart';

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
    ProEntitlement.instance.debugReset();
    ProEntitlement.instance.debugSetUnlocked(true);
  });

  tearDown(() {
    ProEntitlement.instance.debugReset();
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

    test('identifies online gambling domains and random/gibberish burner domains', () {
      final gambling = LinkXray.inspect('ph-jili777.com');
      expect(gambling.isOfficial, isFalse);
      expect(gambling.isGamblingDomain, isTrue);
      expect(gambling.verdictEn, 'Online Gambling / Casino Link');
      expect(gambling.verdictTaglish, 'Link ng Online Gambling / Casino');

      final pureGambling = LinkXray.inspect('lucky777ph.com');
      expect(pureGambling.isGamblingDomain, isTrue);
      expect(pureGambling.verdictEn, 'Online Gambling / Casino Link');

      final dgaCom = LinkXray.inspect('h92hk2hek.com');
      expect(dgaCom.isOfficial, isFalse);
      expect(dgaCom.isGibberishDomain, isTrue);
      expect(dgaCom.verdictEn, 'Random / Burner Domain');
      expect(dgaCom.verdictTaglish, 'Random o Pekeng Burner Domain');

      final dgaXyz = LinkXray.inspect('https://x7k9p2q.xyz/claim');
      expect(dgaXyz.isGibberishDomain, isTrue);
      expect(dgaXyz.isSuspiciousTld, isTrue);
      expect(dgaXyz.verdictEn, 'Random / Burner Domain');
    });

    test('recognizes v2.1.0 official PH/everyday domains and catches RFID/eTravel/DFA lookalikes', () {
      for (final official in const [
        'https://easytrip.ph',
        'https://autosweeprfid.com',
        'https://etravel.gov.ph',
        'https://dfa.gov.ph',
        'https://youtu.be/dQw4w9WgXcQ',
        'https://github.com/b0urbonn/salag',
        'https://www.cebupacificair.com',
        'https://office365.com',
      ]) {
        final report = LinkXray.inspect(official);
        expect(
          report.isOfficial,
          isTrue,
          reason: 'Expected $official to be verified official in LinkXray',
        );
        expect(report.isGibberishDomain, isFalse);
        expect(report.isGamblingDomain, isFalse);
      }

      final fakeEasytrip = LinkXray.inspect('easytrip-rfid-pay.top');
      expect(fakeEasytrip.impersonatedBrand, 'Easytrip');
      expect(fakeEasytrip.officialDomain, 'easytrip.ph');

      final fakeEtravel = LinkXray.inspect('etravel-ph-fee.com');
      expect(fakeEtravel.impersonatedBrand, 'eTravel');
      expect(fakeEtravel.officialDomain, 'etravel.gov.ph');

      // Boundary safety: `safetravel.com` must NOT false-match eTravel
      final safeTravel = LinkXray.inspect('safetravel.com');
      expect(safeTravel.impersonatedBrand, isNull);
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

    // 1. Paste Fake GCash text via the Home quick-scan field -> Link X-Ray + VirusTotal handoff
    final homeScanField = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(
      homeScanField,
      'GCash: Your account will be suspended within 24 hours. Verify now: gcash-verify.xyz',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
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
    expect(RescueAndTrainerData.rescueScenarios.length, 10);

    // Return to shell -> open Learn & Scam Spotter card -> launch Real or Scam? 60s Challenge
    // (tap the sheet barrier to dismiss the auto-opened rescue kit, then 2 backs)
    await tester.tapAt(const Offset(10, 10));
    await _pumpFrames(tester);
    await tester.tap(find.text('Back'));
    await _pumpFrames(tester);
    await tester.tap(find.text('Back'));
    await _pumpFrames(tester);

    final learnRow = find.text('Learn & Spotter');
    await tester.scrollUntilVisible(
      learnRow,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(learnRow);
    await _pumpFrames(tester);

    expect(find.text('Real or Scam?'), findsOneWidget);
    expect(find.text('VERIFIED PH DIRECTORY'), findsOneWidget);
    expect(
      RescueAndTrainerData.spotterQuestions.length,
      greaterThanOrEqualTo(16),
    );

    // Verify Learn Path fundamentals/advanced cards & Call Guard wiring
    expect(find.text('FUNDAMENTALS'), findsOneWidget);
    expect(find.text('ADVANCED'), findsOneWidget);
    expect(find.textContaining('Fake GCash'), findsAtLeastNWidgets(1));

    // Open the deepfake lesson card -> lesson sheet -> Open Call Guard
    final learnScrollable = find
        .descendant(
          of: find.byType(LearnScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final deepfakeCard = find.text('AI Video Call Face-Swaps');
    await tester.scrollUntilVisible(
      deepfakeCard,
      200,
      scrollable: learnScrollable,
    );
    await tester.tap(deepfakeCard);
    await _pumpFrames(tester, ms: 250);

    expect(find.text('HOW TO SPOT IT'), findsOneWidget);
    final openCallGuardBtn = find.text('Open Call Guard').first;
    await tester.tap(openCallGuardBtn);
    await _pumpFrames(tester);
    expect(find.byType(CallGuardScreen), findsOneWidget);
  });
}
