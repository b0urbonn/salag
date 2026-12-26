// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/core/ai/guardia_ai_models.dart';
import 'package:hinto_muna/core/models/alert_models.dart';
import 'package:hinto_muna/core/models/call_block_models.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/models/web_guard_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/pro/pro_entitlement.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/screens/alerts_screen.dart';
import 'package:hinto_muna/screens/guardia_chat_screen.dart';
import 'package:hinto_muna/theme/app_theme.dart';
import 'package:hinto_muna/widgets/pixel_icon.dart';

class _SidebarFakeBridge extends AndroidBridge {
  int resetCalls = 0;

  @override
  Future<bool> llmIsModelLoaded() async => false;

  @override
  Future<LlmDeviceInfo> llmGetDeviceInfo() async => const LlmDeviceInfo(
        totalMemoryBytes: 8 * 1024 * 1024 * 1024,
        availableMemoryBytes: 4 * 1024 * 1024 * 1024,
        availableDiskBytes: 20 * 1024 * 1024 * 1024,
        supportsNpu: false,
      );

  @override
  Future<bool> llmResetConversation() async {
    resetCalls++;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProEntitlement.instance.debugReset();
  });

  tearDown(() {
    ProEntitlement.instance.debugReset();
  });

  group('Alert models & stable Web Guard IDs', () {
    test('prepending new Web Guard logs preserves existing alert IDs and excludes low-risk items',
        () {
      final t1 = DateTime(2026, 12, 26, 10, 0);
      final t2 = DateTime(2026, 12, 26, 10, 5);
      final log1 = WebGuardLogEntry(
        domain: 'evil-pop.xyz',
        reason: 'malvertising',
        timestamp: t1,
      );
      final log2 = WebGuardLogEntry(
        domain: 'scatter88.bet',
        reason: 'gambling',
        timestamp: t2,
      );

      final before = buildUnifiedAlerts(
        smsAlerts: const [],
        scanHistory: [
          AnalysisResult(
            id: 'low_1',
            originalText: 'Hi mom',
            senderImpersonationConfirmed: false,
            score: 0,
            rawScore: 0,
            riskLevel: RiskLevel.low,
            flags: const [],
            actionSteps: const [],
            detectedUrls: const [],
            analyzedAt: t1,
            rulesVersion: '2.1.0',
            source: 'manual',
          ),
        ],
        callGuardHistory: [
          CallGuardHistoryEntry(
            id: 'nat_1',
            source: 'live_call',
            verdict: 'natural',
            syntheticPercent: 4,
            faceDeepfakePercent: 2,
            aiVideoPercent: 2,
            realPercent: 96,
            framesAnalyzed: 3,
            faceDetected: true,
            latencyMs: 35,
            timestamp: t1,
          ),
        ],
        blockedCalls: [
          BlockedCallLogEntry(
            id: 'ok_call',
            number: '09171234567',
            reason: 'Incoming call',
            timestamp: t1,
            wasBlocked: false,
          ),
        ],
        webGuardLogs: [log1],
        isTaglish: false,
      );

      expect(before.length, 1);
      final firstId = before.first.id;

      // Prepend a newer log at index 0 -> existing log's ID must remain identical!
      final after = buildUnifiedAlerts(
        smsAlerts: const [],
        scanHistory: const [],
        callGuardHistory: const [],
        blockedCalls: const [],
        webGuardLogs: [log2, log1],
        isTaglish: false,
      );
      expect(after.length, 2);
      expect(after.any((a) => a.id == firstId), isTrue);
      expect(countUnreadAlerts(after), 2);
      expect(countUnreadAlerts(after, lastSeenAt: t1), 1);
    });

    testWidgets('AlertsScreen uses valid flipped arrow-right Back icon and filters categories cleanly',
        (tester) async {
      final now = DateTime(2026, 12, 26, 12, 0);
      final alerts = buildUnifiedAlerts(
        smsAlerts: [
          NativeSmsAlertRecord(
            id: 'sms_1',
            sender: '+639171234567',
            displaySender: '+639171234567',
            body: 'GCash verify at gcash-verify.xyz',
            timestamp: now,
            score: 90,
            level: 'high',
            reasons: const ['Lookalike domain'],
          ),
        ],
        scanHistory: const [],
        callGuardHistory: [
          CallGuardHistoryEntry(
            id: 'df_1',
            source: 'live_call',
            verdict: 'deepfake_alert',
            syntheticPercent: 88,
            faceDeepfakePercent: 84,
            aiVideoPercent: 72,
            realPercent: 12,
            framesAnalyzed: 5,
            faceDetected: true,
            latencyMs: 55,
            timestamp: now.subtract(const Duration(minutes: 1)),
          ),
        ],
        blockedCalls: const [],
        webGuardLogs: const [],
        isTaglish: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forId(AppThemeId.sage),
          home: AlertsScreen(
            settings: const AppSettings(onboardingCompleted: true),
            alerts: alerts,
            readAlertIds: const {},
            seenWatermarkMs: 0,
            onMarkAllRead: () {},
            onInspectAlert: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Back button must use arrow-right with flipX (never missing 'arrow-left')
      final backIcons = tester
          .widgetList<PixelIcon>(find.byType(PixelIcon))
          .where((p) => p.name == 'arrow-right' && p.flipX)
          .toList();
      expect(backIcons, isNotEmpty);
      expect(
        tester
            .widgetList<PixelIcon>(find.byType(PixelIcon))
            .where((p) => p.name == 'arrow-left'),
        isEmpty,
      );

      // Filtering to Deepfake hides the SMS alert
      await tester.tap(find.text('Deepfake').first);
      await tester.pumpAndSettle();
      expect(find.text('88% AI'), findsOneWidget);
      expect(find.textContaining('+639171234567'), findsNothing);
    });
  });

  group('GuardiaChatScreen sidebar drawer, RAM donut & Taglish copy', () {
    testWidgets('renders sidebar RAM donut, corrected Taglish label, New Chat & 200% scale cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = LocalStore();
      final bridge = _SidebarFakeBridge();
      addTearDown(bridge.dispose);

      await store.upsertChatConversation(
        GuardiaChatConversation(
          id: 'conv_saved_1',
          title: 'GCash verify link check',
          updatedAt: DateTime(2026, 12, 26, 11, 0),
          messages: [
            GuardiaChatMessage(
              id: 'u1',
              isUser: true,
              text: 'GCash verify link check',
              createdAt: DateTime(2026, 12, 26, 11, 0),
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forId(AppThemeId.sage),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(2.0),
            ),
            child: GuardiaChatScreen(
              settings: const AppSettings(
                language: AppLanguage.taglish,
                onboardingCompleted: true,
              ),
              aiConfig: const GuardiaAiConfig(),
              onUpdateAiConfig: (_) {},
              store: store,
              androidBridge: bridge,
              analyzer: null,
              onOpenAnalysisResult: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open sidebar drawer
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();

      expect(find.text('MEMORY NG DEVICE'), findsOneWidget);
      expect(find.text('4.0 / 8.0 GB'), findsOneWidget);
      expect(find.text('MGA NAKARAANG CHAT'), findsOneWidget);
      expect(find.text('MGA KAKASING CHAT'), findsNothing);
      expect(find.text('Bagong Chat'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap New Chat -> resets conversation and closes drawer
      await tester.tap(find.text('Bagong Chat'));
      await tester.pumpAndSettle();
      expect(bridge.resetCalls, greaterThanOrEqualTo(1));
    });
  });
}
