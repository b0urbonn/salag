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
import 'package:hinto_muna/screens/sms_thread_screen.dart';
import 'package:hinto_muna/widgets/bantay_mascot.dart';
import 'package:hinto_muna/widgets/floating_pill_nav.dart';

class _FakeAndroidBridge extends AndroidBridge {
  _FakeAndroidBridge({
    this.initialSharedText,
    this.initialSmsTarget,
    this.smsStatus = const SmsGuardStatus(),
    List<SmsThreadSummary>? threads,
    Map<String, List<SmsChatMessage>>? threadMessages,
  })  : _threads = List<SmsThreadSummary>.from(threads ?? const []),
        _threadMessages = {
          for (final entry in (threadMessages ?? const {}).entries)
            entry.key: List<SmsChatMessage>.from(entry.value),
        };

  String? initialSharedText;
  String? initialSmsTarget;
  SmsGuardStatus smsStatus;
  final List<SmsThreadSummary> _threads;
  final Map<String, List<SmsChatMessage>> _threadMessages;

  final StreamController<String> _shareController =
      StreamController<String>.broadcast();
  final StreamController<LiveSmsAlert> _smsController =
      StreamController<LiveSmsAlert>.broadcast();

  Uint8List? lastSharedPngBytes;
  String? lastSharedCaption;
  final List<({String address, String body})> sentMessages = [];
  final List<String> deletedMessageIds = [];
  final List<String> deletedThreads = [];
  final List<String> markedReadThreads = [];

  void emitWarmShare(String text) {
    _shareController.add(text);
  }

  @override
  Stream<String> get incomingSharedTextStream => _shareController.stream;

  @override
  Stream<LiveSmsAlert> get liveSmsEventStream => _smsController.stream;

  @override
  Future<String?> consumeInitialSharedText() async {
    final value = initialSharedText;
    initialSharedText = null;
    return value;
  }

  @override
  Future<String?> consumeInitialSmsTarget() async {
    final value = initialSmsTarget;
    initialSmsTarget = null;
    return value;
  }

  @override
  Future<SmsGuardStatus> getSmsStatus() async => smsStatus;

  @override
  Future<SmsGuardStatus> requestSmsPermissions() async => smsStatus;

  @override
  Future<SmsGuardStatus> requestDefaultSmsRole() async => smsStatus;

  @override
  Future<List<SmsThreadSummary>> loadSmsThreads() async {
    return List<SmsThreadSummary>.from(_threads);
  }

  @override
  Future<List<SmsChatMessage>> loadSmsThreadMessages(String address) async {
    return List<SmsChatMessage>.from(_threadMessages[address.trim()] ?? const []);
  }

  @override
  Future<List<SmsContact>> loadContacts() async => const [];

  @override
  Future<bool> markThreadRead(String address) async {
    markedReadThreads.add(address.trim());
    return true;
  }

  @override
  Future<bool> deleteSmsMessage(String messageId) async {
    deletedMessageIds.add(messageId);
    for (final list in _threadMessages.values) {
      list.removeWhere((m) => m.id == messageId);
    }
    return true;
  }

  @override
  Future<bool> deleteSmsThread(String address) async {
    final key = address.trim();
    deletedThreads.add(key);
    _threads.removeWhere((t) => t.address.trim() == key);
    _threadMessages.remove(key);
    return true;
  }

