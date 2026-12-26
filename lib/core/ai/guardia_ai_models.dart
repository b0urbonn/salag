import 'package:flutter/foundation.dart';

import '../models/scam_models.dart';

/// Chat engine modes for Guardia's Offline / On-Device / Cloud trio.
enum AiEngineMode {
  offline,
  local,
  cloud;

  static AiEngineMode fromName(String? value) {
    return AiEngineMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AiEngineMode.offline,
    );
  }
}

/// Compute accelerator preference for on-device LiteRT-LM brains.
enum AiComputeBackend {
  auto,
  cpu,
  gpu,
  npu;

  String get label => switch (this) {
        AiComputeBackend.auto => 'Auto',
        AiComputeBackend.cpu => 'CPU',
        AiComputeBackend.gpu => 'GPU',
        AiComputeBackend.npu => 'NPU',
      };

  static AiComputeBackend fromName(String? value) {
    return AiComputeBackend.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AiComputeBackend.auto,
    );
  }
}

/// Downloadable on-device `.litertlm` brain specification (Android LiteRT-LM).
@immutable
class LocalLlmModelSpec {
  const LocalLlmModelSpec({
    required this.id,
    required this.name,
    required this.description,
    required this.sizeBytes,
    required this.sizeLabel,
    required this.supportsVision,
    required this.url,
    required this.fileName,
    required this.licenseUrl,
    required this.maxTokens,
    required this.requiresToken,
    required this.license,
    required this.minRamGb,
    this.recommended = false,
    this.cpuOnly = false,
    this.defaultTemperature = 0.4,
    this.defaultTopK = 40,
    this.defaultTopP = 0.95,
  });

  final String id;
  final String name;
  final String description;
  final int sizeBytes;
  final String sizeLabel;
  final bool supportsVision;
  final String url;
  final String fileName;
  final String licenseUrl;
  final int maxTokens;
  final bool requiresToken;
  final String license;
  final int minRamGb;
  final bool recommended;
  final bool cpuOnly;
  final double defaultTemperature;
  final int defaultTopK;
  final double defaultTopP;

  /// Concise architecture subtitle (e.g. `'Qwen 2.5 1.5B'`, `'Gemma 4 E2B'`).
  String get modelFamily => switch (id) {
        'gemma3-1b' => 'Gemma 3 1B',
        'qwen2.5-1.5b' => 'Qwen 2.5 1.5B',
        'gemma-4-e2b' => 'Gemma 4 E2B',
        'gemma-4-e4b' => 'Gemma 4 E4B',
        _ => id,
      };
}

/// Verified Android `.litertlm` on-device model catalog for Guardia LiteRT-LM.
const List<LocalLlmModelSpec> kGuardiaLocalModels = [
  LocalLlmModelSpec(
    id: 'gemma3-1b',
    name: 'Lighter',
    description:
        'Fastest, lightest on-device brain. Quick download and gentle on RAM — best for quick text questions.',
    sizeBytes: 554661243,
    sizeLabel: '555 MB',
    supportsVision: false,
    url:
        'https://huggingface.co/litert-community/Gemma3-1B-IT/resolve/main/gemma3-1b-it-int4.litertlm',
    fileName: 'gemma3-1b-it-int4.litertlm',
    licenseUrl: 'https://huggingface.co/litert-community/Gemma3-1B-IT',
    maxTokens: 2048,
    requiresToken: true,
    license: 'Gemma · HF token',
    minRamGb: 2,
    cpuOnly: true,
    defaultTemperature: 0.4,
    defaultTopK: 64,
    defaultTopP: 0.95,
  ),
  LocalLlmModelSpec(
    id: 'qwen2.5-1.5b',
    name: 'Balanced',
    description:
        'Best all-round offline text brain. Strong speed and clarity for explaining PH scams in English or Taglish.',
    sizeBytes: 1597922856,
    sizeLabel: '1.6 GB',
    supportsVision: false,
    url:
        'https://huggingface.co/litert-community/Qwen2.5-1.5B-Instruct/resolve/main/Qwen2.5-1.5B-Instruct_multi-prefill-seq_q8_ekv4096.litertlm',
    fileName: 'Qwen2.5-1.5B-Instruct_q8_ekv4096.litertlm',
    licenseUrl: 'https://huggingface.co/litert-community/Qwen2.5-1.5B-Instruct',
    maxTokens: 4096,
    requiresToken: false,
    license: 'Apache-2.0 · no sign-in',
    minRamGb: 3,
    recommended: true,
    defaultTemperature: 0.4,
    defaultTopK: 40,
    defaultTopP: 0.95,
  ),
  LocalLlmModelSpec(
    id: 'gemma-4-e2b',
    name: 'Higher (Vision)',
    description:
        'Multimodal text + screenshot analysis completely offline. Reads GCash receipts, chat screenshots, and suspicious links. Best on 6 GB+ RAM.',
    sizeBytes: 2481831936,
    sizeLabel: '2.5 GB',
    supportsVision: true,
    url:
        'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm',
    fileName: 'gemma-4-E2B-it.litertlm',
    licenseUrl:
        'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm',
    maxTokens: 8192,
    requiresToken: false,
    license: 'Gemma · no sign-in',
    minRamGb: 6,
    defaultTemperature: 0.4,
    defaultTopK: 64,
    defaultTopP: 0.95,
  ),
  LocalLlmModelSpec(
    id: 'gemma-4-e4b',
    name: 'Higher+ (Vision)',
    description:
        'Sharper offline reasoning + vision for complex screenshots and multi-step scam analysis. Best on 8 GB+ RAM.',
    sizeBytes: 3486040064,
    sizeLabel: '3.5 GB',
    supportsVision: true,
    url:
        'https://huggingface.co/litert-community/gemma-4-E4B-it-litert-lm/resolve/main/gemma-4-E4B-it.litertlm',
    fileName: 'gemma-4-E4B-it.litertlm',
    licenseUrl:
        'https://huggingface.co/litert-community/gemma-4-E4B-it-litert-lm',
    maxTokens: 8192,
    requiresToken: false,
    license: 'Gemma · no sign-in',
    minRamGb: 8,
    defaultTemperature: 0.4,
    defaultTopK: 64,
    defaultTopP: 0.95,
  ),
];

