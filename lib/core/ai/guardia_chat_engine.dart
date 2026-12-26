import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/learn_content.dart';
import '../models/scam_models.dart';
import '../platform/android_bridge.dart';
import '../rules/link_xray.dart';
import '../rules/scam_analyzer.dart';
import 'gemini_cloud_client.dart';
import 'guardia_ai_models.dart';
import 'local_model_manager.dart';

/// Conversational intent of a single user turn in Scam Check chat.
enum ChatTurnIntent {
  /// Short greeting, thanks, acknowledgment, or casual reaction ("hi", "thank you", "salamat", "ok sige").
  smallTalk,

  /// Conversational follow-up referring to an earlier scan or message ("bakit?", "explain more", "what if I clicked it?").
  followUp,

  /// Fresh suspicious text, URL, or screenshot submitted for scam/deepfake analysis.
  scamScan,

  /// Open-ended safety question or general conversation.
  generalQuestion,
}

@immutable
class GuardiaReplyResult {
  const GuardiaReplyResult({
    required this.text,
    required this.engineTag,
    this.analysis,
    this.isError = false,
  });

  final String text;
  final String engineTag;
  final AnalysisResult? analysis;
  final bool isError;
}

/// Unified 3-tier conversational AI ModelGateway for **Guardia**:
/// 1. **Offline (Default)** — Zero-network deterministic PH scam analyzer,
///    Link X-Ray dissector, conversational follow-up explainer, PH anti-scam
///    knowledge base, and bundled LiteRT deepfake/face photo scanner.
/// 2. **On-Device (Local)** — Downloadable `.litertlm` brains running privately
///    via Android LiteRT-LM (`GuardiaLlmEngine`) with intent-aware human prompts,
///    de-templated history hygiene, and live token streaming.
/// 3. **Cloud (Gemini)** — Bring-your-own-key Gemini REST API with live SSE
///    streaming, 4-model free-tier fallback, multimodal Vision, fast 2.5 config,
///    explicit privacy consent gate, and natural human conversation.
class GuardiaChatEngine {
  GuardiaChatEngine({
    required this.androidBridge,
    required this.modelManager,
    GeminiCloudClient? cloudClient,
  }) : _cloudClient = cloudClient ?? GeminiCloudClient();

  final AndroidBridge androidBridge;
  final LocalModelManager modelManager;
  final GeminiCloudClient _cloudClient;

  static final Expando<String> _loadedSignatureByBridge =
      Expando<String>('guardia_llm_loaded_signature');

  /// Preloads [spec] into native RAM using the same backend resolution,
  /// crash-guard, and hot-signature tracking as [_replyLocal], preventing
  /// redundant load banners on the next chat message.
  Future<void> preloadLocalModel({
    required LocalLlmModelSpec spec,
    required AiComputeBackend preferredBackend,
  }) async {
    final effectiveBackend = await _resolveBackend(spec, preferredBackend);
    final modelPath = await modelManager.getModelPath(spec);
    final targetSignature =
        '${spec.id}|$effectiveBackend|${spec.supportsVision}';

    final nativeLoaded = await androidBridge.llmIsModelLoaded();
    if (nativeLoaded &&
        _loadedSignatureByBridge[androidBridge] == targetSignature) {
      return;
    }

    _loadedSignatureByBridge[androidBridge] = null;
    await modelManager.beginLoadAttempt(effectiveBackend);
    try {
      await androidBridge.llmLoadModel(
        modelPath: modelPath,
        maxTokens: spec.maxTokens,
        enableVision: spec.supportsVision,
        backend: effectiveBackend,
      );
      _loadedSignatureByBridge[androidBridge] = targetSignature;
    } catch (_) {
      _loadedSignatureByBridge[androidBridge] = null;
      rethrow;
    } finally {
      await modelManager.endLoadAttempt();
    }
  }

  /// Unloads the active on-device model and clears the hot-signature tracker.
  Future<void> unloadLocalModel() async {
    _loadedSignatureByBridge[androidBridge] = null;
    await androidBridge.llmUnloadModel();
  }

  GeminiCancelToken? _activeCloudCancel;
  String? _activeLocalRequestId;

  static final RegExp _urlOrDomainRe = RegExp(
    r'(?:https?://|www\.|\b[a-z0-9-]+\.(?:xyz|top|vip|cfd|sbs|icu|bet|casino|club|online|site|live|shop|click|link|info|biz|tk|ml|ga|cf|gq|com|net|org|ph|gov\.ph|co|io|me|ly|gl|to)\b)',
    caseSensitive: false,
  );

  static final RegExp _smallTalkPhraseRe = RegExp(
    r'^(?:'
    r'(?:hi+|hey+|hello+|yo+|uy+|oi+|sup|good\s*(?:morning|afternoon|evening|night)|magandang\s*(?:umaga|hapon|gabi|araw)|kamusta|kumusta|musta)'
    r'|(?:thank\s*(?:you|u)(?:\s*(?:so\s*much|po|very\s*much|guardia|bro|boss|lod[si]|mate))?|th(?:a?nks?|nx|x)(?:\s*(?:a\s*lot|so\s*much|po|bro|boss|guardia))?|ty(?:sm|vm)?|tq|teng?kyu|tenks|(?:maraming\s*)?salamat(?:\s*(?:po|nang\s*marami|talaga|ha|guardia|bro|boss|lod[si]))?|slmt|appreciate\s*(?:it|you|that)|laking\s*tulong|big\s*help)'
    r'|(?:ok(?:ay|ie|i|s)?|k+|kk|sige(?:\s*po)?|cge(?:\s*po)?|ge(?:\s*po)?|noted(?:\s*po)?|got\s*(?:it|cha)|copy(?:\s*that)?|roger|alright|aight|sure|nice(?:\s*one)?|cool|awesome|great|solid|ayos|galing|goods|bet|wow|grabe|ay\s*gan(?:on|un)|ah+\s*ok(?:ay|i|s)?|ahh+|ohh+|oo(?:\s*nga|\s*po)?|yes(?:\s*po)?|nope|no\s*worries|all\s*good|no\s*problem)'
    r'|(?:haha+|hehe+|hihi+|lol+|lmao+|lmfao+|rofl|oof|yikes|damn|sheesh)'
    r'|(?:bye+|goodbye|see\s*(?:ya|you)|ingat(?:\s*po)?|take\s*care)'
    r')(?:[\s,!?.~:;()\-/]*'
    r'(?:po|ha|naman|talaga|eh|ah|bro|pre|tol|boss|ate|kuya|guardia|lods|lodz|th(?:a?nks?|nx|x)|thank\s*(?:you|u)|ty|salamat|slmt|ok(?:ay|ie|i|s)?|sige|haha+|hehe+|lol+|lmao+|ingat|nice|cool|ayos)'
    r')*[\s,!?.~:;()\-/]*$',
    caseSensitive: false,
  );

