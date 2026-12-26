import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/alert_models.dart';
import '../models/call_block_models.dart';
import '../models/scam_models.dart';
import '../models/web_guard_models.dart';

@immutable
class CallScreeningStatus {
  const CallScreeningStatus({
    this.available = false,
    this.isDefaultScreening = false,
  });

  final bool available;
  final bool isDefaultScreening;

  factory CallScreeningStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const CallScreeningStatus();
    return CallScreeningStatus(
      available: map['available'] == true,
      isDefaultScreening: map['isDefaultScreening'] == true,
    );
  }
}

@immutable
class CallGuardStatus {
  const CallGuardStatus({
    this.isRunning = false,
    this.hasOverlayPermission = false,
    this.modelReady = false,
  });

  final bool isRunning;
  final bool hasOverlayPermission;
  final bool modelReady;

  factory CallGuardStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const CallGuardStatus();
    return CallGuardStatus(
      isRunning: map['isRunning'] == true,
      hasOverlayPermission: map['hasOverlayPermission'] == true,
      modelReady: map['modelReady'] == true,
    );
  }
}

/// Persisted + live state of the native Deepfake floating bubble overlay.
@immutable
class BubbleStatus {
  const BubbleStatus({
    this.enabled = false,
    this.hidden = false,
    this.hasOverlayPermission = false,
  });

  final bool enabled;
  final bool hidden;
  final bool hasOverlayPermission;

  factory BubbleStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const BubbleStatus();
    return BubbleStatus(
      enabled: map['enabled'] == true,
      hidden: map['hidden'] == true,
      hasOverlayPermission: map['hasOverlayPermission'] == true,
    );
  }
}

@immutable
class CallGuardUpdate {
  const CallGuardUpdate({
    required this.isRunning,
    required this.verdict,
    required this.syntheticPercent,
    required this.faceDeepfakePercent,
    required this.aiVideoPercent,
    required this.realPercent,
    required this.faceDetected,
    required this.latencyMs,
    required this.framesAnalyzed,
    required this.timestamp,
    this.faceBox,
    this.cropBox,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.regionLabel = '',
    this.captureScope = '',
    this.previewImagePath,
    this.detectionId,
    this.detectionSnapshotPath,
    this.replacedSnapshotPath,
    this.isDetectionEvent = false,
    this.sceneCut = false,
    this.hasPersistedDetections = false,
    this.sessionEnded = false,
  });

  final bool isRunning;
  /// One of: `idle`, `no_face`, `natural`, `caution`, `deepfake_alert`.
  final String verdict;
  final int syntheticPercent;
  final int faceDeepfakePercent;
  final int aiVideoPercent;
  final int realPercent;
  final bool faceDetected;
  final int latencyMs;
  final int framesAnalyzed;
  final DateTime timestamp;
  final NormalizedRectBox? faceBox;
  final NormalizedRectBox? cropBox;
  final int imageWidth;
  final int imageHeight;
  final String regionLabel;
  final String captureScope;
  final String? previewImagePath;
  final String? detectionId;
  final String? detectionSnapshotPath;
  final String? replacedSnapshotPath;
  final bool isDetectionEvent;
  final bool sceneCut;
  final bool hasPersistedDetections;
  final bool sessionEnded;

