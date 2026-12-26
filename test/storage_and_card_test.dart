import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hinto_muna/core/card/warning_card_renderer.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<int> _pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];

AnalysisResult _makeResult({
  required String id,
  required String text,
  int score = 75,
  RiskLevel riskLevel = RiskLevel.high,
  bool impersonation = false,
  DateTime? analyzedAt,
  List<TriggeredFlag> flags = const [],
  List<String> urls = const [],
}) {
  return AnalysisResult(
    id: id,
    originalText: text,
    senderImpersonationConfirmed: impersonation,
    score: score,
    rawScore: score,
    riskLevel: riskLevel,
    flags: flags,
    actionSteps: const [
      'Huwag i-click ang kahina-hinalang link.',
      'I-verify muna sa opisyal na app.',
    ],
    detectedUrls: urls,
    rulesVersion: '1.0.0',
    analyzedAt: analyzedAt ?? DateTime(2026, 12, 23, 10, 0),
    source: 'paste',
  );
}

Future<({int width, int height})> _decodePngDimensions(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final frame = await codec.getNextFrame();
    try {
      return (width: frame.image.width, height: frame.image.height);
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<void> _loadBundledFonts() async {
  Future<void> loadFamily(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await loadFamily('InterTight', const [
    'assets/fonts/InterTight-500.ttf',
    'assets/fonts/InterTight-600.ttf',
    'assets/fonts/InterTight-700.ttf',
    'assets/fonts/InterTight-800.ttf',
  ]);
  await loadFamily('Inter', const [
    'assets/fonts/Inter-400.ttf',
    'assets/fonts/Inter-500.ttf',
    'assets/fonts/Inter-600.ttf',
    'assets/fonts/Inter-700.ttf',
  ]);
  await loadFamily('JetBrainsMono', const [
    'assets/fonts/JetBrainsMono-500.ttf',
    'assets/fonts/JetBrainsMono-600.ttf',
    'assets/fonts/JetBrainsMono-700.ttf',
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_loadBundledFonts);

  group('LocalStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('saves and loads checks in newest-first order', () async {
      final store = LocalStore();

      final first = _makeResult(
        id: 'check-1',
        text: 'First suspicious text',
        score: 35,
        riskLevel: RiskLevel.medium,
        analyzedAt: DateTime(2026, 12, 23, 8, 0),
      );
      final second = _makeResult(
        id: 'check-2',
        text: 'Second urgent OTP text',
        score: 85,
        riskLevel: RiskLevel.high,
        analyzedAt: DateTime(2026, 12, 23, 9, 0),
      );

      await store.saveCheck(first);
      final saved = await store.saveCheck(second);
      final loaded = await store.loadHistory();

      expect(saved.map((e) => e.id).toList(), ['check-2', 'check-1']);
      expect(loaded.map((e) => e.id).toList(), ['check-2', 'check-1']);
      expect(loaded.first.originalText, 'Second urgent OTP text');
      expect(loaded.last.riskLevel, RiskLevel.medium);
    });

    test(
      'deduplicates identical immediate repeats by updating id and timestamp',
      () async {
        final store = LocalStore();

        final t1 = DateTime(2026, 12, 23, 10, 0);
        final t2 = DateTime(2026, 12, 23, 10, 5);
        final t3 = DateTime(2026, 12, 23, 10, 10);

        await store.saveCheck(
          _makeResult(
            id: 'dup-1',
            text: '  GCash account suspended, send OTP now  ',
            analyzedAt: t1,
          ),
        );

        // Immediate repeat with normalized whitespace should update top entry.
        final afterRepeat = await store.saveCheck(
          _makeResult(
            id: 'dup-2',
            text: 'GCash account suspended, send OTP now',
            analyzedAt: t2,
          ),
        );

        expect(afterRepeat.length, 1);
        expect(afterRepeat.first.id, 'dup-2');
        expect(afterRepeat.first.analyzedAt, t2);

        // A different check followed by the original text is NOT an immediate repeat.
        await store.saveCheck(
          _makeResult(id: 'other-1', text: 'Parcel delivery fee link', analyzedAt: t2),
        );
        final afterNonImmediate = await store.saveCheck(
          _makeResult(
            id: 'dup-3',
            text: 'GCash account suspended, send OTP now',
            analyzedAt: t3,
          ),
        );

        expect(afterNonImmediate.map((e) => e.id).toList(), [
          'dup-3',
          'other-1',
          'dup-2',
        ]);
      },
    );

    test('caps stored history to 150 most recent checks', () async {
      final store = LocalStore();

      for (var i = 1; i <= 160; i++) {
        await store.saveCheck(
          _makeResult(
            id: 'item-$i',
            text: 'Unique message number $i',
            analyzedAt: DateTime(2026, 12, 23, 0, i),
          ),
        );
      }

      final history = await store.loadHistory();
      expect(history.length, LocalStore.maxHistoryItems);
      expect(history.first.id, 'item-160');
      expect(history.last.id, 'item-11');
    });

    test('deletes single and bulk checks and clears all history', () async {
      final store = LocalStore();

      await store.saveCheck(_makeResult(id: 'a', text: 'Alpha'));
      await store.saveCheck(_makeResult(id: 'b', text: 'Beta'));
      await store.saveCheck(_makeResult(id: 'c', text: 'Gamma'));
      await store.saveCheck(_makeResult(id: 'd', text: 'Delta'));

      final afterDelete = await store.deleteCheck('b');
      expect(afterDelete.map((e) => e.id).toList(), ['d', 'c', 'a']);

      final afterBulk = await store.deleteChecks(['d', 'a']);
      expect(afterBulk.map((e) => e.id).toList(), ['c']);

      final reloaded = await store.loadHistory();
      expect(reloaded.map((e) => e.id).toList(), ['c']);

      await store.clearHistory();
      expect(await store.loadHistory(), isEmpty);
    });

    test('persists AppSettings bigTextMode cleanly', () async {
      final store = LocalStore();

      expect((await store.loadSettings()).bigTextMode, isFalse);

      await store.saveSettings(const AppSettings(bigTextMode: true));
      expect((await store.loadSettings()).bigTextMode, isTrue);

      await store.saveSettings(const AppSettings(bigTextMode: false));
      expect((await store.loadSettings()).bigTextMode, isFalse);
    });

    test('recovers gracefully from corrupt JSON in history and settings', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        LocalStore.historyKey: '{not-valid-json[[[',
        LocalStore.settingsKey: '%%%corrupt%%%',
      });

      final store = LocalStore();

      expect(await store.loadHistory(), isEmpty);
      expect((await store.loadSettings()).bigTextMode, isFalse);

      // Wrong top-level JSON types also fail gracefully.
      SharedPreferences.setMockInitialValues(<String, Object>{
        LocalStore.historyKey: '{"unexpected": true}',
        LocalStore.callGuardHistoryKey: '{"unexpected": true}',
        LocalStore.settingsKey: '[1, 2, 3]',
      });

      expect(await store.loadHistory(), isEmpty);
      expect(await store.loadCallGuardHistory(), isEmpty);
      expect((await store.loadSettings()).bigTextMode, isFalse);
    });

    test('persists, caps (100), deletes, and clears CallGuardHistoryEntry cleanly',
        () async {
      final store = LocalStore();

      final photoEntry = CallGuardHistoryEntry(
        id: 'cg-photo-1',
        source: 'photo_scan',
        verdict: 'caution',
        syntheticPercent: 49,
        faceDeepfakePercent: 31,
        aiVideoPercent: 18,
        realPercent: 51,
        faceDetected: true,
        framesAnalyzed: 1,
        durationSeconds: 0,
        latencyMs: 56,
        timestamp: DateTime(2026, 12, 23, 10, 0),
        faceBox: const NormalizedRectBox(
          left: 0.25,
          top: 0.18,
          right: 0.65,
          bottom: 0.58,
        ),
        cropBox: const NormalizedRectBox(
          left: 0.14,
          top: 0.08,
          right: 0.76,
          bottom: 0.68,
        ),
        imageWidth: 720,
        imageHeight: 1280,
        regionLabel: 'Upper-center · 24% of frame',
        captureScope: 'Photo / Screenshot',
        previewImagePath: '/data/local/cg_photo_1.jpg',
      );
      final liveEntry = CallGuardHistoryEntry(
        id: 'cg-live-1',
        source: 'live_call',
        verdict: 'deepfake_alert',
        syntheticPercent: 78,
        faceDeepfakePercent: 64,
        aiVideoPercent: 14,
        realPercent: 22,
        faceDetected: true,
        framesAnalyzed: 38,
        durationSeconds: 42,
        latencyMs: 41,
        timestamp: DateTime(2026, 12, 23, 11, 0),
        regionLabel: 'Center · 28% of frame',
        captureScope: 'Single app (360×720)',
      );

      await store.saveCallGuardScan(photoEntry);
      final saved = await store.saveCallGuardScan(liveEntry);
      expect(saved.map((e) => e.id).toList(), ['cg-live-1', 'cg-photo-1']);

      final reloaded = await store.loadCallGuardHistory();
      expect(reloaded.length, 2);
      expect(reloaded.first.durationSeconds, 42);
      expect(reloaded.first.framesAnalyzed, 38);
      expect(reloaded.last.faceBox, photoEntry.faceBox);
      expect(reloaded.last.cropBox, photoEntry.cropBox);
      expect(reloaded.last.regionLabel, 'Upper-center · 24% of frame');
      expect(reloaded.last.previewImagePath, '/data/local/cg_photo_1.jpg');

      final afterDelete = await store.deleteCallGuardScan('cg-live-1');
      expect(afterDelete.map((e) => e.id).toList(), ['cg-photo-1']);

      await store.clearCallGuardHistory();
      expect(await store.loadCallGuardHistory(), isEmpty);

      // Verify 100-item cap
      for (var i = 1; i <= 108; i++) {
        await store.saveCallGuardScan(
          CallGuardHistoryEntry(
            id: 'cg-cap-$i',
            source: 'photo_scan',
            verdict: 'natural',
            syntheticPercent: 6,
            faceDeepfakePercent: 4,
            aiVideoPercent: 2,
            realPercent: 94,
            faceDetected: true,
            framesAnalyzed: 1,
            latencyMs: 32,
            timestamp: DateTime(2026, 12, 23, 0, i),
          ),
        );
      }
      final capped = await store.loadCallGuardHistory();
      expect(capped.length, LocalStore.maxCallGuardHistoryItems);
      expect(capped.first.id, 'cg-cap-108');
      expect(capped.last.id, 'cg-cap-9');
    });
  });

  group('WarningCardRenderer & Zero-PII Payload Invariant', () {
    const renderer = WarningCardRenderer();

    test('renders valid 1080x1350 PNGs for High, Medium, and Low risk payloads', () async {
      final payloads = <RiskLevel, WarningCardPayload>{
        RiskLevel.high: const WarningCardPayload(
          riskLevel: RiskLevel.high,
          score: 88,
          headline: 'Guardia: May red flags ang text na ito',
          riskBadgeLabel: 'Mataas ang red flags',
          redFlagBullets: [
            'Humihingi ng OTP, MPIN, o password',
            'May kahina-hinalang link na nagpapanggap na bangko',
            'Minamadali kang kumilos agad para matakot ka',
            'Nagpapanggap na opisyal mula sa random number',
          ],
          primaryWarning:
              'Huwag ibigay ang OTP, PIN, o password. Huwag i-click ang link.',
          secondaryAction:
              'I-verify muna sa opisyal na app o hotline bago mag-reply o magbayad.',
          footerNotice:
              'Walang personal data sa card na ito · Checked offline gamit ang Guardia',
        ),
        RiskLevel.medium: const WarningCardPayload(
          riskLevel: RiskLevel.medium,
          score: 36,
          headline: 'Guardia: May kahina-hinala sa text na ito',
          riskBadgeLabel: 'May kahina-hinala',
          redFlagBullets: [
            'May shortened link na nagtatago ng totoong website',
            'May binabanggit na bayarin para sa parcel o delivery',
          ],
          primaryWarning:
              'Huwag i-click ang link. Buksan mismo ang official app.',
          secondaryAction:
              'I-verify muna sa opisyal na app o hotline bago mag-reply o magbayad.',
          footerNotice:
              'Walang personal data sa card na ito · Checked offline gamit ang Guardia',
        ),
        RiskLevel.low: const WarningCardPayload(
          riskLevel: RiskLevel.low,
          score: 0,
          headline: 'Guardia: Paalala bago mag-click o magbayad',
          riskBadgeLabel: 'Walang obvious na red flag',
          redFlagBullets: [
            'Walang obvious na red flag sa offline rules',
            'Second opinion lang ito — mag-ingat pa rin sa links at bayad',
          ],
          primaryWarning:
              'Mag-ingat pa rin. I-verify muna sa opisyal na channel bago kumilos.',
          secondaryAction:
              'I-verify muna sa opisyal na app o hotline bago mag-reply o magbayad.',
          footerNotice:
              'Walang personal data sa card na ito · Checked offline gamit ang Guardia',
        ),
      };

      final renderedByLevel = <RiskLevel, Uint8List>{};

      for (final entry in payloads.entries) {
        final bytes = await renderer.renderPng(entry.value);
        expect(bytes.length, greaterThan(1024));
        expect(bytes.sublist(0, _pngSignature.length), equals(_pngSignature));

        final dims = await _decodePngDimensions(bytes);
        expect(dims.width, WarningCardRenderer.cardWidth);
        expect(dims.height, WarningCardRenderer.cardHeight);

        renderedByLevel[entry.key] = bytes;
      }

      // Distinct risk palettes & content must yield distinct PNG outputs.
      expect(
        renderedByLevel[RiskLevel.high],
        isNot(equals(renderedByLevel[RiskLevel.medium])),
      );
      expect(
        renderedByLevel[RiskLevel.medium],
        isNot(equals(renderedByLevel[RiskLevel.low])),
      );
    });

    test('strict ZERO-PII invariant on WarningCardPayload.fromResult', () async {
      const fakePhone = '09171234567';
      const fakeName = 'Juan Dela Cruz';
      const fakeDomain = 'secret-user-token.xyz';

      final sensitiveResult = _makeResult(
        id: 'pii-check-1',
        text:
            'Hi $fakeName! Tawagan si $fakePhone at i-verify sa https://$fakeDomain/otp?u=123456 para hindi ma-lock ang account mo.',
        score: 92,
        riskLevel: RiskLevel.high,
        impersonation: true,
        urls: const ['https://$fakeDomain/otp?u=123456'],
        flags: const [
          TriggeredFlag(
            ruleId: 'otp_request',
            title: 'Humihingi ng OTP o PIN',
            explanation: 'Hindi humihingi ng OTP ang lehitimong bangko.',
            weight: 45,
            iconName: 'smartphone-otp',
            safeCardLabel: 'Humihingi ng OTP, PIN, o verification code',
            matchedSnippet: 'Juan Dela Cruz 09171234567 OTP',
          ),
          TriggeredFlag(
            ruleId: 'fake_domain',
            title: 'Kahina-hinalang link',
            explanation: 'Hindi opisyal ang domain ng link.',
            weight: 40,
            iconName: 'link',
            safeCardLabel: 'May link na hindi opisyal na domain',
            matchedSnippet: 'https://secret-user-token.xyz/otp?u=123456',
          ),
        ],
      );

      final payload = WarningCardPayload.fromResult(sensitiveResult);
      final allPayloadStrings = <String>[
        payload.headline,
        payload.riskBadgeLabel,
        ...payload.redFlagBullets,
        payload.primaryWarning,
        payload.secondaryAction,
        payload.footerNotice,
      ];

      for (final field in allPayloadStrings) {
        final lower = field.toLowerCase();
        expect(lower, isNot(contains(fakePhone.toLowerCase())));
        expect(lower, isNot(contains(fakeName.toLowerCase())));
        expect(lower, isNot(contains(fakeDomain.toLowerCase())));
      }

      // Ensure the zero-PII payload also renders into a valid 1080x1350 PNG.
      final png = await renderer.renderPng(payload);
      expect(png.sublist(0, _pngSignature.length), equals(_pngSignature));
      final dims = await _decodePngDimensions(png);
      expect(dims.width, 1080);
      expect(dims.height, 1350);
    });
  });

  group('AndroidBridge', () {
    test('handles MissingPluginException safely without throwing', () async {
      final tempDir = await Directory.systemTemp.createTemp('hinto_muna_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final bridge = AndroidBridge(
        methodChannel: const MethodChannel('test.hinto_muna/missing_bridge'),
        eventChannel: const EventChannel('test.hinto_muna/missing_shared'),
        tempDirProvider: () async => tempDir,
      );
      addTearDown(bridge.dispose);

      final sub = bridge.incomingSharedTextStream.listen((_) {});
      addTearDown(sub.cancel);

      expect(await bridge.consumeInitialSharedText(), isNull);
      expect(await bridge.openDialer('1326'), isFalse);
      expect(
        await bridge.openExternalUrl('https://b0urbonn.github.io'),
        isFalse,
      );
      expect(
        await bridge.shareWarningCardPng(
          pngBytes: Uint8List.fromList(_pngSignature),
          captionText: 'Mag-ingat sa scam!',
        ),
        isFalse,
      );
    });

    test('writes PNG to warning_cards, prunes >5 files, and validates URLs/phones', () async {
      final tempDir = await Directory.systemTemp.createTemp('hinto_muna_cards_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      const channel = MethodChannel('test.hinto_muna/mock_bridge');
      final recordedCalls = <MethodCall>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        recordedCalls.add(call);
        if (call.method == 'consumeInitialSharedText') {
          return '  Shared scam text  ';
        }
        if (call.method == 'deleteSmsThreads' ||
            call.method == 'deleteSmsMessages' ||
            call.method == 'markThreadsRead') {
          return 2;
        }
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final bridge = AndroidBridge(
        methodChannel: channel,
        eventChannel: const EventChannel('test.hinto_muna/mock_shared'),
        tempDirProvider: () async => tempDir,
      );
      addTearDown(bridge.dispose);

      expect(await bridge.consumeInitialSharedText(), 'Shared scam text');

      // URL scheme allowlist check (https + mailto only)
      expect(await bridge.openExternalUrl('http://insecure.example.com'), isFalse);
      expect(await bridge.openExternalUrl('javascript:alert(1)'), isFalse);
      expect(await bridge.openExternalUrl('https://b0urbonn.github.io'), isTrue);
      expect(
        await bridge.openExternalUrl('mailto:infotech.dale03@gmail.com'),
        isTrue,
      );

      // Dialer sanitization check
      expect(await bridge.openDialer('abc'), isFalse);
      expect(await bridge.openDialer('(02) 8723-0401'), isTrue);
      final dialCall = recordedCalls.last;
      expect(dialCall.method, 'openDialer');
      expect((dialCall.arguments as Map)['phoneNumber'], '0287230401');

      // Share PNG 7 times -> directory should keep at most 5 PNG files
      for (var i = 0; i < 7; i++) {
        final ok = await bridge.shareWarningCardPng(
          pngBytes: Uint8List.fromList(<int>[..._pngSignature, i]),
          captionText: 'Warning $i',
        );
        expect(ok, isTrue);
      }

      final cardsDir = Directory('${tempDir.path}/warning_cards');
      final remaining = await cardsDir
          .list()
          .where((e) => e is File && e.path.endsWith('.png'))
          .toList();
      expect(remaining.length, lessThanOrEqualTo(5));

      // Call Guard preview cleanup methods & extended CallGuardUpdate.fromMap parsing
      expect(await bridge.deleteCallGuardPreview('/tmp/cg_1.jpg'), isTrue);
      expect(recordedCalls.last.method, 'deleteCallGuardPreview');
      expect((recordedCalls.last.arguments as Map)['path'], '/tmp/cg_1.jpg');

      expect(await bridge.clearCallGuardPreviews(), isTrue);
      expect(recordedCalls.last.method, 'clearCallGuardPreviews');

      final parsed = CallGuardUpdate.fromMap(<Object?, Object?>{
        'isRunning': true,
        'verdict': 'deepfake_alert',
        'syntheticPercent': 81,
        'faceDeepfakePercent': 68,
        'aiVideoPercent': 13,
        'realPercent': 19,
        'faceDetected': true,
        'latencyMs': 39,
        'framesAnalyzed': 14,
        'timestamp': 1766470000000,
        'faceBox': {'left': 0.2, 'top': 0.15, 'right': 0.7, 'bottom': 0.65},
        'cropBox': {'left': 0.1, 'top': 0.05, 'right': 0.8, 'bottom': 0.75},
        'imageWidth': 360,
        'imageHeight': 720,
        'regionLabel': 'Upper-center · 25% of frame',
        'captureScope': 'Single app (360×720)',
        'previewImagePath': '/data/cg_live.jpg',
        'sessionEnded': false,
      });
      expect(parsed.faceBox?.left, 0.2);
      expect(parsed.cropBox?.right, 0.8);
      expect(parsed.imageWidth, 360);
      expect(parsed.imageHeight, 720);
      expect(parsed.regionLabel, 'Upper-center · 25% of frame');
      expect(parsed.captureScope, 'Single app (360×720)');
      expect(parsed.previewImagePath, '/data/cg_live.jpg');
      expect(parsed.sessionEnded, isFalse);

      // v1.1.0 bulk SMS + Play Store + nav intent helpers
      expect(
        await bridge.deleteSmsThreads(threadIds: const [10, 20]),
        2,
      );
      expect(recordedCalls.last.method, 'deleteSmsThreads');
      expect(
        await bridge.deleteSmsMessages(const ['101', '102']),
        2,
      );
      expect(recordedCalls.last.method, 'deleteSmsMessages');
      expect(
        await bridge.markThreadsRead(threadIds: const [10, 20]),
        2,
      );
      expect(recordedCalls.last.method, 'markThreadsRead');
      expect(await bridge.openPlayStoreListing(), isTrue);
      expect(recordedCalls.last.method, 'openPlayStoreListing');
      expect(await bridge.consumeInitialOpenCallGuard(), isTrue);
      expect(recordedCalls.last.method, 'consumeInitialOpenCallGuard');

      final navCallGuard =
          NavIntentEvent.fromMap(const {'type': 'open_call_guard'});
      expect(navCallGuard.isOpenCallGuard, isTrue);
      expect(navCallGuard.isOpenSmsThread, isFalse);

      final navSms = NavIntentEvent.fromMap(
        const {'type': 'open_sms_thread', 'address': '+639171234567'},
      );
      expect(navSms.isOpenSmsThread, isTrue);
      expect(navSms.address, '+639171234567');
    });
  });
}