  static final RegExp _explicitScanCueRe = RegExp(
    r'\b(?:pa-?check|check\s+(?:this|ito|nito|mo)|scan\s+(?:this|ito|nito)|analyze\s+(?:this|ito|nito)|is\s+this\s+(?:a\s+)?(?:scam|legit|real|fake|phishing)|scam\s+ba\s+(?:to|ito|yan|yun)|legit\s+ba\s+(?:to|ito|yan|yun))\b',
    caseSensitive: false,
  );

  static final RegExp _followUpCueRe = RegExp(
    r'\b(?:bakit|why|explain|elaborate|clarify|paano|pano|how\s+(?:come|did|does|do|is|are|can)|what\s+(?:if|do\s+you\s+mean|about|else|now|happens|should\s+i)|pano\s+kung|paano\s+kung|eh\s+(?:kung|paano|pano)|sure\s+ka|legit\s+ba\s+talaga|totoo\s+ba|real\s+ba|scam\s+ba\s+talaga|tell\s+me\s+more|more\s+(?:details|info|context)|anong\s+gagawin|ano\s+gagawin|tapos|then\s+what|alin\s+(?:dun|doon|dyan|jan)|which\s+(?:part|one)|paano\s+mo\s+nasabi|how\s+do\s+you\s+know|seryoso|really|wait\s+what|huh|wdym|ibig\s+sabihin|meaning)\b',
    caseSensitive: false,
  );

  static final RegExp _taglishMarkerRe = RegExp(
    r'\b(?:bakit|paano|pano|salamat|maraming|po|naman|kasi|lang|ba|ko|mo|yung|ung|sige|cge|oo|hindi|pwede|totoo|grabe|parang|tapos|ganun|ganon|dito|yan|ito|eto|tol|pre|ate|kuya|ingat|kamusta|kumusta|ano|anong|saan|alin|sino|talaga|pero|kahit|kapag|pag|nga|eh|din|rin|daw|raw|palagi|minsan|sinasabi|pota|lods|naka|mag|nag)\b',
    caseSensitive: false,
  );

  static final RegExp _thinkTagRe = RegExp(
    r'<think>[\s\S]*?(?:</think>|$)',
    caseSensitive: false,
  );

  static final RegExp _templateHeaderLineRe = RegExp(
    r'^\s*(?:#{1,4}\s*)?(?:verdict|key\s+red\s+flags|red\s+flags\s+spotted|mga\s+nakitang\s+red\s+flags|what\s+to\s+do\s+next|ano\s+ang\s+dapat\s+gawin|link\s+x-?ray(?:\s*\([^)]*\))?)\s*:?\s*$',
    caseSensitive: false,
  );

  Future<void> stopActiveGeneration() async {
    _activeCloudCancel?.cancel();
    _activeCloudCancel = null;
    if (_activeLocalRequestId != null) {
      _activeLocalRequestId = null;
      await androidBridge.llmCancelGeneration();
    }
  }

  /// Classifies whether a user turn is small talk, a follow-up question,
  /// a fresh scam scan, or a general conversational question.
  @visibleForTesting
  ChatTurnIntent classifyTurn({
    required String prompt,
    required bool hasImage,
    required List<GuardiaChatMessage> history,
    ScamAnalyzer? analyzer,
    AnalysisResult? precomputedAnalysis,
    AnalysisResult? candidateAnalysis,
  }) {
    final trimmed = prompt.trim();
    if (precomputedAnalysis != null || hasImage) {
      return ChatTurnIntent.scamScan;
    }
    if (trimmed.isEmpty) {
      return ChatTurnIntent.smallTalk;
    }

    final hasUrl = _urlOrDomainRe.hasMatch(trimmed);

    // 1. Short greetings, thanks & acknowledgments are ALWAYS smallTalk (unless they pasted a URL!)
    if (!hasUrl && trimmed.length <= 72 && _smallTalkPhraseRe.hasMatch(trimmed)) {
      return ChatTurnIntent.smallTalk;
    }

    // 2. Pasted URLs or forwarded scam payloads with clear indicators -> scamScan
    if (hasUrl) {
      return ChatTurnIntent.scamScan;
    }

    final hasPriorContext = history.any((m) => !m.isError && m.text.trim().isNotEmpty);
    final hasExplicitScanCue = _explicitScanCueRe.hasMatch(trimmed);
    final looksLikeFollowUp = hasPriorContext && _followUpCueRe.hasMatch(trimmed);

    // 3. If the user is clearly asking a follow-up question ("bakit explain it more",
    //    "paano kung na-click ko?", "what do you mean?") without pasting a long SMS/URL -> followUp!
    if (looksLikeFollowUp && !hasExplicitScanCue && trimmed.length < 180) {
      final hasStrongPastedPayload =
          candidateAnalysis != null && candidateAnalysis.score >= 55;
      if (!hasStrongPastedPayload) {
        return ChatTurnIntent.followUp;
      }
    }

    // 4. Genuine scam-check candidate (matched real rule flags or explicit scan cue with body)
    if (candidateAnalysis != null && candidateAnalysis.flags.isNotEmpty) {
      final isGeneralQuestionAboutScams = trimmed.endsWith('?') &&
          trimmed.length < 95 &&
          !hasExplicitScanCue &&
          candidateAnalysis.score < 45 &&
          candidateAnalysis.detectedUrls.isEmpty;
      if (!isGeneralQuestionAboutScams) {
        return ChatTurnIntent.scamScan;
      }
    }

    if (hasExplicitScanCue && trimmed.length >= 28) {
      return ChatTurnIntent.scamScan;
    }

    if (looksLikeFollowUp) {
      return ChatTurnIntent.followUp;
    }

    return ChatTurnIntent.generalQuestion;
  }

  /// Auto-detects whether the reply should feel naturally Taglish or English
  /// based on the user's actual message wording (falling back to app setting).
  @visibleForTesting
  bool prefersTaglishForTurn({
    required String prompt,
    required List<GuardiaChatMessage> history,
    required AppLanguage appLanguage,
  }) {
    if (_taglishMarkerRe.hasMatch(prompt)) return true;
    // If prompt is very short/ambiguous ("ok", "nice", "why?"), check recent user message
    if (prompt.trim().length <= 24) {
      for (var i = history.length - 1; i >= 0; i--) {
        if (history[i].isUser && history[i].text.trim().isNotEmpty) {
          if (_taglishMarkerRe.hasMatch(history[i].text)) return true;
          break;
        }
      }
    }
    return appLanguage == AppLanguage.taglish;
  }

