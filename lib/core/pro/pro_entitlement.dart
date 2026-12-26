import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstraction over [InAppPurchase] so Play Billing flows can be tested
/// deterministically without hitting live Google Play Services.
abstract class ProBillingClient {
  Future<bool> isAvailable();
  Stream<List<PurchaseDetails>> get purchaseStream;
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers);
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam});
  Future<void> restorePurchases();
  Future<void> completePurchase(PurchaseDetails purchase);
}

class _PlayBillingClient implements ProBillingClient {
  const _PlayBillingClient();

  @override
  Future<bool> isAvailable() => InAppPurchase.instance.isAvailable();

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      InAppPurchase.instance.purchaseStream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) =>
      InAppPurchase.instance.queryProductDetails(identifiers);

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) =>
      InAppPurchase.instance.buyNonConsumable(purchaseParam: purchaseParam);

  @override
  Future<void> restorePurchases() => InAppPurchase.instance.restorePurchases();

  @override
  Future<void> completePurchase(PurchaseDetails purchase) =>
      InAppPurchase.instance.completePurchase(purchase);
}

/// Guardia Lifetime entitlement — one-time non-consumable unlock via Play Billing.
///
/// Product ID must match the in-app product created in Play Console
/// (Monetize -> Products -> In-app products): `guardia_lifetime_unlock`.
///
/// Direct Edition sideloaded APKs (`BuildConfig.DISTRIBUTION_CHANNEL == "direct"`)
/// unlock Guardia Lifetime automatically without Play Billing.
/// Owner build flag: `--dart-define=GUARDIA_PRO_OWNER=true`.
class ProEntitlement extends ChangeNotifier {
  ProEntitlement._();

  static final ProEntitlement instance = ProEntitlement._();

  static const String productId = 'guardia_lifetime_unlock';
  static const String unlockedPrefKey = 'guardia_lifetime_unlocked_v1';
  static const bool _ownerMode = bool.fromEnvironment('GUARDIA_PRO_OWNER');

  static const int historyCapFree = 150;
  static const int historyCapPro = 1000;
  static const int callGuardHistoryCapFree = 100;
  static const int callGuardHistoryCapPro = 500;

  /// Free-tier Deepfake Call Guard allowance: scan sessions per calendar day.
  /// Lifetime unlock removes the cap entirely.
  static const int deepfakeDailyCapFree = 10;
  static const String _deepfakeDayPrefKey = 'guardia_deepfake_day_v1';
  static const String _deepfakeCountPrefKey = 'guardia_deepfake_count_v1';

  ProBillingClient _billing = const _PlayBillingClient();
  DateTime Function() _nowProvider = DateTime.now;
  Duration _restoreTimeout = const Duration(seconds: 4);
  Duration _purchaseWatchdogTimeout = const Duration(seconds: 60);

  bool _unlocked = false;
  bool _isDirectEdition = false;
  Future<void>? _localInitFuture;
  Future<void>? _billingInitFuture;
  bool storeAvailable = false;
  bool purchasing = false;
  bool purchasePending = false;
  bool restoring = false;
  String? priceLabel;
  String? lastError;
  String? restoreMessage;

  int _deepfakeUses = 0;
  String _deepfakeDay = '';

  Timer? _restoreTimer;
  Timer? _syncTimer;
  Timer? _purchaseWatchdog;
  bool _syncing = false;
  bool _ownedSeenInQuery = false;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  /// True on the GitHub/website Direct Edition APK (no Google Play Billing).
  bool get isDirectEdition => _isDirectEdition;

  /// True when Guardia Lifetime is unlocked (via Play purchase, Direct edition,
  /// or owner build flag).
  bool get isPro => _unlocked || _isDirectEdition || _ownerMode;

