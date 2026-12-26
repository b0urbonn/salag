import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hinto_muna/core/ai/gemini_cloud_client.dart';
import 'package:hinto_muna/core/ai/guardia_ai_models.dart';
import 'package:hinto_muna/core/ai/guardia_chat_engine.dart';
import 'package:hinto_muna/core/ai/local_model_manager.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';

class _CapturingCloudClient extends GeminiCloudClient {
  String lastSystemInstruction = '';
  List<GeminiChatTurn> lastHistory = const [];
  String lastPrompt = '';
  double lastTemperature = 0;
  int lastMaxOutputTokens = 0;
  int? lastThinkingBudget;
  bool streamed = false;
  String nextReply = 'You are welcome! Stay safe anytime.';

  @override
  Future<GeminiCloudResponse> generate({
    required String apiKey,
    required String systemInstruction,
    required List<GeminiChatTurn> history,
    required String prompt,
    String? imagePath,
    double temperature = 0.65,
    int maxOutputTokens = 1536,
    int? thinkingBudget,
    ValueChanged<String>? onPartialToken,
    GeminiCancelToken? cancelToken,
  }) async {
    lastSystemInstruction = systemInstruction;
    lastHistory = history;
    lastPrompt = prompt;
    lastTemperature = temperature;
    lastMaxOutputTokens = maxOutputTokens;
    lastThinkingBudget = thinkingBudget;
    if (onPartialToken != null) {
      streamed = true;
      onPartialToken(nextReply.substring(0, (nextReply.length / 2).ceil()));
      onPartialToken(nextReply);
    }
    return GeminiCloudResponse(text: nextReply, modelUsed: 'gemini-2.5-flash');
  }
}

