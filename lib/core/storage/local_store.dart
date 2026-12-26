import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../ai/guardia_ai_models.dart';
import '../models/call_block_models.dart';
import '../models/scam_models.dart';
import '../models/web_guard_models.dart';
import '../pro/pro_entitlement.dart';

/// Offline-first local persistence for scan history, settings, AI config,
/// and Guardia AI chat history.
class LocalStore {
  LocalStore({Future<SharedPreferences> Function()? prefsProvider})
      : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance;

  static const String historyKey = 'hinto_muna_history_v1';
  static const String callGuardHistoryKey = 'guardia_call_guard_history_v1';
  static const String settingsKey = 'hinto_muna_settings_v1';
  static const String aiConfigKey = 'guardia_ai_config_v1';
  static const String chatHistoryKey = 'guardia_chat_history_v1';
  static const String chatConversationsKey = 'guardia_chat_conversations_v1';
  static const String callBlockSettingsKey = 'guardia_call_block_settings_v1';
  static const String callBlocklistKey = 'guardia_call_blocklist_v1';
  static const String callApprovedKey = 'guardia_call_approved_v1';
  static const String webGuardSettingsKey = 'guardia_web_guard_settings_v1';
  static const String webGuardBlocklistKey = 'guardia_web_guard_blocklist_v1';
  static const String webGuardAllowlistKey = 'guardia_web_guard_allowlist_v1';
  static const String alertsSeenWatermarkKey =
      'guardia_alerts_seen_watermark_ms_v1';
  static const String alertsReadIdsKey = 'guardia_alerts_read_ids_v1';
  static const String proUnlockedKey = ProEntitlement.unlockedPrefKey;
  static const int maxHistoryItems = ProEntitlement.historyCapFree;
  static const int maxHistoryItemsPro = ProEntitlement.historyCapPro;
  static const int maxCallGuardHistoryItems =
      ProEntitlement.callGuardHistoryCapFree;
  static const int maxCallGuardHistoryItemsPro =
      ProEntitlement.callGuardHistoryCapPro;
  static const int maxChatMessages = 80;
  static const int maxChatConversations = 30;
  static const int maxReadAlertIds = 300;

  final Future<SharedPreferences> Function() _prefsProvider;

  Future<int> _historyCap() async {
    if (ProEntitlement.instance.isPro) return maxHistoryItemsPro;
    final prefs = await _prefsProvider();
    return prefs.getBool(proUnlockedKey) == true
        ? maxHistoryItemsPro
        : maxHistoryItems;
  }

  Future<int> _callGuardHistoryCap() async {
    if (ProEntitlement.instance.isPro) return maxCallGuardHistoryItemsPro;
    final prefs = await _prefsProvider();
    return prefs.getBool(proUnlockedKey) == true
        ? maxCallGuardHistoryItemsPro
        : maxCallGuardHistoryItems;
  }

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

      final cap = await _historyCap();
      if (items.length > cap) {
        return List<AnalysisResult>.unmodifiable(items.sublist(0, cap));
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
    final cap = await _historyCap();
    if (current.length > cap) {
      current.removeRange(cap, current.length);
    }

    final prefs = await _prefsProvider();
    final encoded = jsonEncode(current.map((e) => e.toJson()).toList());
    await prefs.setString(historyKey, encoded);

    return List<AnalysisResult>.unmodifiable(current);
  }

  Future<List<AnalysisResult>> deleteCheck(String id) async {
    return deleteChecks([id]);
  }

  Future<List<AnalysisResult>> deleteChecks(Iterable<String> ids) async {
    final idSet = ids.toSet();
    final current = List<AnalysisResult>.of(await loadHistory());
    if (idSet.isEmpty) return List<AnalysisResult>.unmodifiable(current);
    current.removeWhere((item) => idSet.contains(item.id));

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

      final cap = await _callGuardHistoryCap();
      if (items.length > cap) {
        return List<CallGuardHistoryEntry>.unmodifiable(items.sublist(0, cap));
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
    final cap = await _callGuardHistoryCap();
    if (current.length > cap) {
      current.removeRange(cap, current.length);
    }

    final prefs = await _prefsProvider();
    final encoded = jsonEncode(current.map((e) => e.toJson()).toList());
    await prefs.setString(callGuardHistoryKey, encoded);

    return List<CallGuardHistoryEntry>.unmodifiable(current);
  }

  Future<List<CallGuardHistoryEntry>> deleteCallGuardScan(String id) async {
    return deleteCallGuardScans([id]);
  }

  Future<List<CallGuardHistoryEntry>> deleteCallGuardScans(
    Iterable<String> ids,
  ) async {
    final idSet = ids.toSet();
    final current = List<CallGuardHistoryEntry>.of(
      await loadCallGuardHistory(),
    );
    if (idSet.isEmpty) {
      return List<CallGuardHistoryEntry>.unmodifiable(current);
    }
    current.removeWhere((item) => idSet.contains(item.id));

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

  Future<GuardiaAiConfig> loadAiConfig() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(aiConfigKey);
    if (raw == null || raw.trim().isEmpty) {
      return const GuardiaAiConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const GuardiaAiConfig();
      }
      return GuardiaAiConfig.fromJson(decoded);
    } catch (_) {
      return const GuardiaAiConfig();
    }
  }

