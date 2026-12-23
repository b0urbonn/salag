import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/scam_models.dart';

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
  final bool sessionEnded;

  factory CallGuardUpdate.fromMap(Map<Object?, Object?> map) {
    final ts = (map['timestamp'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    final rawPreview = (map['previewImagePath'] as String?)?.trim();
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
  });

  final String sender;
  final String body;
  final DateTime timestamp;
  final int score;
  final String level;

  factory LiveSmsAlert.fromMap(Map<Object?, Object?> map) {
    final ts = (map['timestamp'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return LiveSmsAlert(
      sender: (map['sender'] as String? ?? 'Unknown').trim(),
      body: (map['body'] as String? ?? '').trim(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
      score: (map['score'] as num?)?.toInt() ?? 0,
      level: map['level'] as String? ?? 'low',
    );
  }
}

/// Native Android bridge for share-sheet intake, live SMS Auto-Guard & Default
/// SMS App (`ROLE_SMS`), warning card PNG sharing, and dialer/URL intents.
class AndroidBridge {
  AndroidBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    EventChannel? smsEventChannel,
    EventChannel? callGuardEventChannel,
    Future<Directory> Function()? tempDirProvider,
  })  : _methodChannel =
            methodChannel ?? const MethodChannel(bridgeChannelName),
        _eventChannel =
            eventChannel ?? const EventChannel(sharedTextChannelName),
        _smsEventChannel =
            smsEventChannel ?? const EventChannel(smsEventsChannelName),
        _callGuardEventChannel = callGuardEventChannel ??
            const EventChannel(callGuardEventsChannelName),
        _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  static const String bridgeChannelName = 'ph.pixel6.hinto_muna/bridge';
  static const String sharedTextChannelName =
      'ph.pixel6.hinto_muna/shared_text';
  static const String smsEventsChannelName = 'ph.pixel6.hinto_muna/sms_events';
  static const String callGuardEventsChannelName =
      'ph.pixel6.hinto_muna/call_guard_events';
  static const String _warningCardsSubdir = 'warning_cards';
  static const int _maxCachedCards = 5;
  static const int _maxPhoneLength = 32;

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  final EventChannel _smsEventChannel;
  final EventChannel _callGuardEventChannel;
  final Future<Directory> Function() _tempDirProvider;

  StreamController<String>? _sharedTextController;
  StreamSubscription<dynamic>? _platformSubscription;
  StreamController<LiveSmsAlert>? _smsEventController;
  StreamSubscription<dynamic>? _smsPlatformSubscription;
  StreamController<CallGuardUpdate>? _callGuardController;
  StreamSubscription<dynamic>? _callGuardPlatformSubscription;
  bool _disposed = false;

  Stream<String> get incomingSharedTextStream {
    if (_disposed) return const Stream<String>.empty();
    _sharedTextController ??= StreamController<String>.broadcast(
      onListen: _startListeningToPlatform,
      onCancel: _stopListeningToPlatform,
    );
    return _sharedTextController!.stream;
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

  Future<List<SmsChatMessage>> loadSmsThreadMessages(String address) async {
    if (_disposed || address.trim().isEmpty) return const [];
    try {
      final raw = await _methodChannel.invokeMethod<List<Object?>>(
        'loadSmsThreadMessages',
        <String, Object?>{'address': address.trim()},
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

  Future<bool> markThreadRead(String address) async {
    if (_disposed || address.trim().isEmpty) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'markThreadRead',
        <String, Object?>{'address': address.trim()},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> deleteSmsThread(String address) async {
    if (_disposed || address.trim().isEmpty) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'deleteSmsThread',
        <String, Object?>{'address': address.trim()},
      );
      return ok == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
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
    String fileName = 'salag_warning_card.png',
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
    _stopListeningToSms();
    _stopListeningToCallGuard();
    final c1 = _sharedTextController;
    _sharedTextController = null;
    if (c1 != null && !c1.isClosed) unawaited(c1.close());
    final c2 = _smsEventController;
    _smsEventController = null;
    if (c2 != null && !c2.isClosed) unawaited(c2.close());
    final c3 = _callGuardController;
    _callGuardController = null;
    if (c3 != null && !c3.isClosed) unawaited(c3.close());
  }

  String _buildUniquePngFileName(String rawName) {
    final baseName = rawName.split(RegExp(r'[/\\]')).last.trim();
    final safeChars = baseName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final stripped = safeChars.toLowerCase().endsWith('.png')
        ? safeChars.substring(0, safeChars.length - 4)
        : safeChars;
    final stem = stripped.isEmpty || stripped.replaceAll('_', '').isEmpty
        ? 'salag_warning_card'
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
