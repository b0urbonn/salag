import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Native Android bridge for share-sheet intake (`ACTION_SEND` text/plain),
/// warning card PNG sharing (`FileProvider` + `ACTION_SEND` image/png),
/// and zero-permission external dialer/URL intents.
class AndroidBridge {
  AndroidBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    Future<Directory> Function()? tempDirProvider,
  })  : _methodChannel =
            methodChannel ?? const MethodChannel(bridgeChannelName),
        _eventChannel =
            eventChannel ?? const EventChannel(sharedTextChannelName),
        _tempDirProvider = tempDirProvider ?? getTemporaryDirectory;

  static const String bridgeChannelName = 'ph.pixel6.hinto_muna/bridge';
  static const String sharedTextChannelName =
      'ph.pixel6.hinto_muna/shared_text';
  static const String _warningCardsSubdir = 'warning_cards';
  static const int _maxCachedCards = 5;
  static const int _maxPhoneLength = 32;

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  final Future<Directory> Function() _tempDirProvider;

  StreamController<String>? _sharedTextController;
  StreamSubscription<dynamic>? _platformSubscription;
  bool _disposed = false;

  Stream<String> get incomingSharedTextStream {
    if (_disposed) {
      return const Stream<String>.empty();
    }

    _sharedTextController ??= StreamController<String>.broadcast(
      onListen: _startListeningToPlatform,
      onCancel: _stopListeningToPlatform,
    );

    return _sharedTextController!.stream;
  }

  void _startListeningToPlatform() {
    if (_disposed || _platformSubscription != null) return;

    try {
      _platformSubscription = _eventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (_disposed) return;
          if (event is String) {
            final trimmed = event.trim();
            if (trimmed.isNotEmpty) {
              _sharedTextController?.add(trimmed);
            }
          }
        },
        onError: (Object _, StackTrace _) {
          // Swallow MissingPluginException / PlatformException on non-Android
          // platforms and widget tests so stream listeners never crash.
        },
      );
    } on MissingPluginException {
      // Safe fallback in unit/widget tests or unsupported hosts.
    } on PlatformException {
      // Safe fallback if native event channel fails to attach.
    }
  }

  void _stopListeningToPlatform() {
    final sub = _platformSubscription;
    _platformSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel().catchError((Object _) {}));
    }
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

  Future<bool> shareWarningCardPng({
    required Uint8List pngBytes,
    required String captionText,
    String fileName = 'hinto_muna_warning_card.png',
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
    if (sanitized.isEmpty || sanitized.length > _maxPhoneLength) {
      return false;
    }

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
    final controller = _sharedTextController;
    _sharedTextController = null;
    if (controller != null && !controller.isClosed) {
      unawaited(controller.close());
    }
  }

  String _buildUniquePngFileName(String rawName) {
    final baseName = rawName.split(RegExp(r'[/\\]')).last.trim();
    final safeChars = baseName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final stripped = safeChars.toLowerCase().endsWith('.png')
        ? safeChars.substring(0, safeChars.length - 4)
        : safeChars;
    final stem =
        stripped.isEmpty || stripped.replaceAll('_', '').isEmpty
            ? 'hinto_muna_warning_card'
            : stripped;
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    return '${stem}_$timestamp.png';
  }

  Future<void> _pruneOldCards(Directory cardsDir) async {
    try {
      final entities = await cardsDir.list(followLinks: false).toList();
      final pngFiles = <File>[];
      for (final entity in entities) {
        if (entity is File && entity.path.toLowerCase().endsWith('.png')) {
          pngFiles.add(entity);
        }
      }
      if (pngFiles.length <= _maxCachedCards) return;

      final entries = <({File file, DateTime modified})>[];
      for (final file in pngFiles) {
        try {
          final stat = await file.stat();
          entries.add((file: file, modified: stat.modified));
        } on FileSystemException {
          // Ignore transient files removed concurrently.
        }
      }

      entries.sort((a, b) {
        final byTime = b.modified.compareTo(a.modified);
        if (byTime != 0) return byTime;
        return b.file.path.compareTo(a.file.path);
      });

      for (var i = _maxCachedCards; i < entries.length; i++) {
        try {
          await entries[i].file.delete();
        } on FileSystemException {
          // Ignore failure to delete a locked/already-deleted cache file.
        }
      }
    } on FileSystemException {
      // Cache pruning is best-effort and must never fail sharing.
    }
  }
}