  @override
  Future<bool> sendSms({required String address, required String body}) async {
    final key = address.trim();
    final trimmedBody = body.trim();
    sentMessages.add((address: key, body: trimmedBody));
    final sentMsg = SmsChatMessage(
      id: 'sent_${sentMessages.length}',
      address: key,
      body: trimmedBody,
      timestamp: DateTime.now(),
      isIncoming: false,
    );
    _threadMessages.putIfAbsent(key, () => []).add(sentMsg);
    return true;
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
    _smsController.close();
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

  testWidgets(
      '3-step English onboarding switches theme, scans sample, and enters main shell',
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

  testWidgets(
      '5-tab flow: Check -> Fake GCash Result -> Share Card -> History -> Learn -> Settings',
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

    // Check screen + full 5-tab bar
    expect(find.text('Hinto Muna'), findsOneWidget);
    expect(find.text('Fake GCash'), findsOneWidget);
    expect(_navTab('Check'), findsOneWidget);
    expect(_navTab('Messages'), findsOneWidget);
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
      find.text('Second opinion only — verify in the official app.'),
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

    // Tab 2: Dedicated History tab with filter & confirm clear
    await tester.tap(_navTab('History'));
    await _settleFrames(tester);
    expect(find.text('Clear all'), findsOneWidget);
    await tester.tap(find.text('Clear all'));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Clear all').last);
    await _settleFrames(tester, ms: 350);
    expect(find.text('No checks yet'), findsOneWidget);

    // Tab 3: Dedicated Learn tab (PH Scams + Official Hotlines)
    await tester.tap(_navTab('Learn'));
    await _settleFrames(tester);
    expect(find.text('COMMON PH SCAMS'), findsOneWidget);

    // Tab 4: Dedicated Settings tab (SMS Auto-Guard + Themes + English/Taglish live switch)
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
    expect(_navTab('SMS'), findsOneWidget);
  });

  testWidgets(
      'Standalone Messages tab shows scam badge & clean BDO row, stays separate from History, opens SmsThreadScreen, and sends real reply',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );

    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    const fakeGcashAddr = '+639171112222';
    const fakeGcashBody =
        'GCash Alert: Your account will be suspended today. Verify at gcash-verify.xyz and send your 6-digit OTP.';
    const legitBdoBody =
        'Your BDO Online OTP is 482910. Never share your OTP with anyone.';

    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
        hasNotificationPermission: true,
        hasContactsPermission: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 101,
          address: fakeGcashAddr,
          contactName: 'GCash Promo',
          body: fakeGcashBody,
          timestamp: now,
          isIncoming: true,
          isRead: false,
          messageCount: 2,
          unreadCount: 1,
        ),
        SmsThreadSummary(
          threadId: 102,
          address: 'BDO',
          contactName: 'BDO Unibank',
          body: legitBdoBody,
          timestamp: now.subtract(const Duration(hours: 2)),
          isIncoming: true,
          isRead: true,
          messageCount: 1,
          unreadCount: 0,
        ),
      ],
      threadMessages: {
        fakeGcashAddr: [
          SmsChatMessage(
            id: 'msg_old_clean',
            address: fakeGcashAddr,
            body: 'Hello po, kamusta kayo?',
            timestamp: yesterday,
            isIncoming: true,
          ),
          SmsChatMessage(
            id: 'msg_scam_today',
            address: fakeGcashAddr,
            body: fakeGcashBody,
            timestamp: now,
            isIncoming: true,
          ),
        ],
        'BDO': [
          SmsChatMessage(
            id: 'msg_bdo_otp',
            address: 'BDO',
            body: legitBdoBody,
            timestamp: now.subtract(const Duration(hours: 2)),
            isIncoming: true,
          ),
        ],
      },
    );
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

    // 1. Open standalone Messages tab
    await tester.tap(_navTab('Messages'));
    await _settleFrames(tester);

    expect(find.text('GCash Promo'), findsOneWidget);
    expect(find.text('SCAM'), findsOneWidget);
    expect(find.text('BDO Unibank'), findsOneWidget);

    // 2. Verify History tab is 100% separate (ZERO SMS messages in History)
    await tester.tap(_navTab('History'));
    await _settleFrames(tester);
    expect(find.text('No checks yet'), findsOneWidget);
    expect(find.text('GCash Promo'), findsNothing);
    expect(find.text('BDO Unibank'), findsNothing);

    // 3. Return to Messages and open SmsThreadScreen for Fake GCash thread
    await tester.tap(_navTab('Messages'));
    await _settleFrames(tester);
    await tester.tap(find.text('GCash Promo'));
    await _settleFrames(tester);

    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(find.text('GCash Promo'), findsOneWidget);
    expect(find.text(fakeGcashAddr), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.textContaining('HIGH SCAM RISK'), findsOneWidget);
    expect(find.text('Inspect Red Flags & Link X-Ray →'), findsOneWidget);
    expect(bridge.markedReadThreads, contains(fakeGcashAddr));

    // Clean incoming bubble has ZERO noisy footer bar
    expect(find.text('View scan details'), findsNothing);

    // 4. Tap 1-tap Inspect Red Flags & Link X-Ray -> opens ResultScreen
    await tester.tap(find.text('Inspect Red Flags & Link X-Ray →'));
    await _settleFrames(tester);
    expect(find.text('Scan Result'), findsOneWidget);
    expect(find.text('LINK X-RAY'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await _settleFrames(tester);
    expect(find.byType(SmsThreadScreen), findsOneWidget);

    // 5. Verify automatic SMS character counter chip (> 120 chars & multi-SMS)
    final composer = find.byType(TextField);
    await tester.enterText(composer, 'A' * 145);
    await tester.pump();
    expect(find.text('145/160 · 1 SMS'), findsOneWidget);

    await tester.enterText(composer, 'A' * 205);
    await tester.pump();
    expect(find.text('205 · 2 SMS'), findsOneWidget);

    // 6. Send a real SMS reply via AndroidBridge.sendSms
    await tester.enterText(composer, 'Stop texting this scam.');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Send SMS'));
    await _settleFrames(tester, ms: 650);

    expect(bridge.sentMessages.length, 1);
    expect(bridge.sentMessages.first.address, fakeGcashAddr);
    expect(bridge.sentMessages.first.body, 'Stop texting this scam.');
    expect(find.text('Stop texting this scam.'), findsOneWidget);
    expect(find.textContaining('· SMS'), findsOneWidget);

    // 7. Long-press clean bubble -> action sheet -> Delete message
    await tester.ensureVisible(find.text('Hello po, kamusta kayo?'));
    await _settleFrames(tester, ms: 200);
    await tester.longPress(find.text('Hello po, kamusta kayo?'));
    await _settleFrames(tester, ms: 350);
    expect(find.text('Copy text'), findsOneWidget);
    expect(find.text('Scan with Hinto Muna'), findsOneWidget);
    expect(find.text('Delete message'), findsOneWidget);

    await tester.tap(find.text('Delete message'));
    await _settleFrames(tester, ms: 350);
    expect(bridge.deletedMessageIds, contains('msg_old_clean'));
    expect(find.text('Hello po, kamusta kayo?'), findsNothing);
  });

  testWidgets(
      'Cold-start and warm-start Android Share intake opens ResultScreen directly',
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

  testWidgets(
      'Cold-start sms: deep link switches to Messages tab and opens SmsThreadScreen directly',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final now = DateTime.now();
    const targetAddr = '+639179998888';

    final bridge = _FakeAndroidBridge(
      initialSmsTarget: targetAddr,
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
        hasContactsPermission: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 201,
          address: targetAddr,
          contactName: 'Nanay Josie',
          body: 'Nak, nasa bahay na ba kayo?',
          timestamp: now,
          isIncoming: true,
          isRead: true,
          messageCount: 1,
        ),
      ],
      threadMessages: {
        targetAddr: [
          SmsChatMessage(
            id: 'msg_nanay_1',
            address: targetAddr,
            body: 'Nak, nasa bahay na ba kayo?',
            timestamp: now,
            isIncoming: true,
          ),
        ],
      },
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

    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(find.text('Nanay Josie'), findsOneWidget);
    expect(find.text(targetAddr), findsOneWidget);
    expect(find.text('Nak, nasa bahay na ba kayo?'), findsOneWidget);

    // Popping back reveals Messages tab (Tab 1)
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);
    expect(find.byType(SmsThreadScreen), findsNothing);
    expect(find.text('Messages'), findsAtLeastNWidgets(1));
  });

  testWidgets(
      '200% OS font scaling + Big-Text mode renders without overflow across all 5 tabs and SmsThreadScreen',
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

    final now = DateTime.now();
    const scamAddr = '+639171112222';
    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 301,
          address: scamAddr,
          contactName: 'GCash Promo',
          body: 'GCash Alert: verify at gcash-verify.xyz and send OTP now!',
          timestamp: now,
          isIncoming: true,
          isRead: false,
          messageCount: 1,
          unreadCount: 1,
        ),
      ],
      threadMessages: {
        scamAddr: [
          SmsChatMessage(
            id: 'msg_scale_1',
            address: scamAddr,
            body: 'GCash Alert: verify at gcash-verify.xyz and send OTP now!',
            timestamp: now,
            isIncoming: true,
          ),
          SmsChatMessage(
            id: 'msg_scale_2',
            address: scamAddr,
            body: 'Not clicking that link.',
            timestamp: now,
            isIncoming: false,
          ),
        ],
      },
    );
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

    for (final tab in ['Messages', 'History', 'Learn', 'Settings', 'Check']) {
      await tester.tap(_navTab(tab));
      await _settleFrames(tester, ms: 250);
      final err = tester.takeException();
      expect(
        err,
        isNull,
        reason: 'Overflow on tab $tab: ${err is FlutterError ? err.toStringDeep() : err}',
      );
    }

    // Also open SmsThreadScreen under 200% scaling
    await tester.tap(_navTab('Messages'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('GCash Promo'));
    await _settleFrames(tester, ms: 300);
    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow on SmsThreadScreen');
  });
}