  /// Generates a natural, intent-aware Guardia AI reply using the selected engine.
  Future<GuardiaReplyResult> reply({
    required String prompt,
    required GuardiaAiConfig config,
    required AppLanguage language,
    required List<GuardiaChatMessage> history,
    ScamAnalyzer? analyzer,
    AnalysisResult? precomputedAnalysis,
    String? imagePath,
    ValueChanged<String>? onPartialToken,
    void Function(bool isLoadingModel)? onModelLoadingChanged,
  }) async {
    final trimmed = prompt.trim();
    final hasImage = imagePath != null && imagePath.trim().isNotEmpty;

    // 1. Run lightweight deterministic scan candidate ONLY if text might contain a scam/URL
    AnalysisResult? candidate;
    if (precomputedAnalysis != null) {
      candidate = precomputedAnalysis;
    } else if (analyzer != null && _couldContainScamPayload(trimmed)) {
      candidate = analyzer.analyze(trimmed, source: 'chat');
    }

    final intent = classifyTurn(
      prompt: trimmed,
      hasImage: hasImage,
      history: history,
      analyzer: analyzer,
      precomputedAnalysis: precomputedAnalysis,
      candidateAnalysis: candidate,
    );

    // Only attach a fresh AnalysisResult to the chat bubble when this turn is actually a scamScan!
    final AnalysisResult? activeAnalysis =
        intent == ChatTurnIntent.scamScan ? candidate : null;
    final AnalysisResult? priorAnalysis =
        intent == ChatTurnIntent.followUp ? _findLatestAnalysis(history) : null;

    final replyInTaglish = prefersTaglishForTurn(
      prompt: trimmed,
      history: history,
      appLanguage: language,
    );

    switch (config.engineMode) {
      case AiEngineMode.offline:
        return _replyOffline(
          prompt: trimmed,
          isTaglish: replyInTaglish,
          intent: intent,
          analysis: activeAnalysis,
          priorAnalysis: priorAnalysis,
          imagePath: imagePath,
        );

      case AiEngineMode.local:
        return _replyLocal(
          prompt: trimmed,
          config: config,
          isTaglish: replyInTaglish,
          intent: intent,
          history: history,
          analysis: activeAnalysis,
          priorAnalysis: priorAnalysis,
          imagePath: imagePath,
          onPartialToken: onPartialToken,
          onModelLoadingChanged: onModelLoadingChanged,
        );

      case AiEngineMode.cloud:
        return _replyCloud(
          prompt: trimmed,
          config: config,
          isTaglish: replyInTaglish,
          intent: intent,
          history: history,
          analysis: activeAnalysis,
          priorAnalysis: priorAnalysis,
          imagePath: imagePath,
          onPartialToken: onPartialToken,
        );
    }
  }

  Future<GuardiaReplyResult> _replyOffline({
    required String prompt,
    required bool isTaglish,
    required ChatTurnIntent intent,
    required AnalysisResult? analysis,
    required AnalysisResult? priorAnalysis,
    required String? imagePath,
  }) async {
    final sections = <String>[];

    // If an image is attached in Offline mode, run bundled LiteRT face/deepfake check.
    if (imagePath != null && imagePath.trim().isNotEmpty) {
      final scan = await androidBridge.scanImagePathForDeepfake(imagePath);
      if (scan != null && scan.faceDetected) {
        final verdictLabel = switch (scan.verdict) {
          'deepfake_alert' => isTaglish
              ? 'May malakas na senyales ng AI / Deepfake (${scan.syntheticPercent}%)'
              : 'Strong AI / Deepfake signs detected (${scan.syntheticPercent}%)',
          'caution' => isTaglish
              ? 'Kahina-hinala — i-verify muna (${scan.syntheticPercent}%)'
              : 'Suspicious visual signals — double-check (${scan.syntheticPercent}%)',
          _ => isTaglish
              ? 'Mukhang natural ang mukha (${scan.realPercent}% natural)'
              : 'Face looks natural (${scan.realPercent}% natural)',
        };
        sections.add(
          isTaglish
              ? 'Offline Deepfake Photo Check:\n• Resulta: $verdictLabel\n• Face deepfake: ${scan.faceDeepfakePercent}% · AI video/photo: ${scan.aiVideoPercent}%'
              : 'Offline Deepfake Photo Check:\n• Verdict: $verdictLabel\n• Face deepfake: ${scan.faceDeepfakePercent}% · AI synthetic: ${scan.aiVideoPercent}%',
        );
      } else {
        sections.add(
          isTaglish
              ? 'Walang mukhang nakita para sa offline deepfake check. Kung screenshot ito ng text o GCash receipt, lumipat sa On-Device (Higher Vision) o Cloud (Gemini) sa taas para mabasa ko mismo ang nasa larawan.'
              : 'No face detected for the offline deepfake check. If that\'s a screenshot of a text or payment receipt, switch to On-Device (Higher Vision) or Cloud (Gemini) above so I can read it directly.',
        );
      }
    }

    // Conversational small talk ("thank you", "salamat", "hi", "ok") — warm & concise!
    if (sections.isEmpty && intent == ChatTurnIntent.smallTalk) {
      return GuardiaReplyResult(
        text: _replySmallTalkOffline(prompt, isTaglish: isTaglish),
        engineTag: 'Offline',
      );
    }

    // Conversational follow-up ("bakit?", "explain more") referring to the previous scan
    if (sections.isEmpty &&
        intent == ChatTurnIntent.followUp &&
        priorAnalysis != null) {
      return GuardiaReplyResult(
        text: _explainPriorAnalysisOffline(
          priorAnalysis,
          isTaglish: isTaglish,
        ),
        engineTag: 'Offline',
      );
    }

    // Grounded Scam Check + Link X-Ray analysis for genuine scam scans
    if (analysis != null &&
        (analysis.flags.isNotEmpty || analysis.detectedUrls.isNotEmpty)) {
      final buf = StringBuffer();
      final brandSuffix =
          analysis.detectedBrand != null && analysis.detectedBrand!.isNotEmpty
              ? (isTaglish
                  ? ' (may kaugnayan sa **${analysis.detectedBrand}**)'
                  : ' (mentions **${analysis.detectedBrand}**)')
              : '';
      if (isTaglish) {
        buf.writeln(
          '**${analysis.riskLevel.labelTaglish} (${analysis.score}/100)**$brandSuffix — ${analysis.riskLevel.secondOpinionSummary}',
        );
      } else {
        final label = switch (analysis.riskLevel) {
          RiskLevel.high => 'High scam risk',
          RiskLevel.medium => 'Looks suspicious',
          RiskLevel.low => 'Low scam signal',
        };
        final summaryEn = switch (analysis.riskLevel) {
          RiskLevel.high =>
            'Do not tap links, share OTPs/MPINs, or send money.',
          RiskLevel.medium =>
            'Verify inside the official app or hotline before taking action.',
          RiskLevel.low =>
            'No major offline triggers matched, but still stay cautious.',
        };
        buf.writeln('**$label (${analysis.score}/100)**$brandSuffix — $summaryEn');
      }

      if (analysis.flags.isNotEmpty) {
        buf.writeln(
          isTaglish ? '\nMga nakitang red flags:' : '\nWhy this stood out:',
        );
        for (final f in analysis.flags.take(4)) {
          buf.writeln('• **${f.title}** — ${f.explanation}');
        }
      }

      if (analysis.detectedUrls.isNotEmpty) {
        buf.writeln(
          isTaglish
              ? '\nLink X-Ray (huwag i-click):'
              : '\nLink X-Ray (do not tap):',
        );
        for (final url in analysis.detectedUrls.take(3)) {
          final xray = LinkXray.inspect(url);
          final official = xray.officialDomain;
          if (!xray.isOfficial && official != null && official.isNotEmpty) {
            buf.writeln(
              '• `${xray.defangedHost}` ≠ `$official` — ${isTaglish ? xray.verdictTaglish : xray.verdictEn}',
            );
          } else {
            buf.writeln(
              '• `${xray.defangedHost}` — ${isTaglish ? xray.verdictTaglish : xray.verdictEn}',
            );
          }
        }
      }

      if (analysis.actionSteps.isNotEmpty) {
        buf.writeln(
          isTaglish ? '\nAno ang magandang gawin:' : '\nBest next steps:',
        );
        for (final step in analysis.actionSteps.take(3)) {
          buf.writeln('• $step');
        }
      }
      sections.add(buf.toString().trim());
    } else if (prompt.isNotEmpty) {
      sections.add(_answerOfflineQuestion(prompt, isTaglish: isTaglish));
    }

    if (sections.isEmpty) {
      sections.add(
        isTaglish
            ? 'I-paste lang dito ang kahina-hinalang text, link, o screenshot, o magtanong ka lang kung may gusto kang ipa-check.'
            : 'Just paste any suspicious text, link, or screenshot here, or ask me anything you want checked.',
      );
    }

    return GuardiaReplyResult(
      text: sections.join('\n\n'),
      engineTag: 'Offline',
      analysis: analysis,
    );
  }

