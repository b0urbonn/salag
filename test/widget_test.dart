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

Future<void> _settleFrames(WidgetTester tester, {int ms = 650}) async {
  final steps = (ms / 50).ceil();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder _navTab(String label) => find.descendant(
      of: find.byType(FloatingPillNav),
      matching: find.text(label),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('3-step English onboarding switches theme, scans sample, and enters main shell',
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

    // Step 0: Open-canvas welcome in natural English
    expect(find.byType(BantayMascot), findsOneWidget);
    expect(find.textContaining('Pause before'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    // Step 1: Make it comfortable -> pick Dark theme
    await tester.tap(find.text('Get Started'));
    await _settleFrames(tester, ms: 450);
    expect(find.text('Make it comfortable'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await _settleFrames(tester, ms: 300);

    // Step 2: Try a live scan -> tap Scan Sample Text -> Start Using Hinto Muna
    await tester.tap(find.text('Continue'));
    await _settleFrames(tester, ms: 450);
    expect(find.text('Try a live scan'), findsOneWidget);
    await tester.tap(find.text('Scan Sample Text'));
    await _settleFrames(tester, ms: 650);
    expect(find.textContaining('HIGH RISK'), findsOneWidget);

    await tester.tap(find.text('Start Using Hinto Muna'));
    await _settleFrames(tester);

    expect(find.text('Pause before you click.'), findsOneWidget);
    final saved = await store.loadSettings();
    expect(saved.onboardingCompleted, isTrue);
    expect(saved.themeId, AppThemeId.gabi);
  });

  testWidgets('4-tab flow: Check -> Fake GCash Result -> Share Card -> History -> Learn -> Settings',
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

    // Check screen in clean English default
    expect(find.text('Hinto Muna'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Fake GCash'), findsOneWidget);
    expect(_navTab('Check'), findsOneWidget);
    expect(_navTab('History'), findsOneWidget);
    expect(_navTab('Learn'), findsOneWidget);
    expect(_navTab('Settings'), findsOneWidget);

    // 1-tap sample scan
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
    await _settleFrames(tester);

    expect(find.text('Scan Result'), findsOneWidget);
    expect(find.text('High scam risk'), findsAtLeastNWidgets(1));
    expect(
      find.text('Offline second opinion only — not a 100% guarantee.'),
      findsOneWidget,
    );

    // Share warning card & verify zero PII
    final shareBtn = find.text('Share Warning Card');
    await tester.scrollUntilVisible(
      shareBtn,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(shareBtn);
    await _settleFrames(tester, ms: 300);

    expect(bridge.lastSharedPngBytes, isNotNull);
    expect(bridge.lastSharedCaption, isNot(contains('gcash-verify.xyz')));

    // Return to shell
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);

    // Tab 1: Dedicated History tab with filter & confirm clear
    await tester.tap(_navTab('History'));
    await _settleFrames(tester);
    expect(find.text('Clear all'), findsOneWidget);
    await tester.tap(find.text('Clear all'));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Clear all').last);
    await _settleFrames(tester, ms: 350);
    expect(find.text('No checks yet'), findsOneWidget);

    // Tab 2: Dedicated Learn tab (PH Scams + Official Hotlines)
    await tester.tap(_navTab('Learn'));
    await _settleFrames(tester);
    expect(find.text('COMMON PH SCAMS'), findsOneWidget);

    // Tab 3: Dedicated Settings tab (SMS Auto-Guard + Themes + English/Taglish live switch)
    await tester.tap(_navTab('Settings'));
    await _settleFrames(tester);
    expect(find.text('SMS AUTO-GUARD'), findsOneWidget);

    await tester.ensureVisible(find.text('Warm'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Warm'));
    await _settleFrames(tester, ms: 300);

    await tester.ensureVisible(find.text('Taglish'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Taglish'));
    await _settleFrames(tester, ms: 300);

    final updated = await store.loadSettings();
    expect(updated.themeId, AppThemeId.manila);
    expect(updated.language, AppLanguage.taglish);
    expect(_navTab('Matuto'), findsOneWidget);
  });

  testWidgets('Cold-start and warm-start Android Share intake opens ResultScreen directly',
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

    expect(find.text('Scan Result'), findsOneWidget);
    expect(find.text('High scam risk'), findsAtLeastNWidgets(1));
    expect(find.text('Shared'), findsOneWidget);

    bridge.emitWarmShare('Hello po, meeting natin bukas 9am sa office.');
    await _settleFrames(tester);

    expect(find.text('No obvious red flags'), findsAtLeastNWidgets(1));
  });

  testWidgets('200% OS font scaling + Big-Text mode renders without overflow across all 4 tabs',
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

    for (final tab in ['History', 'Learn', 'Settings', 'Check']) {
      await tester.tap(_navTab(tab));
      await _settleFrames(tester, ms: 250);
      expect(tester.takeException(), isNull, reason: 'Overflow on tab $tab');
    }
  });
}
