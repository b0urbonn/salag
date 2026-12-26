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

/// Unified 3-tier AI ModelGateway for **Guardia**:
/// 1. **Offline (Default)** — 100% zero-network deterministic PH scam analyzer,
///    Link X-Ray dissector, PH scam knowledge base, and bundled LiteRT
///    deepfake/face photo scanner.
/// 2. **On-Device (Local)** — Downloadable `.litertlm` brains running privately
///    via Android LiteRT-LM (`GuardiaLlmEngine`), with Rules-before-LLM grounding
///    and live token streaming.
/// 3. **Cloud (Gemini)** — Bring-your-own-key Gemini REST API with 4-model
///    free-tier fallback, multimodal Vision, explicit privacy consent gate, and
///    Rules-before-LLM grounding.
class GuardiaChatEngine {
  GuardiaChatEngine({
    required this.androidBridge,
    required this.modelManager,
    GeminiCloudClient? cloudClient,
  }) : _cloudClient = cloudClient ?? GeminiCloudClient();

  final AndroidBridge androidBridge;
  final LocalModelManager modelManager;
  final GeminiCloudClient _cloudClient;

  GeminiCancelToken? _activeCloudCancel;
  String? _activeLocalRequestId;

  Future<void> stopActiveGeneration() async {
    _activeCloudCancel?.cancel();
    _activeCloudCancel = null;
    if (_activeLocalRequestId != null) {
      _activeLocalRequestId = null;
      await androidBridge.llmCancelGeneration();
    }
  }

  /// Generates a Guardia AI reply using the currently selected engine mode.
  Future<GuardiaReplyResult> reply({
    required String prompt,
    required GuardiaAiConfig config,
    required AppLanguage language,
    required List<GuardiaChatMessage> history,
    ScamAnalyzer? analyzer,
    AnalysisResult? precomputedAnalysis,
    String? imagePath,
    ValueChanged<String>? onPartialToken,
  }) async {
    final trimmed = prompt.trim();
    final isTl = language == AppLanguage.taglish;

    // 1. Always run deterministic local rules first (Rules-before-LLM cascade!)
    AnalysisResult? analysis = precomputedAnalysis;
    if (analysis == null && analyzer != null && _looksScannable(trimmed)) {
      final candidate = analyzer.analyze(trimmed, source: 'chat');
      if (candidate.flags.isNotEmpty ||
          candidate.detectedUrls.isNotEmpty ||
          trimmed.length >= 42) {
        analysis = candidate;
      }
    }

    switch (config.engineMode) {
      case AiEngineMode.offline:
        return _replyOffline(
          prompt: trimmed,
          isTaglish: isTl,
          analysis: analysis,
          imagePath: imagePath,
        );

      case AiEngineMode.local:
        return _replyLocal(
          prompt: trimmed,
          config: config,
          isTaglish: isTl,
          history: history,
          analysis: analysis,
          imagePath: imagePath,
          onPartialToken: onPartialToken,
        );

      case AiEngineMode.cloud:
        return _replyCloud(
          prompt: trimmed,
          config: config,
          isTaglish: isTl,
          history: history,
          analysis: analysis,
          imagePath: imagePath,
        );
    }
  }