  Future<GuardiaReplyResult> _replyLocal({
    required String prompt,
    required GuardiaAiConfig config,
    required bool isTaglish,
    required ChatTurnIntent intent,
    required List<GuardiaChatMessage> history,
    required AnalysisResult? analysis,
    required AnalysisResult? priorAnalysis,
    required String? imagePath,
    ValueChanged<String>? onPartialToken,
    void Function(bool isLoadingModel)? onModelLoadingChanged,
  }) async {
    final spec = findLocalModelSpec(config.activeModelId);
    if (spec == null || !await modelManager.isModelDownloaded(spec)) {
      return GuardiaReplyResult(
        text: isTaglish
            ? 'Wala pang na-download na On-Device AI brain. Buksan ang AI Settings (gear icon sa itaas) para mag-download ng Balanced o Higher Vision brain, o gamitin muna ang Offline mode.'
            : 'No On-Device AI brain downloaded yet. Tap the gear icon above to download a Balanced or Higher (Vision) brain, or switch back to Offline mode.',
        engineTag: 'On-Device',
        analysis: analysis,
        isError: true,
      );
    }

    if (imagePath != null && imagePath.isNotEmpty && !spec.supportsVision) {
      return GuardiaReplyResult(
        text: isTaglish
            ? 'Ang "${spec.name}" brain ay text-only. Para mag-analyze ng screenshot o larawan nang offline, i-download ang Higher (Vision) brain o lumipat sa Cloud (Gemini).'
            : '"${spec.name}" is text-only. To analyze screenshots offline, switch to Higher (Vision) in AI Settings or use Cloud (Gemini).',
        engineTag: 'On-Device · ${spec.name}',
        analysis: analysis,
        isError: true,
      );
    }

    final effectiveBackend = await _resolveBackend(spec, config.backend);
    final modelPath = await modelManager.getModelPath(spec);
    final targetSignature =
        '${spec.id}|$effectiveBackend|${spec.supportsVision}';

    final nativeLoaded = await androidBridge.llmIsModelLoaded();
    final alreadyHot = nativeLoaded &&
        _loadedSignatureByBridge[androidBridge] == targetSignature;

    if (!alreadyHot) {
      _loadedSignatureByBridge[androidBridge] = null;
      onModelLoadingChanged?.call(true);
      await modelManager.beginLoadAttempt(effectiveBackend);
      try {
        await androidBridge.llmLoadModel(
          modelPath: modelPath,
          maxTokens: spec.maxTokens,
          enableVision: spec.supportsVision,
          backend: effectiveBackend,
        );
        _loadedSignatureByBridge[androidBridge] = targetSignature;
      } catch (e) {
        _loadedSignatureByBridge[androidBridge] = null;
        await modelManager.endLoadAttempt();
        onModelLoadingChanged?.call(false);
        return GuardiaReplyResult(
          text: isTaglish
              ? 'Hindi ma-load ang on-device brain (${e.toString()}). Subukan ang CPU backend sa AI Settings o lumipat muna sa Offline mode.'
              : 'Could not load the on-device brain (${e.toString()}). Try CPU backend in AI Settings or switch to Offline mode.',
          engineTag: 'On-Device · ${spec.name}',
          analysis: analysis,
          isError: true,
        );
      }
      await modelManager.endLoadAttempt();
      onModelLoadingChanged?.call(false);
    }

    final requestId = 'req_${DateTime.now().microsecondsSinceEpoch}';
    _activeLocalRequestId = requestId;

    final buffer = StringBuffer();
    final sub = androidBridge.llmEventStream.listen((event) {
      if (event.requestId != requestId) return;
      if (event.type == 'partial' && event.text.isNotEmpty) {
        buffer.write(event.text);
        final live = _sanitizeReply(buffer.toString());
        if (live.isNotEmpty) {
          onPartialToken?.call(live);
        }
      }
    });

    try {
      final fullPrompt = _composeUserPrompt(
        prompt: prompt,
        hasImage: imagePath != null && imagePath.isNotEmpty,
        isTaglish: isTaglish,
      );
      final adaptiveTemp = _effectiveTemperature(
        configured: config.temperature,
        intent: intent,
      );
      final raw = await androidBridge.llmGenerateResponse(
        requestId: requestId,
        prompt: fullPrompt,
        systemInstruction: buildSystemPrompt(
          isTaglish: isTaglish,
          intent: intent,
          analysis: analysis,
          priorAnalysis: priorAnalysis,
          compactLocal: true,
        ),
        history: buildPromptHistory(
          history,
          maxTurns: intent == ChatTurnIntent.smallTalk ? 4 : 8,
          maxCharsPerTurn: 700,
          stripTemplateHeaders: intent != ChatTurnIntent.scamScan,
        ).map((t) => {'role': t.role, 'text': t.text}).toList(growable: false),
        imagePath: imagePath,
        temperature: adaptiveTemp,
        topK: config.topK,
        topP: config.topP,
      );
      final cleaned = _sanitizeReply(raw.isNotEmpty ? raw : buffer.toString());
      return GuardiaReplyResult(
        text: cleaned.isNotEmpty
            ? cleaned
            : (isTaglish
                ? 'Walang naisagot ang on-device model. Subukan ulit.'
                : 'The on-device model returned an empty reply. Please try again.'),
        engineTag: 'On-Device · ${spec.name}',
        analysis: analysis,
      );
    } catch (e) {
      if (e.toString().toLowerCase().contains('no on-device brain loaded')) {
        _loadedSignatureByBridge[androidBridge] = null;
      }
      final partial = _sanitizeReply(buffer.toString());
      if (partial.isNotEmpty) {
        return GuardiaReplyResult(
          text: partial,
          engineTag: 'On-Device · ${spec.name}',
          analysis: analysis,
        );
      }
      return GuardiaReplyResult(
        text: isTaglish
            ? 'Nagkaproblema sa on-device AI: ${e.toString()}'
            : 'On-device AI error: ${e.toString()}',
        engineTag: 'On-Device · ${spec.name}',
        analysis: analysis,
        isError: true,
      );
    } finally {
      _activeLocalRequestId = null;
      await sub.cancel();
    }
  }