LocalLlmModelSpec? findLocalModelSpec(String? id) {
  if (id == null) return null;
  for (final spec in kGuardiaLocalModels) {
    if (spec.id == id) return spec;
  }
  return null;
}

/// Persisted AI configuration for Guardia Chat (Offline / Local / Cloud).
@immutable
class GuardiaAiConfig {
  const GuardiaAiConfig({
    this.engineMode = AiEngineMode.offline,
    this.activeModelId = 'qwen2.5-1.5b',
    this.backend = AiComputeBackend.auto,
    this.temperature = 0.4,
    this.topK = 40,
    this.topP = 0.95,
    this.cloudConsentAccepted = false,
    this.geminiApiKey = '',
    this.hfToken = '',
  });

  final AiEngineMode engineMode;
  final String activeModelId;
  final AiComputeBackend backend;
  final double temperature;
  final int topK;
  final double topP;
  final bool cloudConsentAccepted;
  final String geminiApiKey;
  final String hfToken;

  bool get hasGeminiKey => geminiApiKey.trim().isNotEmpty;
  bool get hasHfToken => hfToken.trim().isNotEmpty;

  GuardiaAiConfig copyWith({
    AiEngineMode? engineMode,
    String? activeModelId,
    AiComputeBackend? backend,
    double? temperature,
    int? topK,
    double? topP,
    bool? cloudConsentAccepted,
    String? geminiApiKey,
    String? hfToken,
  }) {
    return GuardiaAiConfig(
      engineMode: engineMode ?? this.engineMode,
      activeModelId: activeModelId ?? this.activeModelId,
      backend: backend ?? this.backend,
      temperature: temperature ?? this.temperature,
      topK: topK ?? this.topK,
      topP: topP ?? this.topP,
      cloudConsentAccepted: cloudConsentAccepted ?? this.cloudConsentAccepted,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      hfToken: hfToken ?? this.hfToken,
    );
  }

  Map<String, dynamic> toJson() => {
        'engineMode': engineMode.name,
        'activeModelId': activeModelId,
        'backend': backend.name,
        'temperature': temperature,
        'topK': topK,
        'topP': topP,
        'cloudConsentAccepted': cloudConsentAccepted,
        'geminiApiKey': geminiApiKey,
        'hfToken': hfToken,
      };

