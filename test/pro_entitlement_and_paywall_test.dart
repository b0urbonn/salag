import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/pro/pro_entitlement.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/screens/pro_paywall_screen.dart';
import 'package:hinto_muna/theme/app_theme.dart';

class _FakeProBillingClient implements ProBillingClient {
  bool available = true;
  bool launchResult = true;
  bool throwOnQuery = false;
  bool throwOnBuy = false;
  bool throwOnRestore = false;
  List<ProductDetails> products = <ProductDetails>[
    ProductDetails(
      id: ProEntitlement.productId,
      title: 'Guardia Lifetime',
      description: 'One-time unlock',
      price: '₱499',
      rawPrice: 499.0,
      currencyCode: 'PHP',
    ),
  ];
  List<String> notFoundIDs = const <String>[];

  final StreamController<List<PurchaseDetails>> controller =
      StreamController<List<PurchaseDetails>>.broadcast();
  final List<PurchaseDetails> completedPurchases = <PurchaseDetails>[];
  int restoreCalls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => controller.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    if (throwOnQuery) throw StateError('query failed');
    return ProductDetailsResponse(
      productDetails: products,
      notFoundIDs: notFoundIDs,
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    if (throwOnBuy) throw StateError('buy failed');
    return launchResult;
  }

  @override
  Future<void> restorePurchases() async {
    restoreCalls++;
    if (throwOnRestore) throw StateError('restore failed');
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    completedPurchases.add(purchase);
  }

  Future<void> close() => controller.close();
}

PurchaseDetails _makePurchase({
  String productID = ProEntitlement.productId,
  required PurchaseStatus status,
  bool pendingComplete = true,
  IAPError? error,
}) {
  final details = PurchaseDetails(
    purchaseID: 'order_${status.name}',
    productID: productID,
    verificationData: PurchaseVerificationData(
      localVerificationData: 'local',
      serverVerificationData: 'server',
      source: 'google_play',
    ),
    transactionDate: DateTime(2026, 12, 26).millisecondsSinceEpoch.toString(),
    status: status,
  );
  details.pendingCompletePurchase = pendingComplete;
  details.error = error;
  return details;
}

AnalysisResult _makeScan(int idx) => AnalysisResult(
      id: 'scan_$idx',
      originalText: 'Sample text $idx',
      senderImpersonationConfirmed: false,
      score: 10,
      rawScore: 10,
      riskLevel: RiskLevel.low,
      flags: const [],
      actionSteps: const [],
      detectedUrls: const [],
      analyzedAt: DateTime(2026, 12, 26, 12, 0, idx % 60),
      rulesVersion: '2.1.0',
      source: 'manual',
    );