  Future<GuardiaReplyResult> _replyCloud({
    required String prompt,
    required GuardiaAiConfig config,
    required bool isTaglish,
    required ChatTurnIntent intent,
    required List<GuardiaChatMessage> history,
    required AnalysisResult? analysis,
    required AnalysisResult? priorAnalysis,
    required String? imagePath,
    ValueChanged<String>? onPartialToken,
  }) async {
    if (!config.cloudConsentAccepted) {
      return GuardiaReplyResult(
        text: isTaglish
            ? 'Kailangan muna ang iyong pahintulot bago magpadala ng text o larawan sa Cloud AI (Gemini). Buksan ang AI Settings sa itaas.'
            : 'Please accept the one-time Cloud privacy notice in AI Settings before sending messages or images to Gemini.',
        engineTag: 'Cloud',
        analysis: analysis,
        isError: true,
      );
    }

    if (!config.hasGeminiKey) {
      return GuardiaReplyResult(
        text: isTaglish
            ? 'Maglagay muna ng sarili mong libreng Gemini API key sa AI Settings (gear icon sa itaas) para magamit ang Cloud AI.'
            : 'Add your own free Gemini API key in AI Settings (gear icon above) to enable Cloud mode.',
        engineTag: 'Cloud',
        analysis: analysis,
        isError: true,
      );
    }

    final cancelToken = GeminiCancelToken();
    _activeCloudCancel = cancelToken;
    String latestStreamed = '';
    try {
      final adaptiveTemp = _effectiveTemperature(
        configured: config.temperature,
        intent: intent,
      );
      final maxTokens = switch (intent) {
        ChatTurnIntent.smallTalk => 256,
        ChatTurnIntent.followUp => 1024,
        ChatTurnIntent.generalQuestion => 1280,
        ChatTurnIntent.scamScan => 1536,
      };
      // Zero thinking budget for casual / follow-up turns keeps Gemini 2.5 snappy (<1s)
      final thinkingBudget = intent == ChatTurnIntent.scamScan ? 256 : 0;

      final res = await _cloudClient.generate(
        apiKey: config.geminiApiKey,
        systemInstruction: buildSystemPrompt(
          isTaglish: isTaglish,
          intent: intent,
          analysis: analysis,
          priorAnalysis: priorAnalysis,
          compactLocal: false,
        ),
        history: buildPromptHistory(
          history,
          maxTurns: intent == ChatTurnIntent.smallTalk ? 6 : 12,
          maxCharsPerTurn: 1400,
          stripTemplateHeaders: intent != ChatTurnIntent.scamScan,
        ),
        prompt: _composeUserPrompt(
          prompt: prompt,
          hasImage: imagePath != null && imagePath.isNotEmpty,
          isTaglish: isTaglish,
        ),
        imagePath: imagePath,
        temperature: adaptiveTemp,
        maxOutputTokens: maxTokens,
        thinkingBudget: thinkingBudget,
        onPartialToken: onPartialToken == null
            ? null
            : (partial) {
                final clean = _sanitizeReply(partial);
                if (clean.isNotEmpty) {
                  latestStreamed = clean;
                  onPartialToken(clean);
                }
              },
        cancelToken: cancelToken,
      );
      return GuardiaReplyResult(
        text: _sanitizeReply(res.text),
        engineTag: 'Cloud · Gemini',
        analysis: analysis,
      );
    } on GeminiCloudException catch (e) {
      if (e.kind == GeminiErrorKind.cancelled) {
        if (latestStreamed.isNotEmpty) {
          return GuardiaReplyResult(
            text: latestStreamed,
            engineTag: 'Cloud · Gemini',
            analysis: analysis,
          );
        }
        return GuardiaReplyResult(
          text: isTaglish ? 'Itinigil ang sagot.' : 'Generation stopped.',
          engineTag: 'Cloud',
          analysis: analysis,
        );
      }
      if (e.kind == GeminiErrorKind.network &&
          latestStreamed.trim().isNotEmpty) {
        final pauseNote = isTaglish
            ? '\n\n_(Naputol sandali ang koneksyon habang nagpalit ng app — mag-send o sabihing "ituloy" para tapusin.)_'
            : '\n\n_(Connection paused while switching apps — tap Send or ask to continue.)_';
        return GuardiaReplyResult(
          text: '${latestStreamed.trim()}$pauseNote',
          engineTag: 'Cloud · Gemini',
          analysis: analysis,
        );
      }
      return GuardiaReplyResult(
        text: e.message,
        engineTag: 'Cloud',
        analysis: analysis,
        isError: true,
      );
    } finally {
      if (identical(_activeCloudCancel, cancelToken)) {
        _activeCloudCancel = null;
      }
    }
  }

  double _effectiveTemperature({
    required double configured,
    required ChatTurnIntent intent,
  }) {
    // Respect explicit Strict mode (< 0.3) if the user intentionally dialed it down.
    if (configured < 0.3) return configured;
    return switch (intent) {
      ChatTurnIntent.scamScan => configured.clamp(0.3, 0.55),
      ChatTurnIntent.followUp => configured < 0.65 ? 0.65 : configured,
      ChatTurnIntent.generalQuestion => configured < 0.68 ? 0.68 : configured,
      ChatTurnIntent.smallTalk => configured < 0.72 ? 0.72 : configured,
    };
  }

  Future<String> _resolveBackend(
    LocalLlmModelSpec spec,
    AiComputeBackend preferred,
  ) async {
    if (spec.cpuOnly) return 'cpu';
    final crashed = await modelManager.getCrashedLoadBackend();
    if (crashed != null && crashed != 'cpu') {
      return 'cpu';
    }
    return switch (preferred) {
      AiComputeBackend.cpu => 'cpu',
      AiComputeBackend.gpu => 'gpu',
      AiComputeBackend.npu => 'npu',
      AiComputeBackend.auto => 'cpu',
    };
  }