  factory CallGuardUpdate.fromMap(Map<Object?, Object?> map) {
    final ts = (map['timestamp'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    final rawPreview = (map['previewImagePath'] as String?)?.trim();
    final rawDetId = (map['detectionId'] as String?)?.trim();
    final rawDetSnap = (map['detectionSnapshotPath'] as String?)?.trim();
    final rawReplaced = (map['replacedSnapshotPath'] as String?)?.trim();
    return CallGuardUpdate(
      isRunning: map['isRunning'] == true,
      verdict: map['verdict'] as String? ?? 'idle',
      syntheticPercent: (map['syntheticPercent'] as num?)?.toInt() ?? 0,
      faceDeepfakePercent: (map['faceDeepfakePercent'] as num?)?.toInt() ?? 0,
      aiVideoPercent: (map['aiVideoPercent'] as num?)?.toInt() ?? 0,
      realPercent: (map['realPercent'] as num?)?.toInt() ?? 0,
      faceDetected: map['faceDetected'] == true,
      latencyMs: (map['latencyMs'] as num?)?.toInt() ?? 0,
      framesAnalyzed: (map['framesAnalyzed'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
      faceBox: NormalizedRectBox.fromMap(map['faceBox']),
      cropBox: NormalizedRectBox.fromMap(map['cropBox']),
      imageWidth: (map['imageWidth'] as num?)?.toInt() ?? 0,
      imageHeight: (map['imageHeight'] as num?)?.toInt() ?? 0,
      regionLabel: (map['regionLabel'] as String? ?? '').trim(),
      captureScope: (map['captureScope'] as String? ?? '').trim(),
      previewImagePath:
          (rawPreview == null || rawPreview.isEmpty) ? null : rawPreview,
      detectionId: (rawDetId == null || rawDetId.isEmpty) ? null : rawDetId,
      detectionSnapshotPath:
          (rawDetSnap == null || rawDetSnap.isEmpty) ? null : rawDetSnap,
      replacedSnapshotPath:
          (rawReplaced == null || rawReplaced.isEmpty) ? null : rawReplaced,
      isDetectionEvent: map['isDetectionEvent'] == true,
      sceneCut: map['sceneCut'] == true,
      hasPersistedDetections: map['hasPersistedDetections'] == true,
      sessionEnded: map['sessionEnded'] == true,
    );
  }
}

@immutable
class SmsContact {
  const SmsContact({
    required this.name,
    required this.phoneNumber,
  });

  final String name;
  final String phoneNumber;

  factory SmsContact.fromMap(Map<Object?, Object?> map) {
    return SmsContact(
      name: (map['name'] as String? ?? '').trim(),
      phoneNumber: (map['phoneNumber'] as String? ?? '').trim(),
    );
  }
}

@immutable
class SmsGuardStatus {
  const SmsGuardStatus({
    this.isDefaultSms = false,
    this.hasSmsPermissions = false,
    this.canSendSms = false,
    this.hasNotificationPermission = false,
    this.hasContactsPermission = false,
    this.autoAlertEnabled = true,
  });

  final bool isDefaultSms;
  final bool hasSmsPermissions;
  final bool canSendSms;
  final bool hasNotificationPermission;
  final bool hasContactsPermission;
  final bool autoAlertEnabled;

  factory SmsGuardStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const SmsGuardStatus();
    return SmsGuardStatus(
      isDefaultSms: map['isDefaultSms'] == true,
      hasSmsPermissions: map['hasSmsPermissions'] == true,
      canSendSms: map['canSendSms'] == true,
      hasNotificationPermission: map['hasNotificationPermission'] == true,
      hasContactsPermission: map['hasContactsPermission'] == true,
      autoAlertEnabled: map['autoAlertEnabled'] != false,
    );
  }
}

@immutable
class SmsThreadSummary {
  const SmsThreadSummary({
    required this.threadId,
    required this.address,
    required this.body,
    required this.timestamp,
    required this.isIncoming,
    required this.isRead,
    required this.messageCount,
    this.unreadCount = 0,
    this.contactName,
  });

  final int threadId;
  final String address;
  final String? contactName;
  final String body;
  final DateTime timestamp;
  final bool isIncoming;
  final bool isRead;
  final int messageCount;
  final int unreadCount;

  String get displayName =>
      (contactName != null && contactName!.trim().isNotEmpty)
          ? contactName!.trim()
          : address;

  factory SmsThreadSummary.fromMap(Map<Object?, Object?> map) {
    final ts = (map['timestamp'] as num?)?.toInt() ?? 0;
    final type = (map['type'] as num?)?.toInt() ?? 1;
    final isRead = map['isRead'] != false;
    final unread = (map['unreadCount'] as num?)?.toInt() ??
        (!isRead && type == 1 ? 1 : 0);
    final rawName = (map['contactName'] as String?)?.trim();
    return SmsThreadSummary(
      threadId: (map['threadId'] as num?)?.toInt() ?? 0,
      address: (map['address'] as String? ?? 'Unknown').trim(),
      contactName: (rawName == null || rawName.isEmpty) ? null : rawName,
      body: (map['body'] as String? ?? '').trim(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
      isIncoming: type == 1,
      isRead: isRead,
      messageCount: (map['messageCount'] as num?)?.toInt() ?? 1,
      unreadCount: unread,
    );
  }
}

@immutable
class SmsChatMessage {
  const SmsChatMessage({
    required this.id,
    required this.address,
    required this.body,
    required this.timestamp,
    required this.isIncoming,
  });

  final String id;
  final String address;
  final String body;
  final DateTime timestamp;
  final bool isIncoming;

  factory SmsChatMessage.fromMap(Map<Object?, Object?> map) {
    final ts = (map['timestamp'] as num?)?.toInt() ?? 0;
    return SmsChatMessage(
      id: map['id']?.toString() ?? '',
      address: (map['address'] as String? ?? '').trim(),
      body: (map['body'] as String? ?? '').trim(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
      isIncoming: map['isIncoming'] != false,
    );
  }
}

@immutable
class LiveSmsAlert {
  const LiveSmsAlert({
    required this.sender,
    required this.body,
    required this.timestamp,
    required this.score,
    required this.level,
    this.displaySender,
  });

  final String sender;
  final String? displaySender;
  final String body;
  final DateTime timestamp;
  final int score;
  final String level;

  String get effectiveSender =>
      (displaySender != null && displaySender!.trim().isNotEmpty)
          ? displaySender!.trim()
          : sender;

  factory LiveSmsAlert.fromMap(Map<Object?, Object?> map) {
    final ts = (map['timestamp'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    final rawDisplay = (map['displaySender'] as String?)?.trim();
    return LiveSmsAlert(
      sender: (map['sender'] as String? ?? 'Unknown').trim(),
      displaySender:
          (rawDisplay == null || rawDisplay.isEmpty) ? null : rawDisplay,
      body: (map['body'] as String? ?? '').trim(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
      score: (map['score'] as num?)?.toInt() ?? 0,
      level: map['level'] as String? ?? 'low',
    );
  }
}

@immutable
class NavIntentEvent {
  const NavIntentEvent({
    required this.type,
    this.address,
    this.body,
    this.sender,
  });

  /// One of: `'open_call_guard'`, `'start_call_guard'`,
  /// `'open_call_guard_alert'`, `'open_sms_thread'`, `'inspect_sms_alert'`.
  final String type;
  final String? address;
  final String? body;
  final String? sender;

  bool get isOpenCallGuard => type == 'open_call_guard';

  /// Emitted by the floating bubble's "Start detection" toolbar action —
  /// opens Call Guard and auto-starts a scan session (quota-gated in Dart).
  bool get isStartCallGuard => type == 'start_call_guard';

  /// Emitted by the floating bubble's "Show alert result" action — opens
  /// Call Guard and surfaces the most recent detected deepfake entry.
  bool get isOpenCallGuardAlert => type == 'open_call_guard_alert';
  bool get isOpenSmsThread =>
      type == 'open_sms_thread' &&
      address != null &&
      address!.trim().isNotEmpty;
  bool get isInspectSmsAlert =>
      type == 'inspect_sms_alert' && body != null && body!.trim().isNotEmpty;

  factory NavIntentEvent.fromMap(Map<Object?, Object?> map) {
    final rawAddr = (map['address'] as String?)?.trim();
    final rawBody = (map['body'] as String?)?.trim();
    final rawSender = (map['sender'] as String?)?.trim();
    return NavIntentEvent(
      type: (map['type'] as String? ?? '').trim(),
      address: (rawAddr == null || rawAddr.isEmpty) ? null : rawAddr,
      body: (rawBody == null || rawBody.isEmpty) ? null : rawBody,
      sender: (rawSender == null || rawSender.isEmpty) ? null : rawSender,
    );
  }
}

@immutable
class LlmStreamEvent {
  const LlmStreamEvent({
    required this.type,
    required this.requestId,
    this.text = '',
    this.done = false,
    this.error,
  });

  /// Either `'partial'` or `'error'`.
  final String type;
  final String requestId;
  final String text;
  final bool done;
  final String? error;

  factory LlmStreamEvent.fromMap(Map<Object?, Object?> map) {
    return LlmStreamEvent(
      type: (map['type'] as String? ?? 'partial').trim(),
      requestId: (map['requestId'] as String? ?? '').trim(),
      text: map['text'] as String? ?? '',
      done: map['done'] == true,
      error: (map['error'] as String?)?.trim(),
    );
  }
}

@immutable
class LlmDeviceInfo {
  const LlmDeviceInfo({
    this.totalMemoryBytes = 0,
    this.availableMemoryBytes = 0,
    this.availableDiskBytes = 0,
    this.cpuCores = 4,
    this.isLowRamDevice = false,
    this.brand = '',
    this.model = '',
    this.androidVersion = '',
    this.sdkInt = 0,
    this.supportsNpu = false,
    this.nativeAvailable = false,
  });

  final int totalMemoryBytes;
  final int availableMemoryBytes;
  final int availableDiskBytes;
  final int cpuCores;
  final bool isLowRamDevice;
  final String brand;
  final String model;
  final String androidVersion;
  final int sdkInt;
  final bool supportsNpu;
  final bool nativeAvailable;

  double get totalRamGb =>
      totalMemoryBytes > 0 ? totalMemoryBytes / (1024 * 1024 * 1024) : 0;

  double get availableDiskGb =>
      availableDiskBytes > 0 ? availableDiskBytes / (1024 * 1024 * 1024) : 0;

  factory LlmDeviceInfo.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const LlmDeviceInfo();
    return LlmDeviceInfo(
      totalMemoryBytes: (map['totalMemoryBytes'] as num?)?.toInt() ?? 0,
      availableMemoryBytes: (map['availableMemoryBytes'] as num?)?.toInt() ?? 0,
      availableDiskBytes: (map['availableDiskBytes'] as num?)?.toInt() ?? 0,
      cpuCores: (map['cpuCores'] as num?)?.toInt() ?? 4,
      isLowRamDevice: map['isLowRamDevice'] == true,
      brand: (map['brand'] as String? ?? '').trim(),
      model: (map['model'] as String? ?? '').trim(),
      androidVersion: (map['androidVersion'] as String? ?? '').trim(),
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      supportsNpu: map['supportsNpu'] == true,
      nativeAvailable: true,
    );
  }
}

/// Native Android bridge for share-sheet intake (text & images), live SMS
/// Auto-Guard & Default SMS App (`ROLE_SMS`), on-device LiteRT-LM chat brains,
/// Video Call Deepfake Guard, warning card PNG sharing, and dialer/URL intents.
class AndroidBridge {
  AndroidBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    EventChannel? sharedImageEventChannel,
    EventChannel? smsEventChannel,
    EventChannel? callGuardEventChannel,
    EventChannel? navEventChannel,
    EventChannel? llmEventChannel,
    Future<Directory> Function()? tempDirProvider,
  })  : _methodChannel =
            methodChannel ?? const MethodChannel(bridgeChannelName),
        _eventChannel =
            eventChannel ?? const EventChannel(sharedTextChannelName),
        _sharedImageEventChannel = sharedImageEventChannel ??
            const EventChannel(sharedImageChannelName),
        _smsEventChannel =
            smsEventChannel ?? const EventChannel(smsEventsChannelName),
        _callGuardEventChannel = callGuardEventChannel ??
            const EventChannel(callGuardEventsChannelName),
        _navEventChannel =
            navEventChannel ?? const EventChannel(navEventsChannelName),
        _llmEventChannel =
            llmEventChannel ?? const EventChannel(llmEventsChannelName),
        _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  static const String bridgeChannelName = 'ph.pixel6.hinto_muna/bridge';
  static const String sharedTextChannelName =
      'ph.pixel6.hinto_muna/shared_text';
  static const String sharedImageChannelName =
      'ph.pixel6.hinto_muna/shared_image';
  static const String smsEventsChannelName = 'ph.pixel6.hinto_muna/sms_events';
  static const String callGuardEventsChannelName =
      'ph.pixel6.hinto_muna/call_guard_events';
  static const String navEventsChannelName = 'ph.pixel6.hinto_muna/nav_events';
  static const String llmEventsChannelName = 'ph.pixel6.hinto_muna/llm_events';
  static const String playStoreWebUrl =
      'https://play.google.com/store/apps/details?id=ph.pixel6.hinto_muna';
  static const String _warningCardsSubdir = 'warning_cards';
  static const int _maxCachedCards = 5;
  static const int _maxPhoneLength = 32;

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  final EventChannel _sharedImageEventChannel;
  final EventChannel _smsEventChannel;
  final EventChannel _callGuardEventChannel;
  final EventChannel _navEventChannel;
  final EventChannel _llmEventChannel;
  final Future<Directory> Function() _tempDirProvider;

  StreamController<String>? _sharedTextController;
  StreamSubscription<dynamic>? _platformSubscription;
  StreamController<String>? _sharedImageController;
  StreamSubscription<dynamic>? _sharedImageSubscription;
  StreamController<LiveSmsAlert>? _smsEventController;
  StreamSubscription<dynamic>? _smsPlatformSubscription;
  StreamController<CallGuardUpdate>? _callGuardController;
  StreamSubscription<dynamic>? _callGuardPlatformSubscription;
  StreamController<NavIntentEvent>? _navEventController;
  StreamSubscription<dynamic>? _navPlatformSubscription;
  StreamController<LlmStreamEvent>? _llmEventController;
  StreamSubscription<dynamic>? _llmPlatformSubscription;
  bool _disposed = false;

  Stream<String> get incomingSharedTextStream {
    if (_disposed) return const Stream<String>.empty();
    _sharedTextController ??= StreamController<String>.broadcast(
      onListen: _startListeningToPlatform,
      onCancel: _stopListeningToPlatform,
    );
    return _sharedTextController!.stream;
  }

  Stream<String> get incomingSharedImageStream {
    if (_disposed) return const Stream<String>.empty();
    _sharedImageController ??= StreamController<String>.broadcast(
      onListen: _startListeningToSharedImage,
      onCancel: _stopListeningToSharedImage,
    );
    return _sharedImageController!.stream;
  }

  Stream<LlmStreamEvent> get llmEventStream {
    if (_disposed) return const Stream<LlmStreamEvent>.empty();
    _llmEventController ??= StreamController<LlmStreamEvent>.broadcast(
      onListen: _startListeningToLlm,
      onCancel: _stopListeningToLlm,
    );
    return _llmEventController!.stream;
  }

  Stream<LiveSmsAlert> get liveSmsEventStream {
    if (_disposed) return const Stream<LiveSmsAlert>.empty();
    _smsEventController ??= StreamController<LiveSmsAlert>.broadcast(
      onListen: _startListeningToSms,
      onCancel: _stopListeningToSms,
    );
    return _smsEventController!.stream;
  }

  Stream<CallGuardUpdate> get callGuardEventStream {
    if (_disposed) return const Stream<CallGuardUpdate>.empty();
    _callGuardController ??= StreamController<CallGuardUpdate>.broadcast(
      onListen: _startListeningToCallGuard,
      onCancel: _stopListeningToCallGuard,
    );
    return _callGuardController!.stream;
  }

  Stream<NavIntentEvent> get incomingNavEventStream {
    if (_disposed) return const Stream<NavIntentEvent>.empty();
    _navEventController ??= StreamController<NavIntentEvent>.broadcast(
      onListen: _startListeningToNav,
      onCancel: _stopListeningToNav,
    );
    return _navEventController!.stream;
  }

  void _startListeningToNav() {
    if (_disposed || _navPlatformSubscription != null) return;
    try {
      _navPlatformSubscription =
          _navEventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed) return;
          if (event is Map<Object?, Object?>) {
            final parsed = NavIntentEvent.fromMap(event);
            if (parsed.type.isNotEmpty) {
              _navEventController?.add(parsed);
            }
          }
        },
        onError: (Object _, StackTrace _) {},
      );
    } on MissingPluginException {
      // Safe fallback in tests.
    } on PlatformException {
      // Safe fallback.
    }
  }

  void _stopListeningToNav() {
    final sub = _navPlatformSubscription;
    _navPlatformSubscription = null;
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
  }

  void _startListeningToCallGuard() {
    if (_disposed || _callGuardPlatformSubscription != null) return;
    try {
      _callGuardPlatformSubscription =
          _callGuardEventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed) return;
          if (event is Map<Object?, Object?>) {
            _callGuardController?.add(CallGuardUpdate.fromMap(event));
          }
        },
        onError: (Object _, StackTrace _) {},
      );
    } on MissingPluginException {
      // Safe fallback in tests.
    } on PlatformException {
      // Safe fallback.
    }
  }

  void _stopListeningToCallGuard() {
    final sub = _callGuardPlatformSubscription;
    _callGuardPlatformSubscription = null;
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
  }

  Future<CallGuardStatus> getCallGuardStatus() async {
    if (_disposed) return const CallGuardStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('getCallGuardStatus');
      return CallGuardStatus.fromMap(map);
    } on MissingPluginException {
      return const CallGuardStatus();
    } on PlatformException {
      return const CallGuardStatus();
    }
  }

  /// Returns the Android Gradle product flavor (`"play"` or `"direct"`).
  /// Defaults to `"play"` on non-Android hosts and in widget tests.
  Future<String> getDistributionChannel() async {
    if (_disposed) return 'play';
    try {
      final channel = await _methodChannel
          .invokeMethod<String>('getDistributionChannel');
      if (channel == 'direct') return 'direct';
      return 'play';
    } on MissingPluginException {
      return 'play';
    } on PlatformException {
      return 'play';
    }
  }

  /// Floating Deepfake bubble overlay status (native-persisted state).
  Future<BubbleStatus> getBubbleStatus() async {
    if (_disposed) return const BubbleStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('getBubbleStatus');
      return BubbleStatus.fromMap(map);
    } on MissingPluginException {
      return const BubbleStatus();
    } on PlatformException {
      return const BubbleStatus();
    }
  }

  /// Enables/disables the floating bubble service. Returns false when the
  /// overlay permission is missing or the service could not start.
  Future<bool> setBubbleEnabled(bool enabled) async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'setBubbleEnabled',
        <String, Object?>{'enabled': enabled},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Hides or re-shows the bubble overlay while the feature stays enabled.
  Future<bool> setBubbleHidden(bool hidden) async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'setBubbleHidden',
        <String, Object?>{'hidden': hidden},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Cold-start counterpart of the bubble nav events: returns the pending
  /// `'open_call_guard'` / `'start_call_guard'` type once, if any.
  Future<String?> consumeInitialBubbleNav() async {
    if (_disposed) return null;
    try {
      return await _methodChannel.invokeMethod<String>('consumeInitialBubbleNav');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> requestOverlayPermission() async {
    if (_disposed) return false;
    try {
      final ok =
          await _methodChannel.invokeMethod<bool>('requestOverlayPermission');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> startCallGuard() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('startCallGuard');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> stopCallGuard() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('stopCallGuard');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<CallGuardUpdate?> pickAndScanImage() async {
    if (_disposed) return null;
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('pickAndScanImage');
      if (map == null) return null;
      return CallGuardUpdate.fromMap(map);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> deleteCallGuardPreview(String path) async {
    final trimmed = path.trim();
    if (_disposed || trimmed.isEmpty) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'deleteCallGuardPreview',
        <String, Object?>{'path': trimmed},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> clearCallGuardPreviews() async {
    if (_disposed) return false;
    try {
      final ok =
          await _methodChannel.invokeMethod<bool>('clearCallGuardPreviews');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  void _startListeningToPlatform() {
    if (_disposed || _platformSubscription != null) return;
    try {
      _platformSubscription = _eventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed) return;
          if (event is String) {
            final trimmed = event.trim();
            if (trimmed.isNotEmpty) _sharedTextController?.add(trimmed);
          }
        },
        onError: (Object _, StackTrace _) {},
      );
    } on MissingPluginException {
      // Safe fallback in tests.
    } on PlatformException {
      // Safe fallback.
    }
  }

  void _stopListeningToPlatform() {
    final sub = _platformSubscription;
    _platformSubscription = null;
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
  }

  void _startListeningToSms() {
    if (_disposed || _smsPlatformSubscription != null) return;
    try {
      _smsPlatformSubscription =
          _smsEventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed) return;
          if (event is Map<Object?, Object?>) {
            _smsEventController?.add(LiveSmsAlert.fromMap(event));
          }
        },
        onError: (Object _, StackTrace _) {},
      );
    } on MissingPluginException {
      // Safe fallback in tests.
    } on PlatformException {
      // Safe fallback.
    }
  }

  void _stopListeningToSms() {
    final sub = _smsPlatformSubscription;
    _smsPlatformSubscription = null;
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
  }

  Future<String?> consumeInitialSharedText() async {
    if (_disposed) return null;
    try {
      final raw = await _methodChannel
          .invokeMethod<String>('consumeInitialSharedText');
      final trimmed = raw?.trim();
      if (trimmed == null || trimmed.isEmpty) return null;
      return trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<SmsGuardStatus> getSmsStatus() async {
    if (_disposed) return const SmsGuardStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('getSmsStatus');
      return SmsGuardStatus.fromMap(map);
    } on MissingPluginException {
      return const SmsGuardStatus();
    } on PlatformException {
      return const SmsGuardStatus();
    }
  }

  Future<SmsGuardStatus> requestSmsPermissions() async {
    if (_disposed) return const SmsGuardStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('requestSmsPermissions');
      return SmsGuardStatus.fromMap(map);
    } on MissingPluginException {
      return const SmsGuardStatus();
    } on PlatformException {
      return const SmsGuardStatus();
    }
  }

  Future<SmsGuardStatus> requestDefaultSmsRole() async {
    if (_disposed) return const SmsGuardStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('requestDefaultSmsRole');
      return SmsGuardStatus.fromMap(map);
    } on MissingPluginException {
      return const SmsGuardStatus();
    } on PlatformException {
      return const SmsGuardStatus();
    }
  }

  Future<bool> setAutoAlertEnabled(bool enabled) async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'setAutoAlertEnabled',
        <String, Object?>{'enabled': enabled},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<SmsThreadSummary>> loadSmsThreads() async {
    if (_disposed) return const [];
    try {
      final raw =
          await _methodChannel.invokeMethod<List<Object?>>('loadSmsThreads');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(SmsThreadSummary.fromMap)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<List<SmsChatMessage>> loadSmsThreadMessages(
    String address, {
    int? threadId,
  }) async {
    if (_disposed || (address.trim().isEmpty && (threadId == null || threadId <= 0))) {
      return const [];
    }
    try {
      final raw = await _methodChannel.invokeMethod<List<Object?>>(
        'loadSmsThreadMessages',
        <String, Object?>{
          'address': address.trim(),
          if (threadId != null && threadId > 0) 'threadId': threadId,
        },
      );
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(SmsChatMessage.fromMap)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<bool> markThreadRead(String address, {int? threadId}) async {
    if (_disposed || (address.trim().isEmpty && (threadId == null || threadId <= 0))) {
      return false;
    }
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'markThreadRead',
        <String, Object?>{
          'address': address.trim(),
          if (threadId != null && threadId > 0) 'threadId': threadId,
        },
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<int> markThreadsRead({
    List<String> addresses = const [],
    List<int> threadIds = const [],
  }) async {
    if (_disposed) return 0;
    final cleanAddresses = addresses
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList(growable: false);
    final cleanThreadIds =
        threadIds.where((id) => id > 0).toList(growable: false);
    if (cleanAddresses.isEmpty && cleanThreadIds.isEmpty) return 0;
    try {
      final updated = await _methodChannel.invokeMethod<int>(
        'markThreadsRead',
        <String, Object?>{
          'addresses': cleanAddresses,
          'threadIds': cleanThreadIds,
        },
      );
      return updated ?? 0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  Future<bool> deleteSmsThread(String address, {int? threadId}) async {
    if (_disposed || (address.trim().isEmpty && (threadId == null || threadId <= 0))) {
      return false;
    }
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'deleteSmsThread',
        <String, Object?>{
          'address': address.trim(),
          if (threadId != null && threadId > 0) 'threadId': threadId,
        },
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<int> deleteSmsThreads({
    List<String> addresses = const [],
    List<int> threadIds = const [],
  }) async {
    if (_disposed) return 0;
    final cleanAddresses = addresses
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList(growable: false);
    final cleanThreadIds =
        threadIds.where((id) => id > 0).toList(growable: false);
    if (cleanAddresses.isEmpty && cleanThreadIds.isEmpty) return 0;
    try {
      final deleted = await _methodChannel.invokeMethod<int>(
        'deleteSmsThreads',
        <String, Object?>{
          'addresses': cleanAddresses,
          'threadIds': cleanThreadIds,
        },
      );
      return deleted ?? 0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  Future<bool> deleteSmsMessage(String messageId) async {
    if (_disposed || messageId.trim().isEmpty) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'deleteSmsMessage',
        <String, Object?>{'messageId': messageId.trim()},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<int> deleteSmsMessages(List<String> messageIds) async {
    if (_disposed) return 0;
    final cleanIds = messageIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (cleanIds.isEmpty) return 0;
    try {
      final deleted = await _methodChannel.invokeMethod<int>(
        'deleteSmsMessages',
        <String, Object?>{'messageIds': cleanIds},
      );
      return deleted ?? 0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  Future<List<SmsContact>> loadContacts() async {
    if (_disposed) return const [];
    try {
      final raw =
          await _methodChannel.invokeMethod<List<Object?>>('loadContacts');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(SmsContact.fromMap)
          .where((c) => c.phoneNumber.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<String?> consumeInitialSmsTarget() async {
    if (_disposed) return null;
    try {
      final raw = await _methodChannel
          .invokeMethod<String>('consumeInitialSmsTarget');
      final trimmed = raw?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> consumeInitialOpenCallGuard() async {
    if (_disposed) return false;
    try {
      final open = await _methodChannel
          .invokeMethod<bool>('consumeInitialOpenCallGuard');
      return open == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  void _startListeningToSharedImage() {
    if (_disposed || _sharedImageSubscription != null) return;
    try {
      _sharedImageSubscription =
          _sharedImageEventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed) return;
          if (event is String) {
            final trimmed = event.trim();
            if (trimmed.isNotEmpty) _sharedImageController?.add(trimmed);
          }
        },
        onError: (Object _, StackTrace _) {},
      );
    } on MissingPluginException {
      // Safe fallback in tests.
    } on PlatformException {
      // Safe fallback.
    }
  }

  void _stopListeningToSharedImage() {
    final sub = _sharedImageSubscription;
    _sharedImageSubscription = null;
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
  }

  void _startListeningToLlm() {
    if (_disposed || _llmPlatformSubscription != null) return;
    try {
      _llmPlatformSubscription =
          _llmEventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed) return;
          if (event is Map<Object?, Object?>) {
            _llmEventController?.add(LlmStreamEvent.fromMap(event));
          }
        },
        onError: (Object _, StackTrace _) {},
      );
    } on MissingPluginException {
      // Safe fallback in tests.
    } on PlatformException {
      // Safe fallback.
    }
  }

  void _stopListeningToLlm() {
    final sub = _llmPlatformSubscription;
    _llmPlatformSubscription = null;
    if (sub != null) unawaited(sub.cancel().catchError((Object _) {}));
  }

  Future<String?> consumeInitialSharedImage() async {
    if (_disposed) return null;
    try {
      final raw = await _methodChannel
          .invokeMethod<String>('consumeInitialSharedImage');
      final trimmed = raw?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<String?> pickChatImage() async {
    if (_disposed) return null;
    try {
      final raw = await _methodChannel.invokeMethod<String>('pickChatImage');
      final trimmed = raw?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> clearChatImages() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('clearChatImages');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<CallGuardUpdate?> scanImagePathForDeepfake(String path) async {
    final trimmed = path.trim();
    if (_disposed || trimmed.isEmpty) return null;
    try {
      final map = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'scanImagePathForDeepfake',
        <String, Object?>{'path': trimmed},
      );
      if (map == null) return null;
      return CallGuardUpdate.fromMap(map);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> llmIsModelLoaded() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('llmIsModelLoaded');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Returns the file path of the on-device model currently held in RAM,
  /// or null when no model is loaded.
  Future<String?> llmGetLoadedModelPath() async {
    if (_disposed) return null;
    try {
      return await _methodChannel
          .invokeMethod<String>('llmGetLoadedModelPath');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<LlmDeviceInfo> llmGetDeviceInfo() async {
    if (_disposed) return const LlmDeviceInfo();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('llmGetDeviceInfo');
      return LlmDeviceInfo.fromMap(map);
    } on MissingPluginException {
      return const LlmDeviceInfo();
    } on PlatformException {
      return const LlmDeviceInfo();
    }
  }

  Future<void> llmLoadModel({
    required String modelPath,
    int maxTokens = 0,
    bool enableVision = false,
    String backend = 'auto',
    bool enableSpeculativeDecoding = false,
  }) async {
    if (_disposed) return;
    await _methodChannel.invokeMethod<bool>(
      'llmLoadModel',
      <String, Object?>{
        'modelPath': modelPath,
        'maxTokens': maxTokens,
        'enableVision': enableVision,
        'backend': backend,
        'enableSpeculativeDecoding': enableSpeculativeDecoding,
      },
    );
  }

  Future<void> llmUnloadModel() async {
    if (_disposed) return;
    try {
      await _methodChannel.invokeMethod<bool>('llmUnloadModel');
    } on MissingPluginException {
      // ignore
    } on PlatformException {
      // ignore
    }
  }

  Future<String> llmGenerateResponse({
    required String requestId,
    required String prompt,
    String? systemInstruction,
    List<Map<String, String>> history = const [],
    String? imagePath,
    double temperature = 0.4,
    int topK = 40,
    double topP = 0.95,
  }) async {
    if (_disposed) throw StateError('Bridge disposed');
    final text = await _methodChannel.invokeMethod<String>(
      'llmGenerateResponse',
      <String, Object?>{
        'requestId': requestId,
        'prompt': prompt,
        'systemInstruction': systemInstruction,
        'history': history,
        'imagePath': imagePath,
        'temperature': temperature,
        'topK': topK,
        'topP': topP,
      },
    );
    return text ?? '';
  }

  Future<void> llmCancelGeneration() async {
    if (_disposed) return;
    try {
      await _methodChannel.invokeMethod<bool>('llmCancelGeneration');
    } on MissingPluginException {
      // ignore
    } on PlatformException {
      // ignore
    }
  }

  Future<CallScreeningStatus> getCallScreeningStatus() async {
    if (_disposed) return const CallScreeningStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('getCallScreeningStatus');
      return CallScreeningStatus.fromMap(map);
    } on MissingPluginException {
      return const CallScreeningStatus();
    } on PlatformException {
      return const CallScreeningStatus();
    }
  }

  Future<CallScreeningStatus> requestCallScreeningRole() async {
    if (_disposed) return const CallScreeningStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('requestCallScreeningRole');
      return CallScreeningStatus.fromMap(map);
    } on MissingPluginException {
      return const CallScreeningStatus();
    } on PlatformException {
      return const CallScreeningStatus();
    }
  }

  Future<bool> syncCallBlockConfig({
    required CallBlockSettings settings,
    required List<CallRuleNumber> blocklist,
    required List<CallRuleNumber> approved,
  }) async {
    if (_disposed) return false;
    try {
      final exactBlocked = blocklist
          .where((e) => !e.isPrefix)
          .map((e) => e.number)
          .toList(growable: false);
      final blockedPrefixes = blocklist
          .where((e) => e.isPrefix)
          .map((e) => e.normalizedPrefix)
          .where((p) => p.isNotEmpty)
          .toList(growable: false);
      final ok = await _methodChannel.invokeMethod<bool>(
        'syncCallBlockConfig',
        <String, Object?>{
          'blockBlocklist': settings.blockBlocklist,
          'blockUnknownHidden': settings.blockUnknownHidden,
          'blockScamCountries': settings.blockScamCountries,
          'blockInternational': settings.blockInternational,
          'blockedNumbers': exactBlocked,
          'blockedPrefixes': blockedPrefixes,
          'approvedNumbers':
              approved.map((e) => e.number).toList(growable: false),
        },
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> clearNativeBlockedCallLogs() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel
          .invokeMethod<bool>('clearNativeBlockedCallLogs');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<BlockedCallLogEntry>> loadNativeBlockedCallLogs() async {
    if (_disposed) return const [];
    try {
      final raw = await _methodChannel
          .invokeMethod<List<Object?>>('loadNativeBlockedCallLogs');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(
            (m) => BlockedCallLogEntry.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<CallLogPermissionStatus> getCallLogStatus() async {
    if (_disposed) return const CallLogPermissionStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('getCallLogStatus');
      return CallLogPermissionStatus.fromMap(map);
    } on MissingPluginException {
      return const CallLogPermissionStatus();
    } on PlatformException {
      return const CallLogPermissionStatus();
    }
  }

  Future<CallLogPermissionStatus> requestCallLogPermission() async {
    if (_disposed) return const CallLogPermissionStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('requestCallLogPermission');
      return CallLogPermissionStatus.fromMap(map);
    } on MissingPluginException {
      return const CallLogPermissionStatus();
    } on PlatformException {
      return const CallLogPermissionStatus();
    }
  }

  Future<List<BlockedCallLogEntry>> loadDeviceCallLogs() async {
    if (_disposed) return const [];
    try {
      final raw = await _methodChannel
          .invokeMethod<List<Object?>>('loadDeviceCallLogs');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(
            (m) => BlockedCallLogEntry.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<bool> moveTaskToBack() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('moveTaskToBack');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> llmResetConversation() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('llmResetConversation');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<({String body, String? sender})?> consumeInitialSmsAlertInspect() async {
    if (_disposed) return null;
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('consumeInitialSmsAlertInspect');
      if (map == null) return null;
      final body = (map['body'] as String? ?? '').trim();
      if (body.isEmpty) return null;
      final sender = (map['sender'] as String?)?.trim();
      return (
        body: body,
        sender: (sender == null || sender.isEmpty) ? null : sender,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<List<NativeSmsAlertRecord>> loadNativeSmsAlerts() async {
    if (_disposed) return const [];
    try {
      final raw = await _methodChannel
          .invokeMethod<List<Object?>>('loadNativeSmsAlerts');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(NativeSmsAlertRecord.fromMap)
          .where((e) => e.body.isNotEmpty)
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<bool> clearNativeSmsAlerts() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('clearNativeSmsAlerts');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<WebGuardFilterListInfo>> getWebGuardFilterLists() async {
    if (_disposed) return const [];
    try {
      final raw = await _methodChannel
          .invokeMethod<List<Object?>>('getWebGuardFilterLists');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(WebGuardFilterListInfo.fromMap)
          .where((e) => e.id.isNotEmpty)
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<List<WebGuardFilterListInfo>> toggleWebGuardFilterList({
    required String id,
    required bool enabled,
  }) async {
    if (_disposed) return const [];
    try {
      final raw = await _methodChannel.invokeMethod<List<Object?>>(
        'toggleWebGuardFilterList',
        <String, Object?>{'id': id, 'enabled': enabled},
      );
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(WebGuardFilterListInfo.fromMap)
          .where((e) => e.id.isNotEmpty)
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<WebGuardFilterListRefreshResult> refreshWebGuardFilterLists({
    String? id,
    int onlyIfStaleMs = 0,
  }) async {
    if (_disposed) return const WebGuardFilterListRefreshResult();
    try {
      final map = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'refreshWebGuardFilterLists',
        <String, Object?>{
          if (id != null && id.trim().isNotEmpty) 'id': id.trim(),
          if (onlyIfStaleMs > 0) 'onlyIfStaleMs': onlyIfStaleMs,
        },
      );
      return WebGuardFilterListRefreshResult.fromMap(map);
    } on MissingPluginException {
      return const WebGuardFilterListRefreshResult();
    } on PlatformException {
      return const WebGuardFilterListRefreshResult();
    }
  }

  Future<({bool ok, String? error, List<WebGuardFilterListInfo> lists})>
      addCustomWebGuardFilterList({
    required String name,
    required String url,
  }) async {
    if (_disposed) {
      return (ok: false, error: 'Unavailable', lists: const <WebGuardFilterListInfo>[]);
    }
    try {
      final map = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'addCustomWebGuardFilterList',
        <String, Object?>{'name': name.trim(), 'url': url.trim()},
      );
      if (map == null) {
        return (ok: false, error: 'Could not add list', lists: const <WebGuardFilterListInfo>[]);
      }
      final rawLists = map['lists'];
      final parsed = <WebGuardFilterListInfo>[];
      if (rawLists is List) {
        for (final item in rawLists) {
          if (item is Map<Object?, Object?>) {
            final info = WebGuardFilterListInfo.fromMap(item);
            if (info.id.isNotEmpty) parsed.add(info);
          }
        }
      }
      return (
        ok: map['ok'] == true,
        error: (map['error'] as String?)?.trim(),
        lists: List<WebGuardFilterListInfo>.unmodifiable(parsed),
      );
    } on MissingPluginException {
      return (ok: false, error: 'Unavailable', lists: const <WebGuardFilterListInfo>[]);
    } on PlatformException {
      return (ok: false, error: 'Could not add list', lists: const <WebGuardFilterListInfo>[]);
    }
  }

  Future<List<WebGuardFilterListInfo>> removeCustomWebGuardFilterList(
    String id,
  ) async {
    if (_disposed) return const [];
    try {
      final raw = await _methodChannel.invokeMethod<List<Object?>>(
        'removeCustomWebGuardFilterList',
        <String, Object?>{'id': id},
      );
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(WebGuardFilterListInfo.fromMap)
          .where((e) => e.id.isNotEmpty)
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<WebGuardStatus> getWebGuardStatus() async {
    if (_disposed) return const WebGuardStatus();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('getWebGuardStatus');
      return WebGuardStatus.fromMap(map);
    } on MissingPluginException {
      return const WebGuardStatus();
    } on PlatformException {
      return const WebGuardStatus();
    }
  }

  Future<WebGuardStartResult> startWebGuard() async {
    if (_disposed) return const WebGuardStartResult();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('startWebGuard');
      return WebGuardStartResult.fromMap(map);
    } on MissingPluginException {
      return const WebGuardStartResult();
    } on PlatformException {
      return const WebGuardStartResult();
    }
  }

  Future<bool> stopWebGuard() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('stopWebGuard');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> syncWebGuardConfig({
    required List<String> customDomains,
    required List<String> gamblingDomains,
    required List<String> focusDomains,
    required List<String> allowlistDomains,
    required bool blockGamblingPack,
    required bool blockScamDgaPack,
    bool blockAutoInstallPack = true,
    bool blockMalvertisingPack = true,
    bool blockAdsTrackersPack = false,
    int? pauseUntilEpochMs,
  }) async {
    if (_disposed) return false;
    try {
      final args = <String, Object?>{
        'customDomains': customDomains,
        'gamblingDomains': gamblingDomains,
        'focusDomains': focusDomains,
        'allowlistDomains': allowlistDomains,
        'blockGamblingPack': blockGamblingPack,
        'blockScamDgaPack': blockScamDgaPack,
        'blockAutoInstallPack': blockAutoInstallPack,
        'blockMalvertisingPack': blockMalvertisingPack,
        'blockAdsTrackersPack': blockAdsTrackersPack,
      };
      if (pauseUntilEpochMs != null) {
        args['pauseUntilEpochMs'] = pauseUntilEpochMs;
      }
      final ok = await _methodChannel.invokeMethod<bool>(
        'syncWebGuardConfig',
        args,
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<WebGuardStatus> pauseWebGuard(int durationMinutes) async {
    if (_disposed) return const WebGuardStatus();
    try {
      final map = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
        'pauseWebGuard',
        <String, Object?>{'durationMinutes': durationMinutes},
      );
      return WebGuardStatus.fromMap(map);
    } on MissingPluginException {
      return const WebGuardStatus();
    } on PlatformException {
      return const WebGuardStatus();
    }
  }

  Future<WebGuardDnsSelfTestResult> runWebGuardDnsSelfTest() async {
    if (_disposed) return const WebGuardDnsSelfTestResult();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('runWebGuardDnsSelfTest');
      return WebGuardDnsSelfTestResult.fromMap(map);
    } on MissingPluginException {
      return const WebGuardDnsSelfTestResult();
    } on PlatformException {
      return const WebGuardDnsSelfTestResult();
    }
  }

  Future<OemAdwareScanResult> scanOemAdwarePackages() async {
    if (_disposed) return const OemAdwareScanResult();
    try {
      final map = await _methodChannel
          .invokeMethod<Map<Object?, Object?>>('scanOemAdwarePackages');
      return OemAdwareScanResult.fromMap(map);
    } on MissingPluginException {
      return const OemAdwareScanResult();
    } on PlatformException {
      return const OemAdwareScanResult();
    }
  }

  Future<bool> openAndroidSettingsTarget(
    String target, {
    String? packageName,
  }) async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'openAndroidSettingsTarget',
        <String, Object?>{
          'target': target,
          if (packageName != null && packageName.trim().isNotEmpty)
            'packageName': packageName.trim(),
        },
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestUninstallPackage(String packageName) async {
    final clean = packageName.trim();
    if (_disposed || clean.isEmpty) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'requestUninstallPackage',
        <String, Object?>{'packageName': clean},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<WebGuardLogEntry>> loadWebGuardLogs() async {
    if (_disposed) return const [];
    try {
      final raw =
          await _methodChannel.invokeMethod<List<Object?>>('loadWebGuardLogs');
      if (raw == null) return const [];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(WebGuardLogEntry.fromMap)
          .where((e) => e.domain.isNotEmpty)
          .toList(growable: false);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<bool> clearWebGuardLogs() async {
    if (_disposed) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('clearWebGuardLogs');
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens Guardia's Google Play Store listing via external Android intent
  /// (`market://details?id=...` with HTTPS fallback).
  Future<bool> openPlayStoreListing() async {
    if (_disposed) return false;
    try {
      final opened =
          await _methodChannel.invokeMethod<bool>('openPlayStoreListing');
      return opened == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> sendSms({required String address, required String body}) async {
    if (_disposed || address.trim().isEmpty || body.trim().isEmpty) {
      return false;
    }
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'sendSms',
        <String, Object?>{'address': address.trim(), 'body': body.trim()},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> shareWarningCardPng({
    required Uint8List pngBytes,
    required String captionText,
    String fileName = 'guardia_warning_card.png',
  }) async {
    if (_disposed || pngBytes.isEmpty) return false;

    try {
      final tempDir = await _tempDirProvider();
      final cardsDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}$_warningCardsSubdir',
      );
      if (!await cardsDir.exists()) {
        await cardsDir.create(recursive: true);
      }

      final uniqueName = _buildUniquePngFileName(fileName);
      final outFile = File(
        '${cardsDir.path}${Platform.pathSeparator}$uniqueName',
      );
      await outFile.writeAsBytes(pngBytes, flush: true);

      await _pruneOldCards(cardsDir);

      final shared = await _methodChannel.invokeMethod<bool>(
        'shareWarningCardPng',
        <String, Object?>{
          'filePath': outFile.path,
          'captionText': captionText,
        },
      );
      return shared == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  Future<bool> openDialer(String phoneNumber) async {
    if (_disposed) return false;
    final sanitized = phoneNumber.replaceAll(RegExp(r'[^0-9+*#]'), '');
    if (sanitized.isEmpty || sanitized.length > _maxPhoneLength) return false;
    try {
      final opened = await _methodChannel.invokeMethod<bool>(
        'openDialer',
        <String, Object?>{'phoneNumber': sanitized},
      );
      return opened == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openSystemDialer() async {
    if (_disposed) return false;
    try {
      final opened = await _methodChannel.invokeMethod<bool>(
        'openSystemDialer',
      );
      return opened == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openSmsComposer(String phoneNumber) async {
    if (_disposed) return false;
    final sanitized = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    if (sanitized.isEmpty || sanitized.length > _maxPhoneLength) return false;
    try {
      final opened = await _methodChannel.invokeMethod<bool>(
        'openSmsComposer',
        <String, Object?>{'phoneNumber': sanitized},
      );
      return opened == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openExternalUrl(String url) async {
    if (_disposed) return false;
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    final isAllowed = switch (scheme) {
      'https' => uri.host.isNotEmpty,
      'mailto' => uri.path.isNotEmpty,
      _ => false,
    };
    if (!isAllowed) return false;
    try {
      final opened = await _methodChannel.invokeMethod<bool>(
        'openExternalUrl',
        <String, Object?>{'url': trimmed},
      );
      return opened == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stopListeningToPlatform();
    _stopListeningToSharedImage();
    _stopListeningToSms();
    _stopListeningToCallGuard();
    _stopListeningToNav();
    _stopListeningToLlm();
    final c1 = _sharedTextController;
    _sharedTextController = null;
    if (c1 != null && !c1.isClosed) unawaited(c1.close());
    final c1b = _sharedImageController;
    _sharedImageController = null;
    if (c1b != null && !c1b.isClosed) unawaited(c1b.close());
    final c2 = _smsEventController;
    _smsEventController = null;
    if (c2 != null && !c2.isClosed) unawaited(c2.close());
    final c3 = _callGuardController;
    _callGuardController = null;
    if (c3 != null && !c3.isClosed) unawaited(c3.close());
    final c4 = _navEventController;
    _navEventController = null;
    if (c4 != null && !c4.isClosed) unawaited(c4.close());
    final c5 = _llmEventController;
    _llmEventController = null;
    if (c5 != null && !c5.isClosed) unawaited(c5.close());
  }

  String _buildUniquePngFileName(String rawName) {
    final baseName = rawName.split(RegExp(r'[/\\]')).last.trim();
    final safeChars = baseName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final stripped = safeChars.toLowerCase().endsWith('.png')
        ? safeChars.substring(0, safeChars.length - 4)
        : safeChars;
    final stem = stripped.isEmpty || stripped.replaceAll('_', '').isEmpty
        ? 'guardia_warning_card'
        : stripped;
    return '${stem}_${DateTime.now().microsecondsSinceEpoch}.png';
  }

  Future<void> _pruneOldCards(Directory cardsDir) async {
    try {
      final entities = await cardsDir.list(followLinks: false).toList();
      final pngFiles = entities
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.png'))
          .toList();
      if (pngFiles.length <= _maxCachedCards) return;

      final entries = <({File file, DateTime modified})>[];
      for (final file in pngFiles) {
        try {
          entries.add((file: file, modified: (await file.stat()).modified));
        } on FileSystemException {
          // Ignore transient files.
        }
      }
      entries.sort((a, b) => b.modified.compareTo(a.modified));
      for (var i = _maxCachedCards; i < entries.length; i++) {
        try {
          await entries[i].file.delete();
        } on FileSystemException {
          // Ignore.
        }
      }
    } on FileSystemException {
      // Best-effort cleanup.
    }
  }
}