CallGuardHistoryEntry _makeCallGuardScan(int idx) => CallGuardHistoryEntry(
      id: 'cg_$idx',
      source: 'photo',
      verdict: 'natural',
      syntheticPercent: 5,
      faceDeepfakePercent: 3,
      aiVideoPercent: 2,
      realPercent: 95,
      framesAnalyzed: 3,
      faceDetected: true,
      latencyMs: 42,
      timestamp: DateTime(2026, 12, 26, 12, 0, idx % 60),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeProBillingClient billing;
  late DateTime fakeNow;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    billing = _FakeProBillingClient();
    fakeNow = DateTime(2026, 12, 26, 10, 0);
    ProEntitlement.instance.debugReset(
      billingClient: billing,
      nowProvider: () => fakeNow,
      restoreTimeout: const Duration(milliseconds: 80),
    );
  });

  tearDown(() async {
    ProEntitlement.instance.debugReset();
    await billing.close();
  });

  group('ProEntitlement & Play Billing state machine', () {
    test('Play defaults locked; Direct edition auto-unlocks without Play Billing',
        () async {
      final pro = ProEntitlement.instance;
      await pro.ensureBillingInitialized();
      expect(pro.isPro, isFalse);
      expect(pro.isDirectEdition, isFalse);
      expect(pro.storeAvailable, isTrue);
      expect(pro.priceLabel, '₱499');

      // Reset to Direct edition -> auto-unlocked, Play Billing skipped.
      billing.available = false;
      pro.debugReset(
        billingClient: billing,
        nowProvider: () => fakeNow,
        isDirectEdition: true,
      );
      await pro.ensureBillingInitialized();
      expect(pro.isDirectEdition, isTrue);
      expect(pro.isPro, isTrue);
      expect(pro.storeAvailable, isFalse);
      expect(pro.deepfakeQuotaExhausted, isFalse);
    });

    test('Deepfake daily quota enforces 10 free/day, rolls over next day, and is no-op for Pro',
        () async {
      final pro = ProEntitlement.instance;
      await pro.ensureInitialized();
      expect(pro.deepfakeUsesToday, 0);
      expect(pro.deepfakeRemainingToday, 10);
      expect(pro.canUseDeepfake, isTrue);

      for (var i = 0; i < 10; i++) {
        await pro.recordDeepfakeUse();
      }
      expect(pro.deepfakeUsesToday, 10);
      expect(pro.deepfakeRemainingToday, 0);
      expect(pro.canUseDeepfake, isFalse);
      expect(pro.deepfakeQuotaExhausted, isTrue);

      // Next calendar day resets automatically.
      fakeNow = DateTime(2026, 12, 27, 8, 0);
      expect(pro.deepfakeUsesToday, 0);
      expect(pro.deepfakeRemainingToday, 10);
      expect(pro.canUseDeepfake, isTrue);

      // Pro bypass: recordDeepfakeUse is a no-op.
      await pro.grantLocalPro();
      await pro.recordDeepfakeUse();
      expect(pro.deepfakeUsesToday, 0);
      expect(pro.canUseDeepfake, isTrue);
    });

    test('LocalStore history caps honor free (150/100) vs in-memory Pro/Direct (1000/500)',
        () async {
      final store = LocalStore();
      // Free mode caps at 150 / 100.
      for (var i = 0; i < 155; i++) {
        await store.saveCheck(_makeScan(i));
      }
      expect((await store.loadHistory()).length, 150);

      for (var i = 0; i < 105; i++) {
        await store.saveCallGuardScan(_makeCallGuardScan(i));
      }
      expect((await store.loadCallGuardHistory()).length, 100);

      // In-memory Direct/Pro unlock (without writing unlockedPrefKey) lifts caps immediately.
      ProEntitlement.instance.configureEdition(isDirectEdition: true);
      for (var i = 155; i < 165; i++) {
        await store.saveCheck(_makeScan(i));
      }
      expect((await store.loadHistory()).length, 160);

      for (var i = 105; i < 115; i++) {
        await store.saveCallGuardScan(_makeCallGuardScan(i));
      }
      expect((await store.loadCallGuardHistory()).length, 110);
    });

    test('handles store unavailable, product not found, buy failure, pending, purchased, error, canceled & restore',
        () async {
      final pro = ProEntitlement.instance;

      // 1. Store unavailable
      billing.available = false;
      expect(await pro.purchase(), isFalse);
      expect(pro.lastError, 'store_unavailable');
      await pro.restorePurchases();
      expect(pro.lastError, 'store_unavailable');

      // 2. Product not found
      billing.available = true;
      billing.products = const [];
      billing.notFoundIDs = const [ProEntitlement.productId];
      pro.debugReset(billingClient: billing, nowProvider: () => fakeNow);
      expect(await pro.purchase(), isFalse);
      expect(pro.lastError, 'product_not_found');
      expect(pro.purchasing, isFalse);

      // 3. buyNonConsumable returns false -> purchasing resets cleanly
      billing.products = <ProductDetails>[
        ProductDetails(
          id: ProEntitlement.productId,
          title: 'Guardia Lifetime',
          description: 'One-time unlock',
          price: '₱499',
          rawPrice: 499.0,
          currencyCode: 'PHP',
        ),
      ];
      billing.notFoundIDs = const [];
      billing.launchResult = false;
      expect(await pro.purchase(), isFalse);
      expect(pro.purchasing, isFalse);
      expect(pro.lastError, 'purchase_failed');

      // 4. Successful launch -> pending (e.g. PH GCash OTC) -> error (no bogus complete if pendingComplete=false) -> purchased
      billing.launchResult = true;
      expect(await pro.purchase(), isTrue);
      expect(pro.purchasing, isTrue);

      billing.controller.add([
        _makePurchase(status: PurchaseStatus.pending, pendingComplete: false),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(pro.purchasing, isFalse);
      expect(pro.purchasePending, isTrue);
      expect(pro.isPro, isFalse);

      billing.controller.add([
        _makePurchase(
          status: PurchaseStatus.error,
          pendingComplete: false,
          error: IAPError(source: 'google_play', code: 'err', message: 'declined'),
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(pro.lastError, 'declined');
      expect(billing.completedPurchases, isEmpty);

      // Unrelated product ID ignored
      billing.controller.add([
        _makePurchase(productID: 'other_sku', status: PurchaseStatus.purchased),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(pro.isPro, isFalse);

      // Empty restore shows nothing_to_restore feedback
      await pro.restorePurchases();
      billing.controller.add(const []);
      await Future<void>.delayed(Duration.zero);
      expect(pro.restoring, isFalse);
      expect(pro.restoreMessage, 'nothing_to_restore');

      // Real purchase unlocks & completes only when pendingCompletePurchase == true
      billing.controller.add([
        _makePurchase(status: PurchaseStatus.purchased, pendingComplete: true),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(pro.isPro, isTrue);
      expect(pro.purchasing, isFalse);
      expect(pro.purchasePending, isFalse);
      expect(billing.completedPurchases.length, 1);
    });

    test('entitlement sync revokes refunded access, keeps owned/offline, watchdog unsticks declined',
        () async {
      final pro = ProEntitlement.instance;

      // Refunded/chargeback: locally unlocked, Play reports nothing owned
      // on startup sync -> Lifetime revoked and local flag cleared.
      SharedPreferences.setMockInitialValues({
        ProEntitlement.unlockedPrefKey: true,
      });
      pro.debugReset(
        billingClient: billing,
        nowProvider: () => fakeNow,
        restoreTimeout: const Duration(milliseconds: 80),
      );
      await pro.ensureBillingInitialized();
      expect(pro.isPro, isTrue); // Local cache first, sync in background.
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(billing.restoreCalls, greaterThanOrEqualTo(1));
      expect(pro.isPro, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(ProEntitlement.unlockedPrefKey), isFalse);

      // Still owned: restored purchase arrives during sync -> stays unlocked.
      SharedPreferences.setMockInitialValues({
        ProEntitlement.unlockedPrefKey: true,
      });
      pro.debugReset(
        billingClient: billing,
        nowProvider: () => fakeNow,
        restoreTimeout: const Duration(milliseconds: 80),
      );
      await pro.ensureBillingInitialized();
      billing.controller.add([
        _makePurchase(status: PurchaseStatus.restored, pendingComplete: false),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(pro.isPro, isTrue);

      // Inconclusive (billing error/offline): access is never revoked.
      billing.throwOnRestore = true;
      SharedPreferences.setMockInitialValues({
        ProEntitlement.unlockedPrefKey: true,
      });
      pro.debugReset(
        billingClient: billing,
        nowProvider: () => fakeNow,
        restoreTimeout: const Duration(milliseconds: 80),
      );
      await pro.ensureBillingInitialized();
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(pro.isPro, isTrue);
      billing.throwOnRestore = false;

      // Declined instrument with no stream event: watchdog resets
      // purchasing instead of sticking on Processing forever.
      SharedPreferences.setMockInitialValues({});
      pro.debugReset(
        billingClient: billing,
        nowProvider: () => fakeNow,
        restoreTimeout: const Duration(milliseconds: 80),
        purchaseWatchdogTimeout: const Duration(milliseconds: 80),
      );
      expect(await pro.purchase(), isTrue);
      expect(pro.purchasing, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 160));
      expect(pro.purchasing, isFalse);
      expect(pro.lastError, 'purchase_failed');
      expect(pro.isPro, isFalse);
    });
  });

  group('ProPaywallScreen flavor accuracy, Taglish copy & 200% font scale', () {
    testWidgets('Play hides Direct-only Web Guard Filterlists; Direct shows it; Taglish copy is accurate',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forId(AppThemeId.sage),
          home: const ProPaywallScreen(
            isTaglish: true,
            isDirectEditionOverride: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Play flavor MUST NOT advertise Direct-only online filterlists
      expect(find.text('Web Guard Filterlists'), findsNothing);
      expect(find.text('Deepfake Call Guard'), findsOneWidget);
      expect(find.text('On-Device AI Brains'), findsOneWidget);
      expect(find.text('Adware Cleaner'), findsOneWidget);
      expect(find.text('Extended History'), findsOneWidget);

      // Corrected Taglish tagline ("Sa'yo", never "Kanila") & localized Deepfake subtitle
      expect(find.text("Isang beses lang. Sa'yo na forever."), findsOneWidget);
      expect(find.textContaining('Kanila'), findsNothing);
      expect(find.textContaining('10 libre bawat araw'), findsOneWidget);

      // Direct flavor override shows Web Guard Filterlists
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forId(AppThemeId.sage),
          home: const ProPaywallScreen(
            isTaglish: false,
            isDirectEditionOverride: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Web Guard Filterlists'), findsOneWidget);
    });

    testWidgets('renders cleanly at 200% font scale with error & pending banners and auto-pops once on unlock',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ProEntitlement.instance.purchasePending = true;
      ProEntitlement.instance.lastError = 'store_unavailable';

      bool? poppedResult;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.forId(AppThemeId.gabi),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      poppedResult = await showProPaywall(ctx, isTaglish: true);
                    },
                    child: const Text('Open Paywall'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Paywall'));
      await tester.pumpAndSettle();
      expect(find.byType(ProPaywallScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Double notification on unlock must pop only once (leaving host route intact)
      ProEntitlement.instance.debugSetUnlocked(true);
      ProEntitlement.instance.debugSetUnlocked(true);
      await tester.pumpAndSettle();

      expect(poppedResult, isTrue);
      expect(find.text('Open Paywall'), findsOneWidget);
      expect(find.byType(ProPaywallScreen), findsNothing);
    });
  });
}
