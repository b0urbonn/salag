// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/core/bubble/deepfake_bubble_controller.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/pro/pro_entitlement.dart';
import 'package:hinto_muna/screens/settings_screen.dart';
import 'package:hinto_muna/theme/app_theme.dart';
import 'package:hinto_muna/widgets/bubble_disclosure_dialog.dart';

class _FakeBubbleBridge extends AndroidBridge {
  BubbleStatus status = const BubbleStatus();
  bool overlayPermissionResult = true;
  int enableCalls = 0;
  int disableCalls = 0;
  int hiddenCalls = 0;
  bool hiddenValue = false;
  String? initialBubbleNav;
  int consumeInitialBubbleNavCalls = 0;

  @override
  Future<BubbleStatus> getBubbleStatus() async => status;

  @override
  Future<bool> setBubbleEnabled(bool enabled) async {
    if (enabled) {
      enableCalls++;
      if (!overlayPermissionResult) return false;
      status = BubbleStatus(
        enabled: true,
        hidden: false,
        hasOverlayPermission: true,
      );
      return true;
    }
    disableCalls++;
    status = const BubbleStatus(hasOverlayPermission: true);
    return true;
  }

  @override
  Future<bool> setBubbleHidden(bool hidden) async {
    hiddenCalls++;
    hiddenValue = hidden;
    status = BubbleStatus(
      enabled: status.enabled,
      hidden: hidden,
      hasOverlayPermission: status.hasOverlayPermission,
    );
    return true;
  }

  @override
  Future<bool> requestOverlayPermission() async => overlayPermissionResult;