  Future<void> saveAiConfig(GuardiaAiConfig config) async {
    final prefs = await _prefsProvider();
    await prefs.setString(aiConfigKey, jsonEncode(config.toJson()));
  }

  Future<List<GuardiaChatMessage>> loadChatHistory() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(chatHistoryKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      final items = <GuardiaChatMessage>[];
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          try {
            items.add(GuardiaChatMessage.fromJson(entry));
          } catch (_) {}
        }
      }
      if (items.length > maxChatMessages) {
        return List<GuardiaChatMessage>.unmodifiable(
          items.sublist(items.length - maxChatMessages),
        );
      }
      return List<GuardiaChatMessage>.unmodifiable(items);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveChatHistory(List<GuardiaChatMessage> messages) async {
    final prefs = await _prefsProvider();
    final trimmed = messages.length > maxChatMessages
        ? messages.sublist(messages.length - maxChatMessages)
        : messages;
    await prefs.setString(
      chatHistoryKey,
      jsonEncode(trimmed.map((m) => m.toJson()).toList()),
    );
  }

  Future<void> clearChatHistory() async {
    final prefs = await _prefsProvider();
    await prefs.remove(chatHistoryKey);
    await prefs.remove(chatConversationsKey);
  }

  /// Loads all saved Guardia AI conversations, newest first. Migrates the
  /// legacy single-thread `chatHistoryKey` blob into one conversation.
  Future<List<GuardiaChatConversation>> loadChatConversations() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(chatConversationsKey);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List<dynamic>) {
          final convs = <GuardiaChatConversation>[];
          for (final entry in decoded) {
            if (entry is Map<String, dynamic>) {
              try {
                convs.add(GuardiaChatConversation.fromJson(entry));
              } catch (_) {}
            }
          }
          convs.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          return List<GuardiaChatConversation>.unmodifiable(convs);
        }
      } catch (_) {}
    }

    // Legacy migration: single flat history -> one conversation.
    final legacy = await loadChatHistory();
    if (legacy.isEmpty) return const [];
    final conv = GuardiaChatConversation(
      id: 'conv_legacy',
      title: _deriveChatTitle(legacy),
      updatedAt: legacy.last.createdAt,
      messages: legacy,
    );
    await saveChatConversations([conv]);
    return [conv];
  }

  Future<void> saveChatConversations(
    List<GuardiaChatConversation> conversations,
  ) async {
    final prefs = await _prefsProvider();
    final sorted = List<GuardiaChatConversation>.of(conversations)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final capped = sorted.length > maxChatConversations
        ? sorted.sublist(0, maxChatConversations)
        : sorted;
    await prefs.setString(
      chatConversationsKey,
      jsonEncode(capped.map((c) => c.toJson()).toList()),
    );
  }

  /// Upserts [conversation] into the persisted list (sorted by recency,
  /// capped at [maxChatConversations]). Empty conversations are removed.
  Future<List<GuardiaChatConversation>> upsertChatConversation(
    GuardiaChatConversation conversation,
  ) async {
    final existing = await loadChatConversations();
    final next = <GuardiaChatConversation>[
      for (final c in existing)
        if (c.id != conversation.id) c,
      if (conversation.messages.isNotEmpty) conversation,
    ];
    await saveChatConversations(next);
    return loadChatConversations();
  }

  Future<void> deleteChatConversation(String id) async {
    final existing = await loadChatConversations();
    await saveChatConversations(
      existing.where((c) => c.id != id).toList(growable: false),
    );
  }

  /// Best-effort sidebar title: first user message snippet, else first reply.
  static String chatConversationTitle(List<GuardiaChatMessage> messages) {
    for (final m in messages) {
      if (m.isUser && m.text.trim().isNotEmpty) {
        return _deriveChatTitle([m]);
      }
    }
    return _deriveChatTitle(messages);
  }

  static String _deriveChatTitle(List<GuardiaChatMessage> messages) {
    for (final m in messages) {
      final t = m.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (t.isNotEmpty) {
        return t.length > 44 ? '${t.substring(0, 44)}…' : t;
      }
    }
    return 'New chat';
  }

  Future<CallBlockSettings> loadCallBlockSettings() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(callBlockSettingsKey);
    if (raw == null || raw.trim().isEmpty) return const CallBlockSettings();
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic>
          ? CallBlockSettings.fromJson(decoded)
          : const CallBlockSettings();
    } catch (_) {
      return const CallBlockSettings();
    }
  }

  Future<void> saveCallBlockSettings(CallBlockSettings settings) async {
    final prefs = await _prefsProvider();
    await prefs.setString(callBlockSettingsKey, jsonEncode(settings.toJson()));
  }

  Future<List<CallRuleNumber>> loadCallBlocklist() =>
      _loadCallNumberList(callBlocklistKey);

  Future<void> saveCallBlocklist(List<CallRuleNumber> items) =>
      _saveCallNumberList(callBlocklistKey, items);

  Future<List<CallRuleNumber>> loadApprovedCallers() =>
      _loadCallNumberList(callApprovedKey);

  Future<void> saveApprovedCallers(List<CallRuleNumber> items) =>
      _saveCallNumberList(callApprovedKey, items);

  Future<List<CallRuleNumber>> _loadCallNumberList(String key) async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(key);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(CallRuleNumber.fromJson)
          .where((e) => e.number.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveCallNumberList(
    String key,
    List<CallRuleNumber> items,
  ) async {
    final prefs = await _prefsProvider();
    await prefs.setString(
      key,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<WebGuardSettings> loadWebGuardSettings() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(webGuardSettingsKey);
    if (raw == null || raw.trim().isEmpty) return const WebGuardSettings();
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic>
          ? WebGuardSettings.fromJson(decoded)
          : const WebGuardSettings();
    } catch (_) {
      return const WebGuardSettings();
    }
  }

  Future<void> saveWebGuardSettings(WebGuardSettings settings) async {
    final prefs = await _prefsProvider();
    await prefs.setString(webGuardSettingsKey, jsonEncode(settings.toJson()));
  }

  Future<List<WebGuardRule>> loadWebGuardBlocklist() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(webGuardBlocklistKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      final rules = <WebGuardRule>[];
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          try {
            final rule = WebGuardRule.fromJson(entry);
            if (rule.domain.isNotEmpty) {
              rules.add(rule);
            }
          } catch (_) {
            // Skip malformed single record without losing valid rules.
          }
        }
      }
      return List<WebGuardRule>.unmodifiable(rules);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveWebGuardBlocklist(List<WebGuardRule> rules) async {
    final prefs = await _prefsProvider();
    await prefs.setString(
      webGuardBlocklistKey,
      jsonEncode(rules.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<String>> loadWebGuardAllowlist() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(webGuardAllowlistKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      final seen = <String>{};
      final result = <String>[];
      for (final item in decoded) {
        final rawStr = item.toString().trim();
        final norm = normalizeWebGuardDomain(rawStr) ?? rawStr.toLowerCase();
        if (norm.isNotEmpty && seen.add(norm)) {
          result.add(norm);
        }
      }
      return List<String>.unmodifiable(result);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveWebGuardAllowlist(List<String> domains) async {
    final prefs = await _prefsProvider();
    final seen = <String>{};
    final clean = <String>[];
    for (final raw in domains) {
      final norm = normalizeWebGuardDomain(raw) ?? raw.trim().toLowerCase();
      if (norm.isNotEmpty && seen.add(norm)) {
        clean.add(norm);
      }
    }
    await prefs.setString(webGuardAllowlistKey, jsonEncode(clean));
  }

  Future<int> loadAlertsSeenWatermarkMs() async {
    final prefs = await _prefsProvider();
    return prefs.getInt(alertsSeenWatermarkKey) ?? 0;
  }

  Future<void> saveAlertsSeenWatermarkMs(int epochMs) async {
    final prefs = await _prefsProvider();
    await prefs.setInt(alertsSeenWatermarkKey, epochMs);
  }

  Future<Set<String>> loadReadAlertIds() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(alertsReadIdsKey);
    if (raw == null || raw.trim().isEmpty) return const <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const <String>{};
      return Set<String>.unmodifiable(
        decoded
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty),
      );
    } catch (_) {
      return const <String>{};
    }
  }

  Future<void> saveReadAlertIds(Iterable<String> ids) async {
    final prefs = await _prefsProvider();
    final unique = <String>[];
    final seen = <String>{};
    for (final raw in ids) {
      final clean = raw.trim();
      if (clean.isNotEmpty && seen.add(clean)) {
        unique.add(clean);
      }
    }
    final trimmed = unique.length > maxReadAlertIds
        ? unique.sublist(unique.length - maxReadAlertIds)
        : unique;
    await prefs.setString(alertsReadIdsKey, jsonEncode(trimmed));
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