  /// Prepares clean, alternating user/model history turns and optionally strips
  /// rigid report headers from past assistant turns so small & cloud LLMs don't
  /// get locked into repeating "### Verdict / ### Key Red Flags" during casual chat.
  @visibleForTesting
  List<GeminiChatTurn> buildPromptHistory(
    List<GuardiaChatMessage> history, {
    int maxTurns = 10,
    int maxCharsPerTurn = 1000,
    bool stripTemplateHeaders = false,
  }) {
    final clean = history
        .where((m) => !m.isError && !m.isFlagged && m.text.trim().isNotEmpty)
        .toList();
    final tail =
        clean.length > maxTurns ? clean.sublist(clean.length - maxTurns) : clean;

    final normalized = <GeminiChatTurn>[];
    for (final m in tail) {
      final role = m.isUser ? 'user' : 'model';
      if (normalized.isEmpty && role == 'model') continue;

      var text = m.text.trim();
      if (!m.isUser && stripTemplateHeaders) {
        text = _stripTemplateHeaders(text);
      }
      if (text.length > maxCharsPerTurn) {
        text = '${text.substring(0, maxCharsPerTurn)}...';
      }
      if (text.isEmpty) continue;

      if (normalized.isNotEmpty && normalized.last.role == role) {
        final prev = normalized.removeLast();
        normalized.add(GeminiChatTurn(role: role, text: '${prev.text}\n$text'));
      } else {
        normalized.add(GeminiChatTurn(role: role, text: text));
      }
    }

    // Never end history with a dangling user turn right before the new user prompt.
    if (normalized.isNotEmpty && normalized.last.role == 'user') {
      normalized.removeLast();
    }
    return List<GeminiChatTurn>.unmodifiable(normalized);
  }