  Future<GuardiaReplyResult> _replyOffline({
    required String prompt,
    required bool isTaglish,
    required AnalysisResult? analysis,
    required String? imagePath,
  }) async {
    final sections = <String>[];

    // If an image is attached in Offline mode, run Guardia's bundled on-device
    // LiteRT face/deepfake model immediately and explain Vision mode options.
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
              ? 'Offline Mode: Walang mukhang nakita para sa deepfake check. Para ipabasa at ipa-analyze ang text/receipt sa screenshot, piliin ang On-Device (Higher Vision) o Cloud (Gemini) sa engine pill sa itaas.'
              : 'Offline Mode: No face detected for deepfake analysis. To read text, GCash receipts, or chat screenshots, switch the engine pill above to On-Device (Higher Vision) or Cloud (Gemini).',
        );
      }
    }

    // Grounded Scam Check + Link X-Ray analysis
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
        buf.writeln('Verdict:');
        buf.writeln(
          '**${analysis.riskLevel.labelTaglish} (${analysis.score}/100)** — Offline Scam Analysis$brandSuffix. ${analysis.riskLevel.secondOpinionSummary}',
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
            'No major offline triggers matched, but stay cautious.',
        };
        buf.writeln('Verdict:');
        buf.writeln(
          '**$label (${analysis.score}/100)** — Offline Scam Analysis$brandSuffix. $summaryEn',
        );
      }

      if (analysis.flags.isNotEmpty) {
        buf.writeln(
          isTaglish ? '\nMga nakitang red flags:' : '\nRed flags spotted:',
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
          isTaglish ? '\nAno ang dapat gawin:' : '\nWhat to do next:',
        );
        for (final step in analysis.actionSteps.take(3)) {
          buf.writeln('• $step');
        }
      }
      sections.add(buf.toString().trim());
    } else if (prompt.isNotEmpty) {
      // Built-in PH Anti-Scam Knowledge Base Q&A (100% offline!)
      sections.add(_answerOfflineQuestion(prompt, isTaglish: isTaglish));
    }

    if (sections.isEmpty) {
      sections.add(
        isTaglish
            ? 'Mag-paste o mag-forward ng kahina-hinalang text, link, o screenshot para masuri agad ng Guardia.'
            : 'Paste or forward any suspicious text, link, or screenshot and Guardia will inspect it right away.',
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
    required List<GuardiaChatMessage> history,
    required AnalysisResult? analysis,
    required String? imagePath,
    ValueChanged<String>? onPartialToken,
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

    // Ensure native model is loaded with crash-recovery guard
    await modelManager.beginLoadAttempt(effectiveBackend);
    try {
      await androidBridge.llmLoadModel(
        modelPath: modelPath,
        maxTokens: spec.maxTokens,
        enableVision: spec.supportsVision,
        backend: effectiveBackend,
      );
    } catch (e) {
      await modelManager.endLoadAttempt();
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

    final requestId = 'req_${DateTime.now().microsecondsSinceEpoch}';
    _activeLocalRequestId = requestId;

    final buffer = StringBuffer();
    final sub = androidBridge.llmEventStream.listen((event) {
      if (event.requestId != requestId) return;
      if (event.type == 'partial' && event.text.isNotEmpty) {
        buffer.write(event.text);
        onPartialToken?.call(buffer.toString());
      }
    });

    try {
      final fullPrompt = _composeUserPrompt(
        prompt: prompt,
        hasImage: imagePath != null && imagePath.isNotEmpty,
        isTaglish: isTaglish,
      );
      final raw = await androidBridge.llmGenerateResponse(
        requestId: requestId,
        prompt: fullPrompt,
        systemInstruction: _buildSystemPrompt(
          isTaglish: isTaglish,
          analysis: analysis,
        ),
        history: _recentTurns(history)
            .map((t) => {'role': t.role, 'text': t.text})
            .toList(growable: false),
        imagePath: imagePath,
        temperature: config.temperature,
        topK: config.topK,
        topP: config.topP,
      );
      final cleaned = _sanitizeReply(raw.isNotEmpty ? raw : buffer.toString());
      return GuardiaReplyResult(
        text: cleaned.isNotEmpty
            ? cleaned
            : (isTaglish ? 'Walang naisagot ang on-device model. Subukan ulit.' : 'The on-device model returned an empty reply. Please try again.'),
        engineTag: 'On-Device · ${spec.name}',
        analysis: analysis,
      );
    } catch (e) {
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
    required List<GuardiaChatMessage> history,
    required AnalysisResult? analysis,
    required String? imagePath,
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
    try {
      final res = await _cloudClient.generate(
        apiKey: config.geminiApiKey,
        systemInstruction: _buildSystemPrompt(
          isTaglish: isTaglish,
          analysis: analysis,
        ),
        history: _recentTurns(history),
        prompt: _composeUserPrompt(
          prompt: prompt,
          hasImage: imagePath != null && imagePath.isNotEmpty,
          isTaglish: isTaglish,
        ),
        imagePath: imagePath,
        temperature: config.temperature,
        cancelToken: cancelToken,
      );
      return GuardiaReplyResult(
        text: res.text,
        engineTag: 'Cloud · Gemini',
        analysis: analysis,
      );
    } on GeminiCloudException catch (e) {
      if (e.kind == GeminiErrorKind.cancelled) {
        return GuardiaReplyResult(
          text: isTaglish ? 'Itinigil ang sagot.' : 'Generation stopped.',
          engineTag: 'Cloud',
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

  List<GeminiChatTurn> _recentTurns(List<GuardiaChatMessage> history) {
    final clean = history
        .where((m) => !m.isError && !m.isFlagged && m.text.trim().isNotEmpty)
        .toList();
    final tail = clean.length > 8 ? clean.sublist(clean.length - 8) : clean;
    return tail
        .map(
          (m) => GeminiChatTurn(
            role: m.isUser ? 'user' : 'model',
            text: m.text.length > 800 ? '${m.text.substring(0, 800)}...' : m.text,
          ),
        )
        .toList(growable: false);
  }

  String _composeUserPrompt({
    required String prompt,
    required bool hasImage,
    required bool isTaglish,
  }) {
    if (prompt.isNotEmpty) return prompt;
    if (hasImage) {
      return isTaglish
          ? 'Suriin ang larawan/screenshot na ito. May senyales ba ng scam, pekeng receipt, phishing link, o impersonation? Ipaliwanag nang malinaw.'
          : 'Analyze this image/screenshot for Philippine scam red flags, fake payment receipts, phishing links, or impersonation. Explain clearly what to watch out for.';
    }
    return 'Help me stay safe from scams.';
  }

  String _buildSystemPrompt({
    required bool isTaglish,
    required AnalysisResult? analysis,
  }) {
    final buf = StringBuffer()
      ..writeln(
        'You are Guardia, a calm, trustworthy Philippine anti-scam assistant.',
      )
      ..writeln(
        isTaglish
            ? 'Respond in clear, friendly, natural Taglish (everyday Filipino + English) that is easy for parents and seniors to scan.'
            : 'Respond in clear, calm, plain English with Philippine context (GCash, Maya, BDO, BPI, LBC, J&T, Easytrip, Autosweep, BSP, SEC, NPC, NBI, PNP-ACG, CICC 1326, NTC 1682, PAGCOR).',
      )
      ..writeln(
        'Always structure your reply in this tight, scannable 3-section format:\n'
        '### Verdict\n'
        '1 clear sentence stating the risk and bottom line.\n'
        '### Key Red Flags\n'
        '- 2 to 4 short, specific bullets.\n'
        '### What To Do Next\n'
        '1. 2 to 3 concrete steps (mention verified PH hotlines like CICC 1326 or NTC 1682 when relevant).',
      )
      ..writeln(
        'Formatting & Safety Rules: Keep answers concise and clear. Do not wrap entire paragraphs in excessive asterisks. Never invent phone numbers or bank hotlines. Never guarantee 100% safety — always remind the user to verify inside the official app or call the official hotline.',
      );

    if (analysis != null) {
      buf.writeln('\n--- GROUNDED OFFLINE SCANNER REPORT ---');
      buf.writeln(
        'Risk Level: ${analysis.riskLevel.name.toUpperCase()} (Score: ${analysis.score}/100)',
      );
      if (analysis.detectedBrand != null) {
        buf.writeln('Impersonated/Mentioned Brand: ${analysis.detectedBrand}');
      }
      if (analysis.flags.isNotEmpty) {
        buf.writeln('Triggered Red Flags:');
        for (final f in analysis.flags) {
          buf.writeln('- ${f.title}: ${f.explanation}');
        }
      }
      if (analysis.detectedUrls.isNotEmpty) {
        buf.writeln('Detected URLs (defanged):');
        for (final u in analysis.detectedUrls) {
          final x = LinkXray.inspect(u);
          buf.writeln(
            '- ${x.defangedHost} (official: ${x.officialDomain ?? 'none'}, ${x.verdictEn})',
          );
        }
      }
      buf.writeln(
        'Use these grounded findings to explain clearly WHY this message is risky or safe and what exact steps to take.',
      );
    }

    return buf.toString();
  }

  bool _looksScannable(String text) {
    if (text.isEmpty) return false;
    final lower = text.toLowerCase();
    // Skip very short greetings/questions unless they contain URLs or scam tokens
    if (text.length < 24 &&
        !lower.contains('http') &&
        !lower.contains('.xyz') &&
        !lower.contains('.com') &&
        !lower.contains('.ph') &&
        !lower.contains('otp') &&
        !lower.contains('gcash') &&
        !lower.contains('maya')) {
      return false;
    }
    return true;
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
          ? 'Illegal Online Gambling & "Scatter" SMS Spam:\n'
              '• Ang mga text na "FREE 100 / Unli Scatter / JILI VIP" at random burner links (tulad ng `h92hk2hek[.]com`) ay ilegal at madalas gamitin sa GCash/Maya phishing.\n'
              '• Huwag i-click ang link, huwag i-link ang GCash o bangko, at i-block ang sender o prefix sa Guardia CallBlock/SMS.\n'
              '\nAno ang dapat gawin:\n'
              '• I-report ang spam SMS sa **NTC Anti-Spam (`1682`)** o `kontrascam@ntc.gov.ph`.\n'
              '• I-report sa **CICC (`1326`)** at **PAGCOR (`online@pagcor.ph`)** — i-verify ang lisensyadong site sa `pagcor.ph` lang.'
          : 'Illegal Online Gambling & "Scatter" SMS Spam:\n'
              '• Unsolicited "Free 100 / Unli Scatter / JILI VIP" texts and random burner domains (like `h92hk2hek[.]com`) are illegal gambling blasts often wired to steal GCash/Maya credentials.\n'
              '• Never tap the link, never connect your e-wallet, and block the sender or prefix in Guardia SMS/CallBlock.\n'
              '\nWhat to do next:\n'
              '• Report spam SMS to **NTC Anti-Spam (`1682`)** or `kontrascam@ntc.gov.ph`.\n'
              '• Report illegal gambling sites to **CICC (`1326`)** and **PAGCOR (`online@pagcor.ph`)** (check licensed operators only at `pagcor.ph`).';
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
          ? 'Predatory OLA Loan Scams & Debt-Shaming Harassment:\n'
              '• I-verify muna ang anumang lending app sa listahan ng **SEC (`sec.gov.ph`)** bago mag-install o magpasa ng valid ID.\n'
              '• Ilegal sa ilalim ng Data Privacy Act (RA 10173) at SEC MC 18 ang pag-access ng phonebook para ipahiya ka sa pamilya o katrabaho.\n'
              '\nAno ang dapat gawin:\n'
              '• Tanggalin ang Contacts, Storage, at SMS permission ng app sa Android Settings → Apps.\n'
              '• I-screenshot lahat ng banta at i-report sa **NPC (`privacy.gov.ph`)**, **SEC (`sec.gov.ph`)**, **PNP-ACG (`(02) 8414-1560`)**, at **CICC (`1326`)**.'
          : 'Predatory OLA Loan Scams & Debt-Shaming Harassment:\n'
              '• Always verify every lending app on the official **SEC (`sec.gov.ph`)** list before installing or uploading IDs.\n'
              '• Harvesting your phonebook to shame you to family or coworkers violates the Data Privacy Act (RA 10173) and SEC MC 18.\n'
              '\nWhat to do next:\n'
              '• Immediately revoke the app\'s Contacts, Storage, and SMS permissions in Android Settings → Apps.\n'
              '• Screenshot every threat and report to **NPC (`privacy.gov.ph`)**, **SEC (`sec.gov.ph`)**, **PNP-ACG (`(02) 8414-1560`)**, and **CICC (`1326`)**.';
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
          ? 'GCash "Wrong Send" Refund Trap & AFASA (RA 12010):\n'
              '• **Wrong-Send Trap**: May magpapadala ng pekeng "You received" text o nakaw na pera at magmamakaawang i-refund mo sa *ibang* mobile number. Huwag kailanman magpadala sa third-party number — tingnan ang totoong in-app balance at ipa-handle sa official GCash/Maya support.\n'
              '• **AFASA (RA 12010) Money-Mule Warning**: Mabigat na krimen (kulong at malaking multa) ang pagpapagamit, pagpapaupa, o pagbebenta ng GCash, Maya, o bank account bilang money mule.\n'
              '\nAno ang dapat gawin:\n'
              '• Huwag ibigay ang OTP/MPIN at huwag pumayag na "daanan" ng pera ng iba ang account mo.\n'
              '• I-report agad sa official e-wallet/bank help center at **CICC (`1326`)**.'
          : 'GCash "Wrong Send" Refund Trap & AFASA (RA 12010):\n'
              '• **Wrong-Send Trap**: Scammers send a fake receipt or stolen funds and pressure you to "refund" to a *different* number. Never send money to a third-party account — check your real in-app balance and let official GCash/Maya support handle disputes.\n'
              '• **AFASA (RA 12010) Money-Mule Warning**: Under the Anti-Financial Account Scamming Act (RA 12010), renting out, selling, or lending your GCash, Maya, or bank account as a money mule is a **serious criminal offense** with prison time and heavy fines.\n'
              '\nWhat to do next:\n'
              '• Never let strangers route transfers through your personal account.\n'
              '• Report suspicious transfers through your official app support and **CICC (`1326`)**.';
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
          ? 'Easytrip / Autosweep RFID & eTravel / DFA Smishing:\n'
              '• Pekeng text ang nagbabantang "deactivated" ang RFID o may maliit na unpaid toll sa random link para nakawin ang card details at OTP mo.\n'
              '• Ang **eTravel (`etravel.gov.ph`) ay 100% LIBRE** — scam ang anumang website na naniningil para sa eTravel QR code.\n'
              '\nOpisyal na websites (huwag sa SMS link):\n'
              '• Easytrip: `easytrip.ph` · Autosweep: `autosweeprfid.com`\n'
              '• eTravel: `etravel.gov.ph` · DFA: `dfa.gov.ph` / `passport.gov.ph` · MMDA: `mmda.gov.ph` (Hotline `136`)'
          : 'Easytrip / Autosweep RFID & eTravel / DFA Smishing:\n'
              '• Fake SMS warn that your RFID tag will be suspended for a small unpaid toll to steal your debit/credit card and OTP.\n'
              '• **eTravel (`etravel.gov.ph`) is 100% FREE** — any site charging a fee for an eTravel QR code is a scam.\n'
              '\nOfficial channels (never tap SMS links):\n'
              '• Easytrip: `easytrip.ph` · Autosweep: `autosweeprfid.com`\n'
              '• eTravel: `etravel.gov.ph` · DFA: `dfa.gov.ph` / `passport.gov.ph` · MMDA: `mmda.gov.ph` (Hotline `136`)';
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
          ? 'Opisyal na PH Anti-Scam Hotlines:\n'
              '• **CICC Cybercrime Hotline**: `1326` (24/7 libre)\n'
              '• **NTC Anti-Spam Hotline**: `1682` / `kontrascam@ntc.gov.ph`\n'
              '• **PNP Anti-Cybercrime Group (PNP-ACG)**: `(02) 8414-1560`\n'
              '• **NBI Cybercrime Division**: `(02) 8523-8231`\n'
              '• **PAGCOR Illegal Gambling Report**: `online@pagcor.ph`\n'
              '• **GCash Help Center**: `2882` (sa official GCash app lang)\n'
              '\nAno ang dapat gawin:\n'
              '• Kung nagbigay ng OTP o nag-click ng link, palitan agad ang MPIN/password at i-freeze ang account sa official app.'
          : 'Official Philippine Anti-Scam Hotlines:\n'
              '• **CICC Cybercrime Hotline**: `1326` (24/7)\n'
              '• **NTC Anti-Spam Hotline**: `1682` / `kontrascam@ntc.gov.ph`\n'
              '• **PNP Anti-Cybercrime Group (PNP-ACG)**: `(02) 8414-1560`\n'
              '• **NBI Cybercrime Division**: `(02) 8523-8231`\n'
              '• **PAGCOR Illegal Gambling Report**: `online@pagcor.ph`\n'
              '• **GCash Support**: `2882` (verify inside the official app)\n'
              '\nWhat to do next:\n'
              '• If you shared an OTP or tapped a link, immediately change your MPIN/password and lock your account inside the official app.';
    }

    if (q.contains('deepfake') ||
        q.contains('video call') ||
        q.contains('voice') ||
        q.contains('mukha')) {
      return isTaglish
          ? 'Paano mahuli ang Deepfake sa Video Call:\n'
              '• Gamitin ang **Deepfake** tab ng Guardia para mag-scan nang live on-device.\n'
              '• **Hand-Wave Test**: Ipadaan ang kamay nila sa harap ng mukha — madalas mag-glitch ang AI filter.\n'
              '• **Side-Profile Test**: Ipa-lingon nang patagilid ang mukha.\n'
              '• **Secret Question**: Magtanong ng memorya na kayong dalawa lang ang nakakaalam.'
          : 'How to spot a Video Call Deepfake:\n'
              '• Turn on Guardia Call Guard (**Deepfake** tab) for live on-device face scanning.\n'
              '• **Hand-Wave Test**: Ask them to wave a hand slowly across their face — face-swaps often flicker or blur.\n'
              '• **Side-Profile Test**: Ask them to turn their head sideways.\n'
              '• **Secret Question**: Ask something only the real person would know before sending money.';
    }

    if (q.contains('gcash') ||
        q.contains('maya') ||
        q.contains('otp') ||
        q.contains('mpin') ||
        q.contains('bank') ||
        q.contains('bdo') ||
        q.contains('bpi')) {
      return isTaglish
          ? 'Paalala sa GCash, Maya, at Bank Scams:\n'
              '• Hindi kailanman humihingi ng 6-digit OTP o MPIN ang bangko o e-wallet.\n'
              '• Huwag mag-login mula sa SMS link (kahit mukhang opisyal ang sender ID — madaling i-spoof ang SMS header!).\n'
              '• Buksan mismo ang official app para tingnan ang totoong status ng account mo.\n'
              '• I-paste dito ang buong text kung gusto mong ipasuri kay Guardia.'
          : 'GCash, Maya & PH Bank Safety Rules:\n'
              '• Banks and e-wallets will NEVER ask for your 6-digit OTP, MPIN, or CVV.\n'
              '• Never log in through SMS links — scammers spoof official sender names using fake cell towers (IMSI catchers).\n'
              '• Always open the official app directly to check your account status.\n'
              '• Paste the exact text here anytime and I will inspect every red flag and URL.';
    }

    if (q.contains('parcel') ||
        q.contains('delivery') ||
        q.contains('lbc') ||
        q.contains('j&t') ||
        q.contains('flash') ||
        q.contains('customs')) {
      return isTaglish
          ? 'Fake Parcel / Redelivery Fee Modus:\n'
              '• Nagpapadala ng link na may maliit na "redelivery fee" (₱35–₱150) para kunin ang credit/debit card details mo.\n'
              '• Ang totoong LBC, J&T, o Shopee/Lazada tracking ay tinitingnan sa loob mismo ng shopping/courier app — hindi sa random `.xyz` o `bit.ly` link.'
          : 'Fake Parcel / Redelivery Fee Scam:\n'
              '• Scammers text a small "redelivery fee" link to steal your card number and OTP.\n'
              '• Real LBC, J&T, Shopee, or Lazada tracking lives inside the official app — never pay through random SMS links.';
    }

    if (q.contains('link') || q.contains('url') || q.contains('website')) {
      return isTaglish
          ? 'I-paste dito ang buong link o message at agad itong bubusisiin ng Link X-Ray nang hindi ito binubuksan (0 clicks!). Puwede mo ring gamitin ang On-Device o Cloud AI sa taas para sa mas detalyadong paliwanag.'
          : 'Paste the suspicious URL or full text right here — Guardia Link X-Ray will dissect the real domain offline without opening it. For deeper Q&A or screenshot reading, switch the engine pill above to On-Device or Cloud.';
    }

    // Check matching playbook from LearnContent
    for (final item in LearnContent.sampleScams) {
      if (q.contains(item.chipLabel.toLowerCase()) ||
          q.contains(item.category.toLowerCase())) {
        return '${item.title}:\n• ${item.lessonTaglish}';
      }
    }

    return isTaglish
        ? 'Naka-Offline Mode si Guardia ngayon:\n'
            '• I-paste o i-forward ang kahina-hinalang text o link para sa instant Scam Check + Link X-Ray\n'
            '• Mag-attach ng larawan para sa offline Deepfake Face Check\n'
            '• Magtanong tungkol sa GCash/bank OTP, scatter/gambling spam, OLA harassment, RFID/eTravel, wrong-send/AFASA, deepfake calls, o PH hotlines\n'
            '• O piliin ang On-Device / Cloud sa engine pill sa itaas para sa full AI conversation at screenshot reading.'
        : 'Guardia is running in Offline Mode right now:\n'
            '• Paste or forward any suspicious text or link for instant Scam Check + Link X-Ray\n'
            '• Attach a photo for an instant offline Deepfake Face Check\n'
            '• Ask about GCash/bank OTPs, scatter/gambling spam, OLA loans, RFID/eTravel, wrong-send/AFASA, deepfake calls, or PH hotlines\n'
            '• Or tap the engine pill above to switch to an On-Device AI brain or Cloud (Gemini) for full open-ended chat & screenshot analysis.';
  }

  String _sanitizeReply(String raw) {
    return raw
        .replaceAll(RegExp(r'<\|[^|]+\|>'), '')
        .replaceAll(RegExp(r'</?(?:start_of_turn|end_of_turn)>'), '')
        .trim();
  }
}
