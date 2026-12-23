import 'dart:async';
import 'dart:typed_data';

/// Native Android bridge for share-sheet intake (`ACTION_SEND` text/plain),
/// warning card PNG sharing (`FileProvider` + `ACTION_SEND` image/png),
/// and zero-permission external dialer/URL intents.
/// Contract locked by coordinator; full implementation owned by android-native worker.
class AndroidBridge {
  AndroidBridge();

  Stream<String> get incomingSharedTextStream => const Stream.empty();

  Future<String?> consumeInitialSharedText() async => null;

  Future<bool> shareWarningCardPng({
    required Uint8List pngBytes,
    required String captionText,
    String fileName = 'hinto_muna_warning_card.png',
  }) async =>
      false;

  Future<bool> openDialer(String phoneNumber) async => false;

  Future<bool> openExternalUrl(String url) async => false;

  void dispose() {}
}
