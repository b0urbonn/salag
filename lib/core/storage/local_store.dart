import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/scam_models.dart';

/// Offline-only local persistence for past checks and user settings (Big-Text mode).
class LocalStore {
  LocalStore({Future<SharedPreferences> Function()? prefsProvider})
      : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  static const String historyKey = 'hinto_muna_history_v1';
  static const String callGuardHistoryKey = 'salag_call_guard_history_v1';
  static const String settingsKey = 'hinto_muna_settings_v1';
  static const int maxHistoryItems = 150;
  static const int maxCallGuardHistoryItems = 100;

  final Future<SharedPreferences> Function() _prefsProvider;

  Future<List<AnalysisResult>> loadHistory() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(historyKey);
    if (raw == null || raw.trim().isEmpty) {
      return const [];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return const [];
      }

      final items = <AnalysisResult>[];
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          try {
            items.add(AnalysisResult.fromJson(entry));
          } catch (_) {
            // Skip malformed single record without losing valid history.
          }
        }
      }

      if (items.length > maxHistoryItems) {
        return List<AnalysisResult>.unmodifiable(
          items.sublist(0, maxHistoryItems),
        );
      }
      return List<AnalysisResult>.unmodifiable(items);
    } catch (_) {
      return const [];
    }
  }

  Future<List<AnalysisResult>> saveCheck(AnalysisResult result) async {
    final current = List<AnalysisResult>.of(await loadHistory());

    // Avoid duplicate IDs if re-saving an updated analysis result.
    if (result.id.isNotEmpty) {
      current.removeWhere((item) => item.id == result.id);
    }

    // Deduplicate identical immediate repeats by replacing the top entry with
    // the fresh id/timestamp cleanly.
    if (current.isNotEmpty && _isImmediateRepeat(current.first, result)) {
      current.removeAt(0);
    }

    current.insert(0, result);
    if (current.length > maxHistoryItems) {
      current.removeRange(maxHistoryItems, current.length);
    }

    final prefs = await _prefsProvider();
    final encoded = jsonEncode(current.map((e) => e.toJson()).toList());
    await prefs.setString(historyKey, encoded);

    return List<AnalysisResult>.unmodifiable(current);
  }

  Future<List<AnalysisResult>> deleteCheck(String id) async {
    final current = List<AnalysisResult>.of(await loadHistory());
    current.removeWhere((item) => item.id == id);

    final prefs = await _prefsProvider();
    final encoded = jsonEncode(current.map((e) => e.toJson()).toList());
    await prefs.setString(historyKey, encoded);

    return List<AnalysisResult>.unmodifiable(current);
  }

  Future<void> clearHistory() async {
    final prefs = await _prefsProvider();
    await prefs.remove(historyKey);
  }

  Future<List<CallGuardHistoryEntry>> loadCallGuardHistory() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(callGuardHistoryKey);
    if (raw == null || raw.trim().isEmpty) {
      return const [];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return const [];
      }

      final items = <CallGuardHistoryEntry>[];
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          try {
            items.add(CallGuardHistoryEntry.fromJson(entry));
          } catch (_) {
            // Skip malformed single record without losing valid history.
          }
        }
      }

      if (items.length > maxCallGuardHistoryItems) {
        return List<CallGuardHistoryEntry>.unmodifiable(
          items.sublist(0, maxCallGuardHistoryItems),
        );
      }
      return List<CallGuardHistoryEntry>.unmodifiable(items);
    } catch (_) {
      return const [];
    }
  }

  Future<List<CallGuardHistoryEntry>> saveCallGuardScan(
    CallGuardHistoryEntry entry,
  ) async {
    final current = List<CallGuardHistoryEntry>.of(
      await loadCallGuardHistory(),
    );

    if (entry.id.isNotEmpty) {
      current.removeWhere((item) => item.id == entry.id);
    }

    current.insert(0, entry);
    if (current.length > maxCallGuardHistoryItems) {
      current.removeRange(maxCallGuardHistoryItems, current.length);
    }

    final prefs = await _prefsProvider();
    final encoded = jsonEncode(current.map((e) => e.toJson()).toList());
    await prefs.setString(callGuardHistoryKey, encoded);

    return List<CallGuardHistoryEntry>.unmodifiable(current);
  }

  Future<List<CallGuardHistoryEntry>> deleteCallGuardScan(String id) async {
    final current = List<CallGuardHistoryEntry>.of(
      await loadCallGuardHistory(),
    );
    current.removeWhere((item) => item.id == id);

    final prefs = await _prefsProvider();
    final encoded = jsonEncode(current.map((e) => e.toJson()).toList());
    await prefs.setString(callGuardHistoryKey, encoded);

    return List<CallGuardHistoryEntry>.unmodifiable(current);
  }

  Future<void> clearCallGuardHistory() async {
    final prefs = await _prefsProvider();
    await prefs.remove(callGuardHistoryKey);
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(settingsKey);
    if (raw == null || raw.trim().isEmpty) {
      return const AppSettings();
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const AppSettings();
      }
      return AppSettings.fromJson(decoded);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await _prefsProvider();
    await prefs.setString(settingsKey, jsonEncode(settings.toJson()));
  }

  bool _isImmediateRepeat(AnalysisResult previous, AnalysisResult incoming) {
    return _normalizeForDedup(previous.originalText) ==
            _normalizeForDedup(incoming.originalText) &&
        previous.senderImpersonationConfirmed ==
            incoming.senderImpersonationConfirmed;
  }

  String _normalizeForDedup(String text) {
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
