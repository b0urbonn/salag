import 'dart:typed_data';

import '../models/scam_models.dart';

/// Locally renders a high-resolution PNG warning card (1080x1350) directly
/// using dart:ui Canvas — zero network, zero personal data, 100% deterministic.
/// Contract locked by coordinator; full implementation owned by android-native worker.
class WarningCardRenderer {
  const WarningCardRenderer();

  Future<Uint8List> renderPng(WarningCardPayload payload) async {
    return Uint8List(0);
  }
}
