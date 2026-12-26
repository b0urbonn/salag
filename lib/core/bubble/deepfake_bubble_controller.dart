import 'package:flutter/foundation.dart';

import '../platform/android_bridge.dart';
import '../pro/pro_entitlement.dart';

/// Visibility state of the native floating bubble overlay.
enum BubbleVisibility { visible, hidden }

/// What the user wants to happen when they tap "Start detection" on the
/// expanded bubble toolbar.
enum BubbleStartAction {
  /// Free quota remains (or Lifetime active) — proceed to start Call Guard.
  startScan,

  /// Free daily quota exhausted — route to the Guardia Lifetime paywall first.
  showPaywall,

  /// Overlay permission missing or feature unavailable — do nothing natively.
  unavailable,
}

/// Pure-Dart state machine backing the Deepfake floating bubble feature.
///
/// The actual overlay window, drag/snap, and toolbar live in the native
/// `GuardiaBubbleService`; this controller mirrors the persisted state
/// (enabled / hidden / expanded), syncs it over the method channel, and owns
/// the quota-gated "Start detection" decision so it can be unit-tested
/// without a device.
///
/// SYSTEM_ALERT_WINDOW is only ever used for this user-initiated overlay —
/// no ads, no touch interception of other apps' content, no background
/// capture. Every state change is explicit and reversible from Settings.
class DeepfakeBubbleController extends ChangeNotifier {
  DeepfakeBubbleController({
    required AndroidBridge bridge,
    ProEntitlement? proEntitlement,
  })  : _bridge = bridge,
        _pro = proEntitlement ?? ProEntitlement.instance;

  final AndroidBridge _bridge;
  final ProEntitlement _pro;

  bool _enabled = false;
  bool _hidden = false;
  bool _expanded = false;
  bool _hasOverlayPermission = false;
  bool _busy = false;
  bool _loaded = false;
  bool _disposed = false;

  bool get enabled => _enabled;
  bool get hidden => _hidden;
  bool get expanded => _expanded;
  bool get hasOverlayPermission => _hasOverlayPermission;
  bool get busy => _busy;
  bool get loaded => _loaded;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Bubble can only be interacted with when enabled, not hidden, and the
  /// overlay permission is still granted.
  bool get isInteractive => _enabled && !_hidden && _hasOverlayPermission;

  /// Loads the native-persisted state. A revoked overlay permission marks the
  /// feature unavailable but never force-disables the stored preference —
  /// Settings shows a clear "permission required" state instead.
  Future<void> refresh() async {
    final status = await _bridge.getBubbleStatus();
    if (_disposed) return;
    _enabled = status.enabled;
    _hidden = status.hidden;
    _hasOverlayPermission = status.hasOverlayPermission;
    if (!_hasOverlayPermission) {
      _expanded = false;
    }
    _loaded = true;
    notifyListeners();
  }

  /// Enables the bubble. Caller must have already collected the prominent
  /// disclosure and the SYSTEM_ALERT_WINDOW grant; the bridge still
  /// re-validates natively and returns false when unavailable.
  Future<bool> enable() async {
    if (_disposed || _busy) return false;
    _busy = true;
    notifyListeners();
    try {
      final ok = await _bridge.setBubbleEnabled(true);
      if (_disposed) return false;
      if (ok) {
        _enabled = true;
        _hidden = false;
        _expanded = false;
        _hasOverlayPermission = true;
      } else {
        await refresh();
        if (_disposed) return false;
      }
      return ok;
    } finally {
      if (!_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> disable() async {
    if (_disposed || _busy) return;
    _busy = true;
    notifyListeners();
    try {
      await _bridge.setBubbleEnabled(false);
      if (_disposed) return;
      _enabled = false;
      _hidden = false;
      _expanded = false;
    } finally {
      if (!_disposed) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  /// Hides the bubble overlay but keeps the feature enabled — restorable
  /// from Settings or the persistent notification's "Show bubble" action.
  Future<void> hide() async {
    if (_disposed || !isInteractive) return;
    final ok = await _bridge.setBubbleHidden(true);
    if (_disposed || !ok) return;
    _hidden = true;
    _expanded = false;
    notifyListeners();
  }

  Future<void> showBubble() async {
    if (_disposed || !_enabled || !_hasOverlayPermission) return;
    final ok = await _bridge.setBubbleHidden(false);
    if (_disposed || !ok) return;
    _hidden = false;
    notifyListeners();
  }

  /// Toolbar expand/collapse state machine. Expand requires an interactive
  /// bubble; collapse is always allowed (tap bubble again or tap outside).
  void expand() {
    if (_disposed || !isInteractive || _expanded) return;
    _expanded = true;
    notifyListeners();
  }

  void collapse() {
    if (_disposed || !_expanded) return;
    _expanded = false;
    notifyListeners();
  }

  void toggleExpanded() {
    if (_expanded) {
      collapse();
    } else {
      expand();
    }
  }

  /// Called when the overlay permission is found revoked while the feature
  /// was enabled — collapses the toolbar and surfaces the unavailable state
  /// without silently re-enabling anything.
  void handlePermissionRevoked() {
    if (_disposed) return;
    _hasOverlayPermission = false;
    _expanded = false;
    notifyListeners();
  }

  /// Quota gate for the bubble's "Start detection" action. Reuses the exact
  /// same [ProEntitlement.canUseDeepfake] rules as the in-app Call Guard
  /// flow — free tier is 10 sessions/day, Guardia Lifetime is unlimited.
  /// MediaProjection consent still happens per-session inside the app; this
  /// only decides whether scanning may start at all.
  Future<BubbleStartAction> resolveStartAction() async {
    if (_disposed || !isInteractive) return BubbleStartAction.unavailable;
    final pro = _pro;
    if (!pro.isPro) {
      await pro.refreshDeepfakeQuota();
      if (_disposed) return BubbleStartAction.unavailable;
    }
    return pro.canUseDeepfake
        ? BubbleStartAction.startScan
        : BubbleStartAction.showPaywall;
  }
}