  String get _todayKey {
    final now = _nowProvider();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  void _rollDeepfakeDay() {
    final today = _todayKey;
    if (_deepfakeDay != today) {
      _deepfakeDay = today;
      _deepfakeUses = 0;
    }
  }

  /// Deepfake scan sessions consumed today (live start or photo scan).
  int get deepfakeUsesToday {
    _rollDeepfakeDay();
    return _deepfakeUses;
  }

  int get deepfakeRemainingToday {
    if (isPro) return deepfakeDailyCapFree;
    final left = deepfakeDailyCapFree - deepfakeUsesToday;
    return left < 0 ? 0 : left;
  }

  bool get canUseDeepfake => isPro || deepfakeUsesToday < deepfakeDailyCapFree;

  /// True when a free user has used up today's Deepfake allowance.
  bool get deepfakeQuotaExhausted => !canUseDeepfake;

  /// Reloads the daily Deepfake quota from SharedPreferences so increments
  /// written natively (e.g. from GuardiaBubbleService) are reflected before
  /// gating or incrementing in Dart.
  Future<void> refreshDeepfakeQuota() async {
    await ensureInitialized();
    if (isPro) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      try {
        await prefs.reload();
      } catch (_) {}
      final prevDay = _deepfakeDay;
      final prevUses = _deepfakeUses;
      final diskDay = prefs.getString(_deepfakeDayPrefKey);
      final diskUses = prefs.getInt(_deepfakeCountPrefKey);
      if (diskDay != null) {
        _deepfakeDay = diskDay;
        _deepfakeUses = diskUses ?? 0;
      }
      _rollDeepfakeDay();
      if (_deepfakeDay != prevDay || _deepfakeUses != prevUses) {
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Counts one Deepfake scan session against the free daily quota.
  /// No-op for Lifetime users.
  Future<void> recordDeepfakeUse() async {
    if (isPro) return;
    await refreshDeepfakeQuota();
    if (isPro) return;
    _rollDeepfakeDay();
    _deepfakeUses++;
    notifyListeners();
    await _persistDeepfakeQuota(_deepfakeDay, _deepfakeUses);
  }

  Future<void> _persistDeepfakeQuota(String day, int uses) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_deepfakeDayPrefKey, day);
      await prefs.setInt(_deepfakeCountPrefKey, uses);
    } catch (_) {}
  }

  /// Updates whether this runtime is the Direct Edition APK.
  /// Direct Edition unlocks Guardia Lifetime automatically and skips Play Billing.
  void configureEdition({required bool isDirectEdition}) {
    if (_isDirectEdition == isDirectEdition) return;
    _isDirectEdition = isDirectEdition;
    if (isDirectEdition) {
      purchasing = false;
      purchasePending = false;
      restoring = false;
      lastError = null;
      restoreMessage = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _restoreTimer?.cancel();
    _syncTimer?.cancel();
    _purchaseWatchdog?.cancel();
    unawaited(_purchaseSub?.cancel());
    super.dispose();
  }

  /// Loads local cached entitlement + daily Deepfake quota immediately (never
  /// blocks app startup on Play Billing IPC), and starts Play Billing warm-up
  /// in the background on Play builds.
  Future<void> ensureInitialized({bool? isDirectEdition}) {
    if (isDirectEdition != null) {
      configureEdition(isDirectEdition: isDirectEdition);
    }
    return _localInitFuture ??= _runLocalInitialize();
  }

  /// Ensures Play Billing availability & localized product price have been
  /// queried. Awaited automatically by [purchase] and [restorePurchases].
  Future<void> ensureBillingInitialized() async {
    await ensureInitialized();
    if (_isDirectEdition) return;
    await (_billingInitFuture ??= _runBillingInitialize());
  }

  Future<void> _runLocalInitialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _unlocked =
          _unlocked || _ownerMode || (prefs.getBool(unlockedPrefKey) ?? false);
      _deepfakeDay = prefs.getString(_deepfakeDayPrefKey) ?? '';
      _deepfakeUses = prefs.getInt(_deepfakeCountPrefKey) ?? 0;
      _rollDeepfakeDay();
    } catch (_) {
      _unlocked = _unlocked || _ownerMode;
    }
    notifyListeners();

