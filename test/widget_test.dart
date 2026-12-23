import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/app.dart';
import 'package:hinto_muna/core/card/warning_card_renderer.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/widgets/bantay_mascot.dart';
import 'package:hinto_muna/widgets/floating_pill_nav.dart';

class _FakeAndroidBridge extends AndroidBridge {
  _FakeAndroidBridge({this.initialSharedText});

  String? initialSharedText;
  final StreamController<String> _shareController =
      StreamController<String>.broadcast();

  Uint8List? lastSharedPngBytes;
  String? lastSharedCaption;

  void emitWarmShare(String text) {
    _shareController.add(text);
  }

  @override
  Stream<String> get incomingSharedTextStream => _shareController.stream;

  @override
  Future<String?> consumeInitialSharedText() async {
    final value = initialSharedText;
    initialSharedText = null;
    return value;
  }

  @override
  Future<bool> shareWarningCardPng({
    required Uint8List pngBytes,
    required String captionText,
    String fileName = 'hinto_muna_warning_card.png',
  }) async {
    lastSharedPngBytes = pngBytes;
    lastSharedCaption = captionText;
    return true;
  }

  @override
  Future<bool> openDialer(String phoneNumber) async => true;

  @override
  Future<bool> openExternalUrl(String url) async => true;

  @override
  void dispose() {
    _shareController.close();
  }
}

class _FastCardRenderer extends WarningCardRenderer {
  const _FastCardRenderer();

  @override
  Future<Uint8List> renderPng(WarningCardPayload payload) async {
    return Uint8List.fromList(const [137, 80, 78, 71, 13, 10, 26, 10, 0, 1]);
  }
}

Future<ScamAnalyzer> _loadRealAnalyzer() async {
  final json = File('assets/rules/scam_rules_ph.json').readAsStringSync();
  return ScamAnalyzer.fromJsonString(json);
}