  String _stripTemplateHeaders(String text) {
    final out = <String>[];
    for (final line in text.split('\n')) {
      if (_templateHeaderLineRe.hasMatch(line)) continue;
      out.add(line);
    }
    return out.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  AnalysisResult? _findLatestAnalysis(List<GuardiaChatMessage> history) {
    for (var i = history.length - 1; i >= 0; i--) {
      final a = history[i].analysis;
      if (a != null) return a;
    }
    return null;
  }

  String _composeUserPrompt({
    required String prompt,
    required bool hasImage,
    required bool isTaglish,
  }) {
    if (prompt.isNotEmpty) return prompt;
    if (hasImage) {
      return isTaglish
          ? 'Tingnan mo itong screenshot/larawan — mukha bang scam, pekeng receipt, o phishing link? Ipaliwanag mo nang malinaw.'
          : 'Take a look at this screenshot/image — does anything look like a scam, fake receipt, or phishing link? Explain naturally.';
    }
    return 'Hi Guardia!';
  }

  /// Builds a genuinely conversational, intent-aware system prompt tailored for
  /// both Cloud Gemini and compact On-Device LiteRT-LM models.
  @visibleForTesting
  String buildSystemPrompt({
    required bool isTaglish,
    required ChatTurnIntent intent,
    required AnalysisResult? analysis,
    AnalysisResult? priorAnalysis,
    bool compactLocal = false,
  }) {
    final buf = StringBuffer();

    buf.writeln(
      'You are Guardia, a warm, sharp, down-to-earth Filipino anti-scam companion.',
    );
    buf.writeln(
      isTaglish
          ? 'Talk like a helpful, calm Filipino friend in natural everyday Taglish (smooth mix of Filipino and English). Never sound robotic or stiff.'
          : 'Talk like a helpful, calm, everyday human friend in clear, plain English with Philippine context (GCash, Maya, BDO, BPI, LBC, J&T, Easytrip, Autosweep, CICC 1326, NTC 1682) only when relevant.',
    );

    switch (intent) {
      case ChatTurnIntent.smallTalk:
        buf.writeln(
          'STYLE FOR THIS MESSAGE: The user is just greeting you, thanking you, or reacting casually. '
          'Reply warmly in 1 to 2 short, natural human sentences matching their vibe. '
          'STRICTLY DO NOT use headings (no "Verdict", "Key Red Flags", or "What To Do Next"), '
          'DO NOT use bullet lists, and DO NOT lecture them about scams or hotlines.',
        );
        break;

      case ChatTurnIntent.followUp:
        buf.writeln(
          'STYLE FOR THIS MESSAGE: The user is asking a conversational follow-up about the earlier chat. '
          'Answer their exact question directly and naturally like a real person explaining to a friend — '
          'use plain short paragraphs (and bullets only if truly needed). '
          'STRICTLY DO NOT repeat a "Verdict / Key Red Flags / What To Do Next" template.',
        );
        break;

      case ChatTurnIntent.generalQuestion:
        buf.writeln(
          'STYLE FOR THIS MESSAGE: Chat naturally and directly like a knowledgeable human friend. '
          'Keep your answer clear, practical, and easy to read without forcing any rigid "Verdict / Key Red Flags / What To Do Next" template.',
        );
        break;

      case ChatTurnIntent.scamScan:
        buf.writeln(
          compactLocal
              ? 'STYLE FOR THIS MESSAGE: The user wants you to check a suspicious text, link, or screenshot. '
                  'Give a clear, friendly bottom line first, then briefly explain the exact red flags and 2-3 practical next steps in plain language. Stay warm and natural, not robotic.'
              : 'STYLE FOR THIS MESSAGE: The user submitted a suspicious message, link, or screenshot to inspect. '
                  'Start with a clear, human bottom line on whether it looks risky or safe, explain the specific red flags plainly (like talking to a friend or parent), and share 2-3 concrete next steps (mention CICC 1326 or NTC 1682 only when relevant). Keep it concise and easy to scan — avoid robotic boilerplate.',
        );
        break;
    }

    buf.writeln(
      'Safety: Never invent phone numbers or bank hotlines. Never guarantee 100% safety — when money or accounts are at stake, remind them to verify inside the official app. Avoid excessive asterisks.',
    );

    if (analysis != null) {
      buf.writeln('\n--- GROUNDED OFFLINE SCANNER FINDINGS ---');
      _appendAnalysisSummary(buf, analysis, compact: compactLocal);
      buf.writeln(
        'Ground your explanation in these findings naturally without copying them robotically.',
      );
    } else if (priorAnalysis != null && intent == ChatTurnIntent.followUp) {
      buf.writeln('\n--- EARLIER SCAN CONTEXT (BACKGROUND ONLY — DO NOT RE-FORMAT AS A NEW REPORT) ---');
      _appendAnalysisSummary(buf, priorAnalysis, compact: true);
    }

    return buf.toString().trim();
  }

  void _appendAnalysisSummary(
    StringBuffer buf,
    AnalysisResult a, {
    required bool compact,
  }) {
    buf.writeln('Risk: ${a.riskLevel.name.toUpperCase()} (${a.score}/100)');
    if (a.detectedBrand != null && a.detectedBrand!.isNotEmpty) {
      buf.writeln('Mentioned Brand: ${a.detectedBrand}');
    }
    if (a.flags.isNotEmpty) {
      buf.writeln('Flags:');
      for (final f in a.flags.take(compact ? 4 : 6)) {
        buf.writeln('- ${f.title}: ${f.explanation}');
      }
    }
    if (a.detectedUrls.isNotEmpty) {
      buf.writeln('URLs (defanged):');
      for (final u in a.detectedUrls.take(3)) {
        final x = LinkXray.inspect(u);
        buf.writeln(
          '- ${x.defangedHost} (official: ${x.officialDomain ?? 'none'}, ${x.verdictEn})',
        );
      }
    }
  }

  bool _couldContainScamPayload(String text) {
    if (text.isEmpty) return false;
    if (_urlOrDomainRe.hasMatch(text)) return true;
    if (text.length <= 72 && _smallTalkPhraseRe.hasMatch(text)) return false;
    if (text.length >= 20) return true;
    final lower = text.toLowerCase();
    return lower.contains('otp') ||
        lower.contains('mpin') ||
        lower.contains('gcash') ||
        lower.contains('maya') ||
        lower.contains('scatter') ||
        lower.contains('jili');
  }

  String _replySmallTalkOffline(String raw, {required bool isTaglish}) {
    final q = raw.trim().toLowerCase();
    if (RegExp(r'\b(?:thank|thanks|ty|tysm|thx|tenkyu|tengkyu|salamat|appreciate)\b')
        .hasMatch(q)) {
      return isTaglish
          ? 'Walang anuman! Ingat lagi, at i-send mo lang dito anytime kapag may kahina-hinalang text, link, o screenshot.'
          : 'You\'re very welcome! Stay safe out there, and just drop any sketchy text, link, or screenshot here anytime.';
    }
    if (RegExp(r'\b(?:bye|goodbye|ingat|take\s*care|see\s*ya|see\s*you)\b')
        .hasMatch(q)) {
      return isTaglish
          ? 'Sige, ingat ka palagi! Nandito lang ako kapag may ipapa-check ka ulit.'
          : 'Take care and stay safe! I\'m right here whenever you need something checked.';
    }
    if (RegExp(r'\b(?:hi+|hey+|hello+|yo+|uy+|kamusta|kumusta|musta|good\s*(?:morning|afternoon|evening)|magandang)\b')
        .hasMatch(q)) {
      return isTaglish
          ? 'Hello! Ayos naman ako. May kahina-hinalang text, link, o screenshot ka bang gusto ipa-check, o may tanong ka lang?'
          : 'Hey there! Doing great — got a suspicious text, link, or screenshot you want me to check, or just have a question?';
    }
    if (RegExp(r'\b(?:haha+|hehe+|lol+|lmao+|nice|cool|awesome|great|wow|grabe)\b')
        .hasMatch(q)) {
      return isTaglish
          ? 'Haha diba! Sabihin mo lang kung may iba ka pang gustong ipa-check o itanong.'
          : 'Right? Just let me know if there\'s anything else you want me to look into.';
    }
    return isTaglish
        ? 'Sige po, noted! I-message mo lang ako ulit anytime kapag may ipapa-check ka.'
        : 'Got it! Just message me again anytime you want a second pair of eyes on something.';
  }

  String _explainPriorAnalysisOffline(
    AnalysisResult prior, {
    required bool isTaglish,
  }) {
    final buf = StringBuffer();
    if (isTaglish) {
      buf.writeln(
        'Ganito kung bakit ${prior.riskLevel == RiskLevel.high ? 'mataas ang scam risk' : 'kahina-hinala'} (${prior.score}/100) yung huli nating sinuri:',
      );
    } else {
      buf.writeln(
        'Here\'s a closer look at why that last message scored ${prior.score}/100 (${prior.riskLevel.name} risk):',
      );
    }

    if (prior.flags.isNotEmpty) {
      for (final f in prior.flags.take(5)) {
        buf.writeln('• **${f.title}**: ${f.explanation}');
      }
    }
    if (prior.detectedUrls.isNotEmpty) {
      for (final url in prior.detectedUrls.take(2)) {
        final xray = LinkXray.inspect(url);
        buf.writeln(
          isTaglish
              ? '• Tungkol sa link na `${xray.defangedHost}` — ${xray.verdictTaglish}'
              : '• About the link `${xray.defangedHost}` — ${xray.verdictEn}',
        );
      }
    }
    buf.write(
      isTaglish
          ? '\nKung gusto mo ng mas malalim na back-and-forth na paliwanag, puwede ka ring lumipat sa On-Device AI o Cloud (Gemini) sa taas.'
          : '\nIf you want a deeper back-and-forth explanation, you can also switch to On-Device AI or Cloud (Gemini) using the engine pill above.',
    );
    return buf.toString().trim();
  }

  String _answerOfflineQuestion(String raw, {required bool isTaglish}) {
    final q = raw.toLowerCase();

    if (q.contains('gambling') ||
        q.contains('scatter') ||
        q.contains('jili') ||
        q.contains('slots') ||
        q.contains('casino') ||
        q.contains('sabong') ||
        q.contains('pogo') ||
        q.contains('sugal') ||
        q.contains('super ace') ||
        q.contains('pagcor') ||
        q.contains('h92hk2hek')) {
      return isTaglish
          ? 'Yung mga text na "FREE 100 / Unli Scatter / JILI VIP" at random links (gaya ng `h92hk2hek[.]com`) ay ilegal na gambling spam na madalas may kasamang GCash/Maya phishing.\n\n'
              'Huwag i-click ang link at huwag i-link ang e-wallet mo. Puwede mo ring i-on ang **Web Guard** para harangin agad ang mga ganitong site, at i-report sa **NTC (`1682`)** o **CICC (`1326`)**.'
          : 'Those "Free 100 / Unli Scatter / JILI VIP" texts and random burner links (like `h92hk2hek[.]com`) are illegal gambling spam often wired to phish GCash/Maya accounts.\n\n'
              'Don\'t tap the link or connect any wallet. You can also turn on Guardia **Web Guard** to block these domains automatically, and report them to **NTC (`1682`)** or **CICC (`1326`)**.';
    }

    if (q.contains('ola') ||
        q.contains('loan') ||
        q.contains('lending') ||
        q.contains('utang') ||
        q.contains('pautang') ||
        q.contains('debt') ||
        q.contains('shaming') ||
        q.contains('harass')) {
      return isTaglish
          ? 'Sa mga predatory OLA o loan harassment, ilegal sa ilalim ng Data Privacy Act (RA 10173) at SEC MC 18 ang pagkuha ng contacts mo para ipahiya ka.\n\n'
              'Tanggalin agad ang Contacts, Storage, at SMS permissions ng app sa Android Settings → Apps, i-screenshot ang mga banta, at i-report sa **NPC (`privacy.gov.ph`)**, **SEC (`sec.gov.ph`)**, **PNP-ACG (`(02) 8414-1560`)**, at **CICC (`1326`)**.'
          : 'Predatory lending apps harvesting your contacts to shame you violate the Data Privacy Act (RA 10173) and SEC MC 18.\n\n'
              'Revoke the app\'s Contacts, Storage, and SMS permissions in Android Settings → Apps right away, screenshot every threat, and report them to **NPC (`privacy.gov.ph`)**, **SEC (`sec.gov.ph`)**, **PNP-ACG (`(02) 8414-1560`)**, and **CICC (`1326`)**.';
    }

    if (q.contains('wrong send') ||
        q.contains('maling padala') ||
        q.contains('afasa') ||
        q.contains('12010') ||
        q.contains('money mule') ||
        q.contains('paupa') ||
        q.contains('rent account') ||
        q.contains('refund')) {
      return isTaglish
          ? 'Mag-ingat sa "wrong send" refund trap — huwag kailanman mag-refund sa ibang mobile number. Tingnan muna ang totoong in-app balance mo at hayaang official GCash/Maya support ang mag-handle ng dispute.\n\n'
              'Tandaan din sa ilalim ng **AFASA (RA 12010)**, mabigat na krimen ang pagpapaupa o pagpapagamit ng sarili mong e-wallet/bank account bilang money mule. I-report agad sa official support at **CICC (`1326`)**.'
          : 'Watch out for "wrong send" refund traps — never send money back to a different number. Check your actual in-app balance first and let official GCash/Maya support resolve disputes.\n\n'
              'Also remember: under **AFASA (RA 12010)**, letting strangers rent or route money through your personal account as a money mule is a serious crime. Report suspicious transfers to official support and **CICC (`1326`)**.';
    }

    if (q.contains('easytrip') ||
        q.contains('autosweep') ||
        q.contains('rfid') ||
        q.contains('toll') ||
        q.contains('slex') ||
        q.contains('nlex') ||
        q.contains('skyway') ||
        q.contains('etravel') ||
        q.contains('dfa') ||
        q.contains('passport') ||
        q.contains('mmda')) {
      return isTaglish
          ? 'Uso ngayon ang pekeng text na "deactivated" daw ang RFID o may unpaid toll link para nakawin ang card details at OTP mo. At tandaan: **100% LIBRE ang eTravel (`etravel.gov.ph`)** — scam ang kahit anong site na naniningil ng bayad.\n\n'
              'Laging direkta sa opisyal na site mag-check: `easytrip.ph`, `autosweeprfid.com`, `etravel.gov.ph`, `dfa.gov.ph`, o `mmda.gov.ph` (`136`).'
          : 'Fake RFID/toll suspension texts try to steal your card details and OTP through lookalike links — and remember, **eTravel (`etravel.gov.ph`) is 100% FREE**, so any site charging a fee is a scam.\n\n'
              'Always check directly on the official site: `easytrip.ph`, `autosweeprfid.com`, `etravel.gov.ph`, `dfa.gov.ph`, or `mmda.gov.ph` (`136`).';
    }

    if (q.contains('hotline') ||
        q.contains('report') ||
        q.contains('police') ||
        q.contains('nbi') ||
        q.contains('cicc') ||
        q.contains('ntc') ||
        q.contains('na-scam') ||
        q.contains('scammed') ||
        q.contains('tulong')) {
      return isTaglish
          ? 'Heto ang mga opisyal na PH hotlines na puwede mong tawagan agad:\n'
              '• **CICC Cybercrime**: `1326` (24/7)\n'
              '• **NTC Anti-Spam**: `1682` / `kontrascam@ntc.gov.ph`\n'
              '• **PNP-ACG**: `(02) 8414-1560`\n'
              '• **NBI Cybercrime**: `(02) 8523-8231`\n'
              '• **GCash Help Center**: `2882` (sa official app lang)\n\n'
              'Kung naibigay mo ang OTP o na-click ang link, palitan agad ang MPIN/password at i-lock ang account mo sa official app.'
          : 'Here are the verified Philippine anti-scam hotlines:\n'
              '• **CICC Cybercrime**: `1326` (24/7)\n'
              '• **NTC Anti-Spam**: `1682` / `kontrascam@ntc.gov.ph`\n'
              '• **PNP-ACG**: `(02) 8414-1560`\n'
              '• **NBI Cybercrime**: `(02) 8523-8231`\n'
              '• **GCash Support**: `2882` (verify inside the official app)\n\n'
              'If you already shared an OTP or tapped a link, change your MPIN/password immediately and freeze your account inside the official app.';
    }

    if (q.contains('deepfake') ||
        q.contains('video call') ||
        q.contains('voice') ||
        q.contains('mukha')) {
      return isTaglish
          ? 'Para mahuli ang deepfake sa video call, buksan ang **Deepfake** tab ni Guardia para sa live on-device face scan — tapos ipa-**Hand-Wave** sila sa harap ng mukha, ipa-lingon nang patagilid (**Side-Profile**), at magtanong ng personal na memorya bago magpadala ng pera.'
          : 'To catch a video call deepfake, turn on Guardia\'s **Deepfake** tab for live on-device scanning, then ask them to wave a hand slowly across their face, turn sideways (side-profile test), and answer a personal question only the real person would know.';
    }

    if (q.contains('gcash') ||
        q.contains('maya') ||
        q.contains('otp') ||
        q.contains('mpin') ||
        q.contains('bank') ||
        q.contains('bdo') ||
        q.contains('bpi')) {
      return isTaglish
          ? 'Hindi kailanman humihingi ng 6-digit OTP, MPIN, o CVV ang GCash, Maya, o kahit anong bangko — at huwag mag-login sa SMS links dahil madaling i-spoof ang sender name. Buksan mismo ang official app, o i-paste dito yung buong message para ma-check natin.'
          : 'GCash, Maya, and banks will never ask for your 6-digit OTP, MPIN, or CVV — and never log in through SMS links since sender IDs can be spoofed. Open the official app directly, or paste the exact text here and I\'ll check it with you.';
    }

    if (q.contains('parcel') ||
        q.contains('delivery') ||
        q.contains('lbc') ||
        q.contains('j&t') ||
        q.contains('flash') ||
        q.contains('customs')) {
      return isTaglish
          ? 'Yung mga text na may maliit na "redelivery fee" (₱35–₱150) sa random link ay card-stealing scam. Laging sa loob lang ng official Shopee, Lazada, LBC, o J&T app tingnan ang tracking mo.'
          : 'Those small "redelivery fee" SMS links are card-phishing traps. Always check parcel tracking directly inside the official Shopee, Lazada, LBC, or J&T app.';
    }

    if (q.contains('link') || q.contains('url') || q.contains('website')) {
      return isTaglish
          ? 'I-paste lang dito yung link o buong text — bubusisiin agad ng Link X-Ray ang totoong domain nang hindi mo kailangang i-click!'
          : 'Paste the link or full message right here — Link X-Ray will inspect the real destination offline with zero clicks!';
    }

    for (final item in LearnContent.sampleScams) {
      if (q.contains(item.chipLabel.toLowerCase()) ||
          q.contains(item.category.toLowerCase())) {
        return '${item.title}: ${item.lessonTaglish}';
      }
    }

    return isTaglish
        ? 'Naka-Offline Mode ako ngayon kaya deterministic scam rules at PH guides lang ang nasasagot ko. I-paste lang dito ang text/link na gusto mong ipa-check, o lumipat sa **On-Device AI** o **Cloud (Gemini)** sa taas para makapag-usap tayo nang mas natural at full conversation!'
        : 'I\'m in Offline Mode right now, so I handle instant scam/link checks and PH safety guides locally. Paste any text or link to inspect, or switch to **On-Device AI** or **Cloud (Gemini)** above for full open-ended conversation!';
  }

  String _sanitizeReply(String raw) {
    return raw
        .replaceAll(_thinkTagRe, '')
        .replaceAll(RegExp(r'<\|[^|]+\|>'), '')
        .replaceAll(RegExp(r'</?(?:start_of_turn|end_of_turn|eos|bos)>'), '')
        .trim();
  }
}