    if (!_isDirectEdition) {
      unawaited(_billingInitFuture ??= _runBillingInitialize());
    }
  }

  Future<void> _runBillingInitialize() async {
    if (_isDirectEdition) return;
    try {
      if (!await _billing.isAvailable()) return;
      storeAvailable = true;
      await _purchaseSub?.cancel();
      _purchaseSub = _billing.purchaseStream.listen(
        _onPurchases,
        onError: (_) {
          purchasing = false;
          restoring = false;
          _restoreTimer?.cancel();
          lastError = 'purchase_failed';
          notifyListeners();
        },
      );
      await _refreshPrice();
      // Entitlement sync: a locally unlocked Play build must still own the
      // product on Google Play. Refunded/chargeback/cancelled orders lose
      // Lifetime access on next launch. Inconclusive checks keep access.
      if (_unlocked && !_ownerMode) {
        unawaited(syncEntitlement());
      }
    } catch (_) {
      // Play Billing unavailable (tests, non-Play devices) — Pro stays locked,
      // paywall shows localized fallback.
    }
    notifyListeners();
  }

  Future<void> _refreshPrice() async {
    try {
      final response = await _billing.queryProductDetails(<String>{productId});
      final details = response.productDetails;
      if (details.isNotEmpty) {
        priceLabel = details.first.price;
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Starts the purchase flow. Returns true only when the store accepted the
  /// request — the actual unlock arrives asynchronously via the purchase
  /// stream and flips [isPro].
  Future<bool> purchase() async {
    await ensureBillingInitialized();
    if (isPro) return true;
    lastError = null;
    restoreMessage = null;
    purchasePending = false;
    if (!storeAvailable) {
      lastError = 'store_unavailable';
      notifyListeners();
      return false;
    }

    purchasing = true;
    notifyListeners();
    try {
      final response = await _billing.queryProductDetails(<String>{productId});
      final details = response.productDetails;
      if (details.isEmpty) {
        purchasing = false;
        lastError = response.notFoundIDs.isEmpty
            ? 'product_unavailable'
            : 'product_not_found';
        notifyListeners();
        return false;
      }

      final product = details.first;
      priceLabel = product.price;
      notifyListeners();

      final launched = await _billing.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
      if (!launched) {
        purchasing = false;
        lastError = 'purchase_failed';
        notifyListeners();
      } else {
        // Watchdog: declined/cancelled test instruments (and some Play
        // billing flows) never emit a purchase-stream event, which would
        // leave the paywall stuck on "Processing..." forever. Reset the
        // busy state; a late genuine purchase event still unlocks.
        _purchaseWatchdog?.cancel();
        _purchaseWatchdog = Timer(_purchaseWatchdogTimeout, () {
          if (!purchasing) return;
          purchasing = false;
          lastError = 'purchase_failed';
          notifyListeners();
        });
      }
      return launched;
    } catch (_) {
      purchasing = false;
      lastError = 'purchase_failed';
      notifyListeners();
      return false;
    }
  }

  /// Silent entitlement sync with Google Play. If this device is locally
  /// unlocked but Play no longer reports [productId] as owned (refunded,
  /// chargeback, cancelled order, or a different Play account signed in),
  /// Lifetime access is revoked and the local flag is cleared — Restore
  /// purchase brings it back on the correct account. Offline/billing errors
  /// and pending payments are inconclusive and never revoke access.
  /// Direct Edition and owner builds never sync.
  Future<void> syncEntitlement() async {
    if (_isDirectEdition || _ownerMode || !_unlocked) return;
    if (!storeAvailable || _syncing || restoring || purchasing) return;
    _syncing = true;
    _ownedSeenInQuery = false;
    try {
      await _billing.restorePurchases();
    } catch (_) {
      _syncing = false;
      return;
    }
    if (!_syncing) return; // Owned purchase already arrived via stream.
    _syncTimer?.cancel();
    _syncTimer = Timer(_restoreTimeout, () {
      _syncing = false;
      if (!_ownedSeenInQuery && _unlocked) {
        _setUnlocked(false);
      }
    });
  }

  Future<void> restorePurchases() async {
    await ensureBillingInitialized();
    if (_isDirectEdition || _ownerMode) {
      restoreMessage = 'restored';
      notifyListeners();
      return;
    }
    lastError = null;
    restoreMessage = null;
    if (!storeAvailable) {
      lastError = 'store_unavailable';
      notifyListeners();
      return;
    }
    restoring = true;
    _ownedSeenInQuery = false;
    notifyListeners();
    _restoreTimer?.cancel();
    _restoreTimer = Timer(_restoreTimeout, () {
      if (!restoring) return;
      restoring = false;
      // A silent timeout is inconclusive (offline/flaky billing): access is
      // kept. Only an actual empty/unmatched store batch revokes Lifetime.
      if (!_ownedSeenInQuery && !_unlocked) {
        restoreMessage = 'nothing_to_restore';
      }
      notifyListeners();
    });
    try {
      await _billing.restorePurchases();
    } catch (_) {
      _restoreTimer?.cancel();
      restoring = false;
      lastError = 'restore_failed';
      notifyListeners();
    }
  }

  /// Local unlock without Play purchase — used in debug/developer builds only.
  /// Persists to prefs so it survives restarts on this device.
  Future<void> grantLocalPro() async {
    _unlocked = true;
    purchasing = false;
    purchasePending = false;
    restoring = false;
    _restoreTimer?.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(unlockedPrefKey, true);
    } catch (_) {}
    notifyListeners();
  }

  void _setUnlocked(bool value, {bool fromRestore = false}) {
    _unlocked = value;
    purchasing = false;
    purchasePending = false;
    restoring = false;
    _restoreTimer?.cancel();
    lastError = null;
    if (value && fromRestore) {
      restoreMessage = 'restored';
    }
    notifyListeners();
    unawaited(_persistUnlocked(value));
  }

  Future<void> _persistUnlocked(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(unlockedPrefKey, value);
    } catch (_) {}
  }

  void _onPurchases(List<PurchaseDetails> purchases) {
    if (purchases.isEmpty && restoring) {
      _restoreTimer?.cancel();
      restoring = false;
      if (_unlocked && !_isDirectEdition && !_ownerMode) {
        _setUnlocked(false);
      }
      restoreMessage = 'nothing_to_restore';
      notifyListeners();
      return;
    }

    var matched = false;
    for (final purchase in purchases) {
      if (purchase.productID != productId) continue;
      matched = true;
      _purchaseWatchdog?.cancel();
      switch (purchase.status) {
        case PurchaseStatus.purchased:
          _ownedSeenInQuery = true;
          _syncing = false;
          _syncTimer?.cancel();
          _setUnlocked(true);
          if (purchase.pendingCompletePurchase) {
            unawaited(_safeComplete(purchase));
          }
        case PurchaseStatus.restored:
          _ownedSeenInQuery = true;
          _syncing = false;
          _syncTimer?.cancel();
          _setUnlocked(true, fromRestore: true);
          if (purchase.pendingCompletePurchase) {
            unawaited(_safeComplete(purchase));
          }
        case PurchaseStatus.pending:
          // A pending payment is inconclusive: never let the sync/restore
          // timers revoke access while Play is still deciding.
          _syncing = false;
          _syncTimer?.cancel();
          purchasing = false;
          purchasePending = true;
          lastError = null;
          notifyListeners();
        case PurchaseStatus.error:
          // Billing error during sync is inconclusive: never revoke.
          _syncing = false;
          _syncTimer?.cancel();
          purchasing = false;
          purchasePending = false;
          restoring = false;
          _restoreTimer?.cancel();
          lastError = purchase.error?.message ?? 'purchase_failed';
          notifyListeners();
          if (purchase.pendingCompletePurchase) {
            unawaited(_safeComplete(purchase));
          }
        case PurchaseStatus.canceled:
          purchasing = false;
          purchasePending = false;
          lastError = null;
          notifyListeners();
          if (purchase.pendingCompletePurchase) {
            unawaited(_safeComplete(purchase));
          }
      }
    }

    if (!matched && restoring) {
      _restoreTimer?.cancel();
      restoring = false;
      if (_unlocked && !_isDirectEdition && !_ownerMode) {
        _setUnlocked(false);
      }
      restoreMessage = 'nothing_to_restore';
      notifyListeners();
    }
  }

  Future<void> _safeComplete(PurchaseDetails purchase) async {
    try {
      await _billing.completePurchase(purchase);
    } catch (_) {}
  }

  @visibleForTesting
  void debugSetUnlocked(bool value) {
    _unlocked = value;
    notifyListeners();
  }

  @visibleForTesting
  void debugResetDeepfakeQuota() {
    _deepfakeDay = _todayKey;
    _deepfakeUses = 0;
    unawaited(_persistDeepfakeQuota(_deepfakeDay, 0));
    notifyListeners();
  }

  @visibleForTesting
  void debugReset({
    ProBillingClient? billingClient,
    DateTime Function()? nowProvider,
    Duration? restoreTimeout,
    Duration? purchaseWatchdogTimeout,
    bool isDirectEdition = false,
  }) {
    _restoreTimer?.cancel();
    _restoreTimer = null;
    _syncTimer?.cancel();
    _syncTimer = null;
    _purchaseWatchdog?.cancel();
    _purchaseWatchdog = null;
    _syncing = false;
    _ownedSeenInQuery = false;
    unawaited(_purchaseSub?.cancel());
    _purchaseSub = null;
    _billing = billingClient ?? const _PlayBillingClient();
    _nowProvider = nowProvider ?? DateTime.now;
    _restoreTimeout = restoreTimeout ?? const Duration(seconds: 4);
    _purchaseWatchdogTimeout =
        purchaseWatchdogTimeout ?? const Duration(seconds: 60);
    _unlocked = false;
    _isDirectEdition = isDirectEdition;
    _localInitFuture = null;
    _billingInitFuture = null;
    storeAvailable = false;
    purchasing = false;
    purchasePending = false;
    restoring = false;
    priceLabel = null;
    lastError = null;
    restoreMessage = null;
    _deepfakeUses = 0;
    _deepfakeDay = '';
    notifyListeners();
  }
}