void main() {
  late ScamAnalyzer analyzer;
  late _CapturingCloudClient cloud;
  late GuardiaChatEngine engine;

  setUpAll(() {
    final rawJson = File('assets/rules/scam_rules_ph.json').readAsStringSync();
    analyzer = ScamAnalyzer.fromJsonString(rawJson);
  });

  setUp(() {
    cloud = _CapturingCloudClient();
    engine = GuardiaChatEngine(
      androidBridge: AndroidBridge(),
      modelManager: LocalModelManager(),
      cloudClient: cloud,
    );
  });

  const cloudConfig = GuardiaAiConfig(
    engineMode: AiEngineMode.cloud,
    cloudConsentAccepted: true,
    geminiApiKey: 'test-key-for-unit-test',
    temperature: 0.4,
  );

  group('Conversational Guardia AI (Offline, Cloud & On-Device)', () {
    test(
      'multi-turn scenario: scan -> follow-up ("bakit explain it more") -> "thank u" never forces Verdict template on chat turns',
      () async {
        // Turn 1: User pastes a real fake GCash phishing text -> scamScan
        const fakeGcashSms =
            'GCash Alert: Your account will be suspended in 24 hours. Verify now at https://gcash-verify.xyz and enter your 6-digit OTP.';
        cloud.nextReply =
            'Ingat — malinaw na phishing scam ito. Gumagamit ito ng pekeng link na `gcash-verify[.]xyz` imbes na official `gcash.com` at humihingi ng OTP.';

        final partials = <String>[];
        final turn1 = await engine.reply(
          prompt: fakeGcashSms,
          config: cloudConfig,
          language: AppLanguage.english,
          history: const [],
          analyzer: analyzer,
          onPartialToken: partials.add,
        );

        expect(turn1.analysis, isNotNull);
        expect(turn1.analysis!.riskLevel, RiskLevel.high);
        expect(cloud.streamed, isTrue);
        expect(partials, isNotEmpty);
        expect(
          cloud.lastSystemInstruction,
          contains('GROUNDED OFFLINE SCANNER FINDINGS'),
        );

        // Simulate saved history (even including old rigid headers from previous builds!)
        final historyAfterTurn1 = [
          GuardiaChatMessage(
            id: 'u1',
            isUser: true,
            text: fakeGcashSms,
            createdAt: DateTime(2026, 12, 26, 12, 0),
          ),
          GuardiaChatMessage(
            id: 'b1',
            isUser: false,
            text:
                '### Verdict\nHigh risk phishing scam.\n### Key Red Flags\n- Fake link gcash-verify.xyz\n### What To Do Next\n1. Do not click.',
            engineTag: 'Cloud · Gemini',
            analysis: turn1.analysis,
            createdAt: DateTime(2026, 12, 26, 12, 1),
          ),
        ];

        // Turn 2: Follow-up "bakit? explain it more" -> followUp (NO new AnalysisResult, NO Verdict template!)
        cloud.nextReply =
            'Kasi una, hindi kailanman nagpapadala ng login link ang GCash sa text — lagi silang sa loob mismo ng app. Pangalawa, kahit mukhang GCash yung domain, ang totoong site nila ay gcash.com lang, hindi gcash-verify.xyz.';
        final turn2 = await engine.reply(
          prompt: 'bakit? explain it more',
          config: cloudConfig,
          language: AppLanguage.english,
          history: historyAfterTurn1,
          analyzer: analyzer,
        );

        expect(turn2.analysis, isNull);
        expect(
          cloud.lastSystemInstruction,
          contains('STRICTLY DO NOT repeat a "Verdict / Key Red Flags / What To Do Next" template'),
        );
        expect(
          cloud.lastSystemInstruction,
          contains('EARLIER SCAN CONTEXT'),
        );
        // Language auto-mirroring detects "bakit?" -> natural Taglish even on English app setting!
        expect(cloud.lastSystemInstruction, contains('everyday Taglish'));
        // History de-templating removes "### Verdict" / "### Key Red Flags" so model doesn't mimic them
        expect(cloud.lastHistory.last.text, isNot(contains('### Verdict')));
        expect(cloud.lastHistory.last.text, isNot(contains('### Key Red Flags')));
        expect(cloud.lastTemperature, greaterThanOrEqualTo(0.65));
        expect(cloud.lastThinkingBudget, 0);

        // Turn 3: User says "thank u po!" -> smallTalk (short warm human reply, zero Verdict/Red Flags!)
        final historyAfterTurn2 = [
          ...historyAfterTurn1,
          GuardiaChatMessage(
            id: 'u2',
            isUser: true,
            text: 'bakit? explain it more',
            createdAt: DateTime(2026, 12, 26, 12, 2),
          ),
          GuardiaChatMessage(
            id: 'b2',
            isUser: false,
            text: turn2.text,
            engineTag: 'Cloud · Gemini',
            createdAt: DateTime(2026, 12, 26, 12, 3),
          ),
        ];

        cloud.nextReply = 'Walang anuman! Ingat lagi, chat ka lang dito anytime.';
        final turn3 = await engine.reply(
          prompt: 'thank u po!',
          config: cloudConfig,
          language: AppLanguage.english,
          history: historyAfterTurn2,
          analyzer: analyzer,
        );

        expect(turn3.analysis, isNull);
        expect(cloud.lastMaxOutputTokens, 256);
        expect(cloud.lastThinkingBudget, 0);
        expect(
          cloud.lastSystemInstruction,
          contains('Reply warmly in 1 to 2 short, natural human sentences'),
        );
        expect(
          cloud.lastSystemInstruction,
          contains('STRICTLY DO NOT use headings'),
        );
      },
    );

    test(
      'Offline mode replies warmly to "thank you" / "salamat" / "hi" and explains prior scan on "bakit?"',
      () async {
        const offlineConfig = GuardiaAiConfig(engineMode: AiEngineMode.offline);

        final thanksReply = await engine.reply(
          prompt: 'thank you',
          config: offlineConfig,
          language: AppLanguage.english,
          history: const [],
          analyzer: analyzer,
        );
        expect(thanksReply.analysis, isNull);
        expect(thanksReply.text.toLowerCase(), contains('welcome'));
        expect(thanksReply.text, isNot(contains('Verdict:')));
        expect(thanksReply.text, isNot(contains('Guardia is running in Offline Mode')));

        final salamatReply = await engine.reply(
          prompt: 'salamat po!',
          config: offlineConfig,
          language: AppLanguage.english,
          history: const [],
          analyzer: analyzer,
        );
        expect(salamatReply.text.toLowerCase(), contains('walang anuman'));

        // Offline follow-up after an offline scan
        final scanTurn = await engine.reply(
          prompt:
              'URGENT GCash verify at https://gcash-verify.xyz send your OTP now',
          config: offlineConfig,
          language: AppLanguage.taglish,
          history: const [],
          analyzer: analyzer,
        );
        expect(scanTurn.analysis, isNotNull);

        final followUpOffline = await engine.reply(
          prompt: 'bakit explain more',
          config: offlineConfig,
          language: AppLanguage.taglish,
          history: [
            GuardiaChatMessage(
              id: 'u1',
              isUser: true,
              text: 'URGENT GCash verify at https://gcash-verify.xyz',
              createdAt: DateTime(2026, 12, 26, 12, 0),
            ),
            GuardiaChatMessage(
              id: 'b1',
              isUser: false,
              text: scanTurn.text,
              analysis: scanTurn.analysis,
              createdAt: DateTime(2026, 12, 26, 12, 1),
            ),
          ],
          analyzer: analyzer,
        );
        expect(followUpOffline.analysis, isNull);
        expect(followUpOffline.text, contains('gcash-verify[.]xyz'));
      },
    );

    test(
      'buildPromptHistory enforces clean alternating user/model turns and strips <think> blocks',
      () async {
        final messyHistory = [
          GuardiaChatMessage(
            id: 'm0',
            isUser: false,
            text: 'Leading model greeting should be dropped',
            createdAt: DateTime(2026, 12, 26, 11, 0),
          ),
          GuardiaChatMessage(
            id: 'u1',
            isUser: true,
            text: 'First user line',
            createdAt: DateTime(2026, 12, 26, 11, 1),
          ),
          GuardiaChatMessage(
            id: 'u2',
            isUser: true,
            text: 'Second consecutive user line',
            createdAt: DateTime(2026, 12, 26, 11, 2),
          ),
          GuardiaChatMessage(
            id: 'b1',
            isUser: false,
            text: '### Verdict\nScam detected.\n### What To Do Next\nIgnore it.',
            createdAt: DateTime(2026, 12, 26, 11, 3),
          ),
          GuardiaChatMessage(
            id: 'u3',
            isUser: true,
            text: 'Dangling user message with no reply',
            createdAt: DateTime(2026, 12, 26, 11, 4),
          ),
        ];

        final clean = engine.buildPromptHistory(
          messyHistory,
          stripTemplateHeaders: true,
        );
        expect(clean.length, 2);
        expect(clean[0].role, 'user');
        expect(clean[0].text, contains('First user line'));
        expect(clean[0].text, contains('Second consecutive user line'));
        expect(clean[1].role, 'model');
        expect(clean[1].text, isNot(contains('### Verdict')));
        expect(clean[1].text, contains('Scam detected.'));

        // Verify <think> blocks from local/cloud reasoning models are sanitized
        cloud.nextReply = '<think>internal reasoning</think>Walang anuman!';
        final sanitized = await engine.reply(
          prompt: 'ty',
          config: cloudConfig,
          language: AppLanguage.taglish,
          history: const [],
          analyzer: analyzer,
        );
        expect(sanitized.text, 'Walang anuman!');
      },
    );
  });
}
