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

class _FakeAndroidBridge extends AndroidBridge {
  _FakeAndroidBridge({this.initialSharedText});

  String? initialSharedText;
  final StreamController<String> _shareController =
      StreamController<String>.broadcast();

  Uint8List? lastSharedPngBytes;
  String? lastSharedCaption;
  String? lastDialedNumber;
  String? lastOpenedUrl;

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
  Future<bool> openDialer(String phoneNumber) async {
    lastDialedNumber = phoneNumber;
    return true;
  }

  @override
  Future<bool> openExternalUrl(String url) async {
    lastOpenedUrl = url;
    return true;
  }

  @override
  void dispose() {
    _shareController.close();
  }
}

class _FastCardRenderer extends WarningCardRenderer {
  const _FastCardRenderer();

  @override
  Future<Uint8List> renderPng(WarningCardPayload payload) async {
    // Minimal PNG header bytes for fast widget interaction tests;
    // full 1080x1350 real Canvas PNG rendering is verified in storage_and_card_test.dart.
    return Uint8List.fromList(const [137, 80, 78, 71, 13, 10, 26, 10, 0, 1]);
  }
}

Future<ScamAnalyzer> _loadRealAnalyzer() async {
  final json = File('assets/rules/scam_rules_ph.json').readAsStringSync();
  return ScamAnalyzer.fromJsonString(json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Check screen renders empty state, chips, and 1-tap Fake GCash flow',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    final origOnError = FlutterError.onError;
    final captured = <String>[];
    FlutterError.onError = (d) { captured.add(d.toString()); origOnError?.call(d); };
    addTearDown(() => FlutterError.onError = origOnError);
    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hinto Muna'), findsOneWidget);
    expect(find.text('Hinto muna.'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Fake GCash'), findsOneWidget);
    expect(find.text('Parcel'), findsOneWidget);
    expect(find.text('Prize'), findsOneWidget);

    // 1-tap Fake GCash sample chip routes straight to ResultScreen.
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();

    expect(bridge.lastSharedPngBytes, isNotNull);
    expect(bridge.lastSharedPngBytes!.length, greaterThan(8));
    expect(bridge.lastSharedCaption, contains('Hinto Muna'));
    expect(bridge.lastSharedCaption, isNot(contains('gcash-verify.xyz')));

    // Tap "Mag-check ng Iba" to return cleanly to CheckScreen with cleared input.
    final checkAnother = find.text('Mag-check ng Iba');
    await tester.scrollUntilVisible(
      checkAnother,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(checkAnother);
    await tester.pumpAndSettle();

    expect(find.text('Hinto muna.'), findsOneWidget);
  });

  testWidgets('Manual text + live impersonation toggle + History confirm delete + Matuto',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    final origOnError = FlutterError.onError;
    final captured = <String>[];
    FlutterError.onError = (d) { captured.add(d.toString()); origOnError?.call(d); };
    addTearDown(() => FlutterError.onError = origOnError);
    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await tester.pumpAndSettle();

    // Enter a legitimate-looking message first (should score Low < 20).
    await tester.enterText(
      find.byType(TextField),
      'Ma, nasa bahay na ako. Dala ko na ulam natin.',
    );
    await tester.pumpAndSettle();

    final analyzeBtn = find.text('Suriin ang Text');
    await tester.scrollUntilVisible(
      analyzeBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(analyzeBtn);
    await tester.pumpAndSettle();

    expect(find.text('Walang obvious na red flag'), findsAtLeastNWidgets(1));

    // Toggle live sender-impersonation switch on ResultScreen (+30 -> Medium!).
    final impersonationToggle =
        find.text('Nagpapanggap na opisyal / random number');
    await tester.scrollUntilVisible(
      impersonationToggle,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(impersonationToggle);
    await tester.pumpAndSettle();

    expect(find.text('May kahina-hinala'), findsAtLeastNWidgets(1));

    // Navigate back to shell, open History & Matuto tab.
    await tester.tap(find.text('Bumalik'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('History / Matuto'));
    await tester.pumpAndSettle();

    expect(find.text('History at Matuto'), findsOneWidget);
    expect(find.text('1 na-save sa device mo'), findsOneWidget);

    // Tap "Burahin Lahat" -> ConfirmModal must appear before deleting.
    await tester.tap(find.text('Burahin Lahat'));
    await tester.pumpAndSettle();
    expect(find.text('Burahin lahat ng history?'), findsOneWidget);

    // Cancel first: item must remain.
    await tester.tap(find.text('Kanselahin'));
    await tester.pumpAndSettle();
    expect(find.text('1 na-save sa device mo'), findsOneWidget);

    // Confirm delete: transitions to designed empty state.
    await tester.tap(find.text('Burahin Lahat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Burahin Lahat').last);
    await tester.pumpAndSettle();
    expect(find.text('Wala pang na-check na text'), findsOneWidget);

    // Switch to Matuto segment: Big-Text, PH Scams, Hotlines, Creator credit.
    await tester.tap(find.text('Matuto'));
    await tester.pumpAndSettle();

    expect(find.text('Malaking Letra (Big-Text Mode)'), findsOneWidget);
    expect(find.text('Mga Karaniwang Scam sa Pilipinas'), findsOneWidget);

    // Toggle Big-Text mode and confirm persistence.
    await tester.tap(find.text('Malaking Letra (Big-Text Mode)'));
    await tester.pumpAndSettle();
    final savedSettings = await store.loadSettings();
    expect(savedSettings.bigTextMode, isTrue);

    // Scroll to verify offline hotlines and creator footer.
    final ciccFinder = find.text('CICC Inter-Agency Response Center');
    await tester.scrollUntilVisible(
      ciccFinder,
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(ciccFinder, findsOneWidget);

    final creatorFinder = find.textContaining('Raphael Dale Ogbac');
    await tester.scrollUntilVisible(
      creatorFinder,
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(creatorFinder, findsOneWidget);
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

    final origOnError = FlutterError.onError;
    final captured = <String>[];
    FlutterError.onError = (d) { captured.add(d.toString()); origOnError?.call(d); };
    addTearDown(() => FlutterError.onError = origOnError);
    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await tester.pumpAndSettle();

    // Cold-start shared text should route straight to ResultScreen with High risk.
    expect(find.text('Resulta ng Check'), findsOneWidget);
    expect(find.text('Mataas ang red flags'), findsAtLeastNWidgets(1));
    expect(find.text('Galing sa Share'), findsOneWidget);

    // Warm-start share event replaces result with newly shared text.
    bridge.emitWarmShare('Hello po, meeting natin bukas 9am sa office.');
    await tester.pumpAndSettle();

    expect(find.text('Walang obvious na red flag'), findsAtLeastNWidgets(1));
    expect(find.text('Galing sa Share'), findsOneWidget);
  });

  testWidgets('200% OS font scaling + Big-Text mode renders without overflow on 360px phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(const AppSettings(bigTextMode: true));
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 780),
          textScaler: TextScaler.linear(2.0),
        ),
        child: HintoMunaApp(
          analyzer: analyzer,
          store: store,
          androidBridge: bridge,
          warningCardRenderer: const _FastCardRenderer(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Hinto muna.'), findsOneWidget);

    // Trigger sample scam and verify ResultScreen at 200% scale has zero overflow.
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Mataas ang red flags'), findsAtLeastNWidgets(1));
  });
}