  @override
  Future<String?> consumeInitialBubbleNav() async {
    consumeInitialBubbleNavCalls++;
    final value = initialBubbleNav;
    initialBubbleNav = null;
    return value;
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

  group('DeepfakeBubbleController state machine', () {
    test('starts disabled and not interactive', () async {
      final bridge = _FakeBubbleBridge();
      final controller = DeepfakeBubbleController(bridge: bridge);
      expect(controller.enabled, isFalse);
      expect(controller.isInteractive, isFalse);
      controller.dispose();
    });

    test('refresh loads native-persisted status', () async {
      final bridge = _FakeBubbleBridge()
        ..status = const BubbleStatus(
          enabled: true,
          hidden: false,
          hasOverlayPermission: true,
        );
      final controller = DeepfakeBubbleController(bridge: bridge);
      await controller.refresh();
      expect(controller.enabled, isTrue);
      expect(controller.isInteractive, isTrue);
      expect(controller.hidden, isFalse);
      controller.dispose();
    });

    test('expand/collapse only when interactive', () async {
      final bridge = _FakeBubbleBridge()
        ..status = const BubbleStatus(
          enabled: true,
          hidden: false,
          hasOverlayPermission: true,
        );
      final controller = DeepfakeBubbleController(bridge: bridge);
      await controller.refresh();

      controller.expand();
      expect(controller.expanded, isTrue);
      controller.collapse();
      expect(controller.expanded, isFalse);

      // Hidden bubble cannot expand.
      await controller.hide();
      expect(controller.hidden, isTrue);
      expect(controller.isInteractive, isFalse);
      controller.expand();
      expect(controller.expanded, isFalse);
      controller.dispose();
    });

    test('hide/show round-trips through bridge', () async {
      final bridge = _FakeBubbleBridge()
        ..status = const BubbleStatus(
          enabled: true,
          hidden: false,
          hasOverlayPermission: true,
        );
      final controller = DeepfakeBubbleController(bridge: bridge);
      await controller.refresh();
      await controller.hide();
      expect(controller.hidden, isTrue);
      expect(bridge.hiddenValue, isTrue);
      await controller.showBubble();
      expect(controller.hidden, isFalse);
      expect(bridge.hiddenValue, isFalse);
      controller.dispose();
    });

    test('enable succeeds only when native accepts', () async {
      final okBridge = _FakeBubbleBridge();
      final ok = DeepfakeBubbleController(bridge: okBridge);
      expect(await ok.enable(), isTrue);
      expect(ok.enabled, isTrue);
      expect(okBridge.enableCalls, 1);
      ok.dispose();

      final deniedBridge = _FakeBubbleBridge()..overlayPermissionResult = false;
      final denied = DeepfakeBubbleController(bridge: deniedBridge);
      expect(await denied.enable(), isFalse);
      expect(denied.enabled, isFalse);
      denied.dispose();
    });

    test('permission revoked collapses toolbar and marks unavailable',
        () async {
      final bridge = _FakeBubbleBridge()
        ..status = const BubbleStatus(
          enabled: true,
          hidden: false,
          hasOverlayPermission: true,
        );
      final controller = DeepfakeBubbleController(bridge: bridge);
      await controller.refresh();
      controller.expand();
      expect(controller.expanded, isTrue);

      // Simulate Android revoking "Appear on top" while enabled.
      bridge.status = const BubbleStatus(
        enabled: true,
        hidden: false,
        hasOverlayPermission: false,
      );
      await controller.refresh();
      expect(controller.hasOverlayPermission, isFalse);
      expect(controller.isInteractive, isFalse);
      expect(controller.expanded, isFalse);

      controller.handlePermissionRevoked();
      expect(controller.isInteractive, isFalse);
      controller.dispose();
    });
  });

  group('DeepfakeBubbleController quota gating', () {
    Future<DeepfakeBubbleController> interactiveController(
      _FakeBubbleBridge bridge,
    ) async {
      bridge.status = const BubbleStatus(
        enabled: true,
        hidden: false,
        hasOverlayPermission: true,
      );
      final controller = DeepfakeBubbleController(bridge: bridge);
      await controller.refresh();
      return controller;
    }

    test('unavailable when bubble not interactive', () async {
      final controller =
          DeepfakeBubbleController(bridge: _FakeBubbleBridge());
      expect(
        await controller.resolveStartAction(),
        BubbleStartAction.unavailable,
      );
      controller.dispose();
    });

    test('free tier with quota remaining -> startScan', () async {
      final pro = ProEntitlement.instance;
      pro.debugReset();
      pro.debugResetDeepfakeQuota();
      final controller = await interactiveController(_FakeBubbleBridge());
      expect(await controller.resolveStartAction(), BubbleStartAction.startScan);
      controller.dispose();
    });

    test('Guardia Lifetime -> startScan regardless of daily count',
        () async {
      final pro = ProEntitlement.instance;
      pro.debugReset();
      pro.debugSetUnlocked(true);
      for (var i = 0; i < ProEntitlement.deepfakeDailyCapFree + 2; i++) {
        await pro.recordDeepfakeUse();
      }
      final controller = await interactiveController(_FakeBubbleBridge());
      expect(await controller.resolveStartAction(), BubbleStartAction.startScan);
      controller.dispose();
    });

    test('free quota exhausted -> showPaywall', () async {
      final pro = ProEntitlement.instance;
      pro.debugReset();
      pro.debugResetDeepfakeQuota();
      for (var i = 0; i < ProEntitlement.deepfakeDailyCapFree; i++) {
        await pro.recordDeepfakeUse();
      }
      final controller = await interactiveController(_FakeBubbleBridge());
      expect(
        await controller.resolveStartAction(),
        BubbleStartAction.showPaywall,
      );
      controller.dispose();
    });
  });

  group('Settings Floating Bubble toggle flow', () {
    Future<void> pumpSettings(
      WidgetTester tester,
      _FakeBubbleBridge bridge,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: SettingsScreen(
            settings: const AppSettings(
              onboardingCompleted: true,
              scanAnimationEnabled: false,
            ),
            history: const [],
            onUpdateSettings: (_) {},
            onClearHistory: () {},
            onReplayOnboarding: () {},
            androidBridge: bridge,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('disclosure gates enable; decline leaves feature off',
        (tester) async {
      final bridge = _FakeBubbleBridge();
      await pumpSettings(tester, bridge);

      await tester.tap(find.text('Configure Protection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Floating Bubble (Deepfake)'));
      await tester.pumpAndSettle();

      // Prominent disclosure must appear before any permission request.
      expect(find.text('PRIVACY DISCLOSURE'), findsOneWidget);
      expect(bridge.enableCalls, 0);

      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(bridge.enableCalls, 0);
      expect(bridge.status.enabled, isFalse);
    });

    testWidgets('consent + overlay grant enables the bubble', (tester) async {
      final bridge = _FakeBubbleBridge();
      await pumpSettings(tester, bridge);

      await tester.tap(find.text('Configure Protection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Floating Bubble (Deepfake)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enable Bubble'));
      await tester.pumpAndSettle();

      expect(bridge.enableCalls, 1);
      expect(find.text('On'), findsWidgets);
    });

    testWidgets('overlay permission denied shows snackbar, stays off',
        (tester) async {
      final bridge = _FakeBubbleBridge()..overlayPermissionResult = false;
      await pumpSettings(tester, bridge);

      await tester.tap(find.text('Configure Protection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Floating Bubble (Deepfake)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enable Bubble'));
      await tester.pumpAndSettle();

      expect(bridge.enableCalls, 0);
      expect(find.textContaining('Appear on top'), findsOneWidget);
    });

    testWidgets('enabled bubble row tap hides it', (tester) async {
      final bridge = _FakeBubbleBridge()
        ..status = const BubbleStatus(
          enabled: true,
          hidden: false,
          hasOverlayPermission: true,
        );
      await pumpSettings(tester, bridge);

      await tester.tap(find.text('Configure Protection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Floating Bubble (Deepfake)'));
      await tester.pumpAndSettle();

      // Enabled path hides instead of showing disclosure.
      expect(find.text('PRIVACY DISCLOSURE'), findsNothing);
      expect(bridge.hiddenCalls, 1);
      expect(bridge.hiddenValue, isTrue);
    });

    testWidgets('enabled bubble can be disabled from Settings Turn off pill',
        (tester) async {
      final bridge = _FakeBubbleBridge()
        ..status = const BubbleStatus(
          enabled: true,
          hidden: false,
          hasOverlayPermission: true,
        );
      await pumpSettings(tester, bridge);

      await tester.tap(find.text('Configure Protection'));
      await tester.pumpAndSettle();
      expect(find.text('Turn off'), findsOneWidget);

      await tester.tap(find.text('Turn off'));
      await tester.pumpAndSettle();

      expect(bridge.disableCalls, 1);
      expect(bridge.hiddenCalls, 0);
      expect(bridge.status.enabled, isFalse);
      expect(find.text('Off'), findsWidgets);
      expect(find.text('Turn off'), findsNothing);
    });

    testWidgets(
        'revoked overlay permission shows warning chip and re-requests on tap',
        (tester) async {
      final bridge = _FakeBubbleBridge()
        ..status = const BubbleStatus(
          enabled: true,
          hidden: false,
          hasOverlayPermission: false,
        )
        ..overlayPermissionResult = true;
      await pumpSettings(tester, bridge);

      await tester.tap(find.text('Configure Protection'));
      await tester.pumpAndSettle();
      expect(find.text('Permission needed'), findsOneWidget);

      await tester.tap(find.text('Floating Bubble (Deepfake)'));
      await tester.pumpAndSettle();

      expect(bridge.hiddenCalls, 0);
      expect(bridge.enableCalls, 1);
      expect(find.text('On'), findsWidgets);
    });
  });

  group('Bubble disclosure dialog', () {
    testWidgets('renders Taglish copy and returns consent', (tester) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showBubbleDisclosureDialog(
                      context: context,
                      isTaglish: true,
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('PAHAYAG SA PRIVACY'), findsOneWidget);
      expect(find.text('Payagan ang Bubble'), findsOneWidget);
      expect(find.text('Hindi muna'), findsOneWidget);

      await tester.tap(find.text('Payagan ang Bubble'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });
  });
}