  factory GuardiaAiConfig.fromJson(Map<String, dynamic> json) {
    final rawModel = (json['activeModelId'] as String?)?.trim();
    final validModel = findLocalModelSpec(rawModel) != null
        ? rawModel!
        : 'qwen2.5-1.5b';
    return GuardiaAiConfig(
      engineMode: AiEngineMode.fromName(json['engineMode'] as String?),
      activeModelId: validModel,
      backend: AiComputeBackend.fromName(json['backend'] as String?),
      temperature:
          ((json['temperature'] as num?)?.toDouble() ?? 0.4).clamp(0.0, 1.5),
      topK: ((json['topK'] as num?)?.toInt() ?? 40).clamp(1, 100),
      topP: ((json['topP'] as num?)?.toDouble() ?? 0.95).clamp(0.1, 1.0),
      cloudConsentAccepted: json['cloudConsentAccepted'] == true,
      geminiApiKey: (json['geminiApiKey'] as String? ?? '').trim(),
      hfToken: (json['hfToken'] as String? ?? '').trim(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GuardiaAiConfig &&
          other.engineMode == engineMode &&
          other.activeModelId == activeModelId &&
          other.backend == backend &&
          other.temperature == temperature &&
          other.topK == topK &&
          other.topP == topP &&
          other.cloudConsentAccepted == cloudConsentAccepted &&
          other.geminiApiKey == geminiApiKey &&
          other.hfToken == hfToken;

  @override
  int get hashCode => Object.hash(
        engineMode,
        activeModelId,
        backend,
        temperature,
        topK,
        topP,
        cloudConsentAccepted,
        geminiApiKey,
        hfToken,
      );
}

/// A single turn in Guardia AI Chat (user prompt or Guardia assistant reply).
@immutable
class GuardiaChatMessage {
  const GuardiaChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.createdAt,
    this.imagePath,
    this.engineTag,
    this.analysis,
    this.isError = false,
    this.isFlagged = false,
    this.flagReason,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime createdAt;
  final String? imagePath;

  /// Label like `'Offline'`, `'On-Device · Balanced'`, or `'Cloud · Gemini'`.
  final String? engineTag;

  /// Embedded deterministic offline scam analysis when a text/link was checked.
  final AnalysisResult? analysis;
  final bool isError;
  final bool isFlagged;
  final String? flagReason;

  GuardiaChatMessage copyWith({
    String? id,
    bool? isUser,
    String? text,
    DateTime? createdAt,
    String? imagePath,
    String? engineTag,
    AnalysisResult? analysis,
    bool? isError,
    bool? isFlagged,
    String? flagReason,
  }) {
    return GuardiaChatMessage(
      id: id ?? this.id,
      isUser: isUser ?? this.isUser,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      imagePath: imagePath ?? this.imagePath,
      engineTag: engineTag ?? this.engineTag,
      analysis: analysis ?? this.analysis,
      isError: isError ?? this.isError,
      isFlagged: isFlagged ?? this.isFlagged,
      flagReason: flagReason ?? this.flagReason,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
        'imagePath': imagePath,
        'engineTag': engineTag,
        'analysis': analysis?.toJson(),
        'isError': isError,
        'isFlagged': isFlagged,
        'flagReason': flagReason,
      };

  factory GuardiaChatMessage.fromJson(Map<String, dynamic> json) {
    final rawAnalysis = json['analysis'];
    final rawFlagReason = (json['flagReason'] as String?)?.trim();
    return GuardiaChatMessage(
      id: json['id'] as String? ?? '',
      isUser: json['isUser'] == true,
      text: json['text'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      imagePath: (json['imagePath'] as String?)?.trim(),
      engineTag: (json['engineTag'] as String?)?.trim(),
      analysis: rawAnalysis is Map<String, dynamic>
          ? AnalysisResult.fromJson(rawAnalysis)
          : null,
      isError: json['isError'] == true,
      isFlagged: json['isFlagged'] == true,
      flagReason: (rawFlagReason == null || rawFlagReason.isEmpty)
          ? null
          : rawFlagReason,
    );
  }
}

/// Request payload used to forward a text, link, or screenshot straight into
/// Guardia AI Chat from Check, Result, Messages, or Android Share Sheet.
@immutable
class GuardiaChatForward {
  const GuardiaChatForward({
    required this.id,
    this.text,
    this.imagePath,
    this.precomputedAnalysis,
    this.autoSend = true,
  });

  final String id;
  final String? text;
  final String? imagePath;
  final AnalysisResult? precomputedAnalysis;
  final bool autoSend;
}

/// A single Guardia AI conversation (title + ordered messages) persisted in
/// the on-device conversation list shown in the chat sidebar.
@immutable
class GuardiaChatConversation {
  const GuardiaChatConversation({
    required this.id,
    required this.updatedAt,
    this.title = '',
    this.messages = const [],
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final List<GuardiaChatMessage> messages;

  GuardiaChatConversation copyWith({
    String? id,
    String? title,
    DateTime? updatedAt,
    List<GuardiaChatMessage>? messages,
  }) {
    return GuardiaChatConversation(
      id: id ?? this.id,
      title: title ?? this.title,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory GuardiaChatConversation.fromJson(Map<String, dynamic> json) {
    final rawMessages = json['messages'];
    final items = <GuardiaChatMessage>[];
    if (rawMessages is List<dynamic>) {
      for (final entry in rawMessages) {
        if (entry is Map<String, dynamic>) {
          try {
            items.add(GuardiaChatMessage.fromJson(entry));
          } catch (_) {}
        }
      }
    }
    return GuardiaChatConversation(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
              DateTime.now(),
      messages: List<GuardiaChatMessage>.unmodifiable(items),
    );
  }
}
