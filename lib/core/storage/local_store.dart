import '../models/scam_models.dart';

/// Offline-only local persistence for past checks and user settings (Big-Text mode).
/// Contract locked by coordinator; full implementation owned by android-native worker.
class LocalStore {
  LocalStore();

  Future<List<AnalysisResult>> loadHistory() async => const [];

  Future<List<AnalysisResult>> saveCheck(AnalysisResult result) async =>
      [result];

  Future<List<AnalysisResult>> deleteCheck(String id) async => const [];

  Future<void> clearHistory() async {}

  Future<AppSettings> loadSettings() async => const AppSettings();

  Future<void> saveSettings(AppSettings settings) async {}
}