Future<void> _settleFrames(WidgetTester tester, {int ms = 750}) async {
  final steps = (ms / 50).ceil();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('4-step interactive onboarding completes with live theme switch & scam catch',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await _settleFrames(tester);

    // Step 0: Meet Bantay
    expect(find.byType(BantayMascot), findsOneWidget);
    expect(find.textContaining('Ako si Bantay'), findsOneWidget);

    // Step 1: Comfort profile
    await tester.tap(find.text('Susunod'));
    await _settleFrames(tester, ms: 450);
    expect(find.textContaining('Sino ang madalas gagamit'), findsOneWidget);

    // Step 2: Live Theme Studio -> pick Gabi Watch dark mode
    await tester.tap(find.text('Susunod'));
    await _settleFrames(tester, ms: 450);
    expect(find.text('Gabi Watch'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Gabi Watch'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Gabi Watch'));
    await _settleFrames(tester, ms: 350);

    // Step 3: Interactive First Scam Catch celebration
    await tester.tap(find.text('Susunod'));
    await _settleFrames(tester, ms: 450);
    expect(find.text('Huliin ang Scam!'), findsOneWidget);
    await tester.tap(find.text('Huliin ang Scam!'));
    await _settleFrames(tester, ms: 700);
    expect(find.textContaining('HULI KA'), findsOneWidget);

    // Finish onboarding -> enters main shell and persists theme + onboardingCompleted
    await tester.tap(find.text('Simulan ang Hinto Muna'));
    await _settleFrames(tester);

    expect(find.text('Hinto muna.'), findsOneWidget);
    final saved = await store.loadSettings();
    expect(saved.onboardingCompleted, isTrue);
    expect(saved.themeId, AppThemeId.gabi);
  });

  testWidgets('Check screen renders Bantay, chips, scan pulse, and 1-tap Fake GCash flow',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    expect(find.text('Hinto Muna'), findsOneWidget);
    expect(find.text('Hinto muna.'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Fake GCash'), findsOneWidget);
    expect(find.text('Parcel'), findsOneWidget);
    expect(find.text('Prize'), findsOneWidget);
    expect(find.byType(BantayMascot), findsWidgets);

    // 1-tap Fake GCash sample chip routes straight to ResultScreen.
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
    await _settleFrames(tester);

    expect(find.text('Resulta ng Check'), findsOneWidget);
    expect(find.text('Mataas ang red flags'), findsAtLeastNWidgets(1));
    expect(
      find.text('Second opinion lang ito, hindi 100% garantiya.'),
      findsOneWidget,
    );
    expect(find.text('Ano ang dapat gawin'), findsOneWidget);

    // Scroll down and trigger Share Warning Card.
    final shareFinder = find.text('I-share ang Warning Card sa Family GC');
    await tester.scrollUntilVisible(
      shareFinder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(shareFinder);
    await _settleFrames(tester, ms: 300);

    expect(bridge.lastSharedPngBytes, isNotNull);
    expect(bridge.lastSharedPngBytes!.length, greaterThan(8));
    expect(bridge.lastSharedCaption, contains('Hinto Muna'));
    expect(bridge.lastSharedCaption, isNot(contains('gcash-verify.xyz')));

    // Tap "Mag-check ng Iba" to return cleanly to CheckScreen.
    final checkAnother = find.text('Mag-check ng Iba');
    await tester.scrollUntilVisible(
      checkAnother,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(checkAnother);
    await _settleFrames(tester);

    expect(find.text('Hinto muna.'), findsOneWidget);
  });

  testWidgets('Manual text, live impersonation toggle, History delete, Matuto, and Ayos Settings Studio',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    // Enter legitimate message (Low < 20).
    await tester.enterText(
      find.byType(TextField),
      'Ma, nasa bahay na ako. Dala ko na ulam natin.',
    );
    await _settleFrames(tester, ms: 300);

    final analyzeBtn = find.text('Suriin ang Text');
    await tester.scrollUntilVisible(
      analyzeBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(analyzeBtn);
    await _settleFrames(tester);

    expect(find.text('Walang obvious na red flag'), findsAtLeastNWidgets(1));

    // Toggle live sender-impersonation switch (+30 -> Medium!).
    final impersonationToggle =
        find.text('Nagpapanggap na opisyal / random number');
    await tester.scrollUntilVisible(
      impersonationToggle,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(impersonationToggle);
    await _settleFrames(tester, ms: 350);

    expect(find.text('May kahina-hinala'), findsAtLeastNWidgets(1));

    // Return to shell, switch to Tab 2 (Matuto / History)
    await tester.tap(find.text('Bumalik'));
    await _settleFrames(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.text('Matuto'),
      ),
    );
    await _settleFrames(tester);

    expect(find.text('History at Matuto'), findsOneWidget);
    expect(find.text('1 na-save sa device mo'), findsOneWidget);

    // Tap "Burahin Lahat" -> ConfirmModal must appear before deleting.
    await tester.tap(find.text('Burahin Lahat'));
    await _settleFrames(tester, ms: 350);
    expect(find.text('Burahin lahat ng history?'), findsOneWidget);

    // Cancel preserves item.
    await tester.tap(find.text('Kanselahin'));
    await _settleFrames(tester, ms: 350);
    expect(find.text('1 na-save sa device mo'), findsOneWidget);

    // Confirm clears history to designed empty state.
    await tester.tap(find.text('Burahin Lahat'));
    await _settleFrames(tester, ms: 350);
    await tester.tap(find.text('Burahin Lahat').last);
    await _settleFrames(tester, ms: 350);
    expect(find.text('Wala pang na-check na text'), findsOneWidget);

    // Switch to Tab 3: Ayos (Settings & Themes Studio)
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.text('Ayos'),
      ),
    );
    await _settleFrames(tester);

    expect(find.text('Ayos at Tema'), findsOneWidget);
    expect(find.text('Manila Paper'), findsOneWidget);

    // Switch theme live to Manila Paper and verify persistence.
    await tester.scrollUntilVisible(
      find.text('Manila Paper'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Manila Paper'));
    await _settleFrames(tester, ms: 350);

    final updated = await store.loadSettings();
    expect(updated.themeId, AppThemeId.manila);
  });

  testWidgets('Cold-start and warm-start Android Share intake bypasses onboarding straight to ResultScreen',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final bridge = _FakeAndroidBridge(
      initialSharedText:
          'BDO Alert: Your account is locked. Verify now at bdo-verify.xyz and send OTP.',
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await _settleFrames(tester);

    expect(find.text('Resulta ng Check'), findsOneWidget);
    expect(find.text('Mataas ang red flags'), findsAtLeastNWidgets(1));
    expect(find.text('Galing sa Share'), findsOneWidget);

    bridge.emitWarmShare('Hello po, meeting natin bukas 9am sa office.');
    await _settleFrames(tester);

    expect(find.text('Walang obvious na red flag'), findsAtLeastNWidgets(1));
    expect(find.text('Galing sa Share'), findsOneWidget);
  });

  testWidgets('200% OS font scaling + Big-Text mode renders without overflow on 360px phone across tabs',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(
        bigTextMode: true,
        onboardingCompleted: true,
        scanAnimationEnabled: false,
      ),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 780),
          textScaler: TextScaler.linear(2.0),
          disableAnimations: true,
        ),
        child: HintoMunaApp(
          analyzer: analyzer,
          store: store,
          androidBridge: bridge,
          warningCardRenderer: const _FastCardRenderer(),
          skipOnboarding: true,
        ),
      ),
    );
    await _settleFrames(tester, ms: 300);

    expect(tester.takeException(), isNull);
    expect(find.text('Hinto muna.'), findsOneWidget);

    // Check ResultScreen at 200% scale.
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
    await _settleFrames(tester, ms: 300);

    expect(tester.takeException(), isNull);
    expect(find.text('Mataas ang red flags'), findsAtLeastNWidgets(1));

    // Check Ayos (Settings Studio) at 200% scale.
    await tester.tap(find.text('Bumalik'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingPillNav),
        matching: find.text('Ayos'),
      ),
    );
    await _settleFrames(tester, ms: 250);

    expect(tester.takeException(), isNull);
    expect(find.text('Ayos at Tema'), findsOneWidget);
  });
}
