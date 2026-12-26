import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Stateless wrapper over Google's Gemini REST API for Guardia's optional
/// bring-your-own-key Cloud AI mode.
///
/// Uses a 4-model free-tier fallback ladder (`gemini-2.5-flash` ->
/// `gemini-2.5-flash-lite` -> `gemini-2.0-flash` -> `gemini-2.0-flash-lite`),
/// passes the user's API key strictly via `x-goog-api-key` header (never URL,
/// never logged or echoed in errors), and supports cooperative cancellation.
class GeminiCloudClient {
  static const int maxImageBytes = 8 * 1024 * 1024;
  static const List<String> modelLadder = [
    'gemini-2.5-flash',
    'gemini-2.5-flash-lite',
    'gemini-2.0-flash',
    'gemini-2.0-flash-lite',
  ];

  static Uri _endpoint(String model, {bool stream = false}) => Uri.parse(
        stream
            ? 'https://generativelanguage.googleapis.com/v1beta/models/$model:streamGenerateContent?alt=sse'
            : 'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
      );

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
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw const GeminiCloudException(
        kind: GeminiErrorKind.auth,
        message: 'Add your Gemini API key in AI Settings to use Cloud mode.',
      );
    }

    String? imageBase64;
    String? imageMime;
    if (imagePath != null && imagePath.trim().isNotEmpty) {
      final file = File(imagePath);
      if (await file.exists()) {
        final fileLength = await file.length();
        if (fileLength > maxImageBytes) {
          throw const GeminiCloudException(
            kind: GeminiErrorKind.badRequest,
            message:
                'Image is too large for Cloud AI (max 8 MB). Please choose a smaller screenshot or crop it.',
          );
        }
        final bytes = await file.readAsBytes();
        imageBase64 = base64Encode(bytes);
        final lower = imagePath.toLowerCase();
        imageMime = lower.endsWith('.png')
            ? 'image/png'
            : lower.endsWith('.webp')
                ? 'image/webp'
                : 'image/jpeg';
      }
    }

    GeminiCloudException? lastRateErr;
    for (var i = 0; i < modelLadder.length; i++) {
      if (cancelToken?.isCancelled == true) {
        throw const GeminiCloudException(
          kind: GeminiErrorKind.cancelled,
          message: 'Cancelled.',
        );
      }
      final model = modelLadder[i];
      try {
        final text = onPartialToken != null
            ? await _callModelStreaming(
                model: model,
                apiKey: trimmedKey,
                systemInstruction: systemInstruction,
                history: history,
                prompt: prompt,
                imageBase64: imageBase64,
                imageMime: imageMime,
                temperature: temperature,
                maxOutputTokens: maxOutputTokens,
                thinkingBudget: thinkingBudget,
                onPartialToken: onPartialToken,
                cancelToken: cancelToken,
              )
            : await _callModel(
                model: model,
                apiKey: trimmedKey,
                systemInstruction: systemInstruction,
                history: history,
                prompt: prompt,
                imageBase64: imageBase64,
                imageMime: imageMime,
                temperature: temperature,
                maxOutputTokens: maxOutputTokens,
                thinkingBudget: thinkingBudget,
                cancelToken: cancelToken,
              );
        return GeminiCloudResponse(text: text, modelUsed: model);
      } on GeminiCloudException catch (e) {
        if (e.kind == GeminiErrorKind.cancelled) rethrow;
        final recoverable =
            e.kind == GeminiErrorKind.rate || e.kind == GeminiErrorKind.notFound;
        if (recoverable && i < modelLadder.length - 1) {
          if (e.kind == GeminiErrorKind.rate) lastRateErr = e;
          continue;
        }
        rethrow;
      }
    }

    throw lastRateErr ??
        const GeminiCloudException(
          kind: GeminiErrorKind.rate,
          message: 'Gemini is rate-limited right now. Try again shortly.',
          statusCode: 429,
        );
  }

  String _buildRequestPayload({
    required String model,
    required String systemInstruction,
    required List<GeminiChatTurn> history,
    required String prompt,
    String? imageBase64,
    String? imageMime,
    required double temperature,
    required int maxOutputTokens,
    int? thinkingBudget,
  }) {
    final userParts = <Map<String, dynamic>>[
      {'text': prompt},
    ];
    if (imageBase64 != null && imageMime != null) {
      userParts.add({
        'inlineData': {
          'mimeType': imageMime,
          'data': imageBase64,
        },
      });
    }

    // Ensure strict alternating user/model turns before appending current user message.
    final normalizedHistory = <GeminiChatTurn>[];
    for (final turn in history) {
      final text = turn.text.trim();
      if (text.isEmpty) continue;
      final role = turn.role == 'model' ? 'model' : 'user';
      if (normalizedHistory.isEmpty && role == 'model') continue;
      if (normalizedHistory.isNotEmpty && normalizedHistory.last.role == role) {
        final prev = normalizedHistory.removeLast();
        normalizedHistory.add(
          GeminiChatTurn(role: role, text: '${prev.text}\n\n$text'),
        );
      } else {
        normalizedHistory.add(GeminiChatTurn(role: role, text: text));
      }
    }
    if (normalizedHistory.isNotEmpty && normalizedHistory.last.role == 'user') {
      normalizedHistory.removeLast();
    }

    final contents = <Map<String, dynamic>>[
      for (final turn in normalizedHistory)
        {
          'role': turn.role,
          'parts': [
            {'text': turn.text},
          ],
        },
      {
        'role': 'user',
        'parts': userParts,
      },
    ];

    final genConfig = <String, dynamic>{
      'temperature': temperature,
      'maxOutputTokens': maxOutputTokens,
    };
    if (thinkingBudget != null && model.startsWith('gemini-2.5')) {
      genConfig['thinkingConfig'] = {
        'thinkingBudget': thinkingBudget,
      };
    }

    return jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction},
        ],
      },
      'contents': contents,
      'generationConfig': genConfig,
    });
  }

  GeminiCloudException _httpErrorException({
    required String model,
    required int statusCode,
    required String bodyText,
  }) {
    String detail = '';
    try {
      final errJson = jsonDecode(bodyText) as Map<String, dynamic>;
      final errObj = errJson['error'];
      if (errObj is Map) {
        detail = (errObj['message'] as String? ?? '').trim();
      }
    } catch (_) {}
    final isInvalidKey400 = statusCode == 400 &&
        (bodyText.contains('API_KEY_INVALID') ||
            bodyText.toLowerCase().contains('api key not valid') ||
            detail.toLowerCase().contains('api key not valid'));
    final kind = isInvalidKey400
        ? GeminiErrorKind.auth
        : switch (statusCode) {
            401 || 403 => GeminiErrorKind.auth,
            429 => GeminiErrorKind.rate,
            404 => GeminiErrorKind.notFound,
            400 => GeminiErrorKind.badRequest,
            _ => GeminiErrorKind.unknown,
          };
    final msg = switch (kind) {
      GeminiErrorKind.auth =>
        'Gemini rejected your API key (invalid or expired).',
      GeminiErrorKind.rate => 'Gemini quota reached right now (HTTP 429).',
      GeminiErrorKind.notFound => 'Model "$model" unavailable.',
      GeminiErrorKind.badRequest =>
        'Request rejected${detail.isNotEmpty ? ': $detail' : '.'}',
      _ =>
        'Gemini error (HTTP $statusCode)${detail.isNotEmpty ? ': $detail' : '.'}',
    };
    return GeminiCloudException(
      kind: kind,
      message: msg,
      statusCode: statusCode,
    );
  }

  String _extractChunkText(Map<String, dynamic> data) {
    final candidates = data['candidates'] as List<dynamic>?;
    final first =
        candidates != null && candidates.isNotEmpty ? candidates.first : null;
    final content = first is Map ? first['content'] : null;
    final parts = content is Map ? content['parts'] as List? : null;
    if (parts == null || parts.isEmpty) return '';
    final buffer = StringBuffer();
    for (final p in parts) {
      if (p is Map && p['text'] is String && p['thought'] != true) {
        buffer.write(p['text'] as String);
      }
    }
    return buffer.toString();
  }

  Future<String> _callModelStreaming({
    required String model,
    required String apiKey,
    required String systemInstruction,
    required List<GeminiChatTurn> history,
    required String prompt,
    String? imageBase64,
    String? imageMime,
    required double temperature,
    required int maxOutputTokens,
    int? thinkingBudget,
    required ValueChanged<String> onPartialToken,
    GeminiCancelToken? cancelToken,
  }) async {
    final payload = _buildRequestPayload(
      model: model,
      systemInstruction: systemInstruction,
      history: history,
      prompt: prompt,
      imageBase64: imageBase64,
      imageMime: imageMime,
      temperature: temperature,
      maxOutputTokens: maxOutputTokens,
      thinkingBudget: thinkingBudget,
    );

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    cancelToken?._attach(client);

    try {
      final request = await client.postUrl(_endpoint(model, stream: true));
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      request.headers.set('x-goog-api-key', apiKey);
      request.add(utf8.encode(payload));

      final response = await request.close().timeout(
            const Duration(seconds: 45),
          );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final bodyText = await utf8.decodeStream(response).timeout(
              const Duration(seconds: 20),
            );
        throw _httpErrorException(
          model: model,
          statusCode: response.statusCode,
          bodyText: bodyText,
        );
      }

      final accumulated = StringBuffer();
      String? blockReason;

      final lines = response
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      await for (final rawLine in lines.timeout(const Duration(seconds: 45))) {
        if (cancelToken?.isCancelled == true) {
          throw const GeminiCloudException(
            kind: GeminiErrorKind.cancelled,
            message: 'Cancelled.',
          );
        }
        final line = rawLine.trim();
        if (line.isEmpty || !line.startsWith('data:')) continue;
        final dataStr = line.substring(5).trim();
        if (dataStr.isEmpty || dataStr == '[DONE]') continue;
        try {
          final jsonObj = jsonDecode(dataStr) as Map<String, dynamic>;
          final feedback = jsonObj['promptFeedback'];
          if (feedback is Map && feedback['blockReason'] != null) {
            blockReason = feedback['blockReason'].toString();
          }
          final chunk = _extractChunkText(jsonObj);
          if (chunk.isNotEmpty) {
            accumulated.write(chunk);
            onPartialToken(accumulated.toString());
          }
        } catch (_) {
          // Ignore partial/malformed SSE frames cleanly.
        }
      }

      if (cancelToken?.isCancelled == true) {
        throw const GeminiCloudException(
          kind: GeminiErrorKind.cancelled,
          message: 'Cancelled.',
        );
      }

      final result = accumulated.toString().trim();
      if (result.isNotEmpty) return result;
      if (blockReason != null) {
        throw const GeminiCloudException(
          kind: GeminiErrorKind.blocked,
          message:
              'Cloud AI could not answer that (content safety block). Try rephrasing.',
        );
      }
      // Graceful fallback to non-streaming call if SSE returned empty
      return await _callModel(
        model: model,
        apiKey: apiKey,
        systemInstruction: systemInstruction,
        history: history,
        prompt: prompt,
        imageBase64: imageBase64,
        imageMime: imageMime,
        temperature: temperature,
        maxOutputTokens: maxOutputTokens,
        thinkingBudget: thinkingBudget,
        cancelToken: cancelToken,
      );
    } on GeminiCloudException {
      rethrow;
    } catch (_) {
      if (cancelToken?.isCancelled == true) {
        throw const GeminiCloudException(
          kind: GeminiErrorKind.cancelled,
          message: 'Cancelled.',
        );
      }
      throw const GeminiCloudException(
        kind: GeminiErrorKind.network,
        message:
            'Could not reach Gemini. Check your internet connection or switch to Offline / On-Device mode.',
      );
    } finally {
      cancelToken?._detach(client);
      client.close(force: true);
    }
  }

  Future<String> _callModel({
    required String model,
    required String apiKey,
    required String systemInstruction,
    required List<GeminiChatTurn> history,
    required String prompt,
    String? imageBase64,
    String? imageMime,
    required double temperature,
    required int maxOutputTokens,
    int? thinkingBudget,
    GeminiCancelToken? cancelToken,
  }) async {
    final payload = _buildRequestPayload(
      model: model,
      systemInstruction: systemInstruction,
      history: history,
      prompt: prompt,
      imageBase64: imageBase64,
      imageMime: imageMime,
      temperature: temperature,
      maxOutputTokens: maxOutputTokens,
      thinkingBudget: thinkingBudget,
    );

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    cancelToken?._attach(client);

    try {
      final request = await client.postUrl(_endpoint(model));
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set('x-goog-api-key', apiKey);
      request.add(utf8.encode(payload));

      final response = await request.close().timeout(
            const Duration(seconds: 45),
          );
      final bodyText = await utf8.decodeStream(response).timeout(
            const Duration(seconds: 45),
          );

      if (cancelToken?.isCancelled == true) {
        throw const GeminiCloudException(
          kind: GeminiErrorKind.cancelled,
          message: 'Cancelled.',
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _httpErrorException(
          model: model,
          statusCode: response.statusCode,
          bodyText: bodyText,
        );
      }

      final data = jsonDecode(bodyText) as Map<String, dynamic>;
      final result = _extractChunkText(data).trim();
      if (result.isEmpty) {
        final feedback = data['promptFeedback'];
        final blocked = feedback is Map ? feedback['blockReason'] : null;
        if (blocked != null) {
          throw const GeminiCloudException(
            kind: GeminiErrorKind.blocked,
            message:
                'Cloud AI could not answer that (content safety block). Try rephrasing.',
          );
        }
        throw const GeminiCloudException(
          kind: GeminiErrorKind.unknown,
          message: 'Cloud AI returned an empty answer. Try again.',
        );
      }
      return result;
    } on GeminiCloudException {
      rethrow;
    } catch (_) {
      if (cancelToken?.isCancelled == true) {
        throw const GeminiCloudException(
          kind: GeminiErrorKind.cancelled,
          message: 'Cancelled.',
        );
      }
      throw const GeminiCloudException(
        kind: GeminiErrorKind.network,
        message: 'Could not reach Gemini. Check your internet connection or switch to Offline / On-Device mode.',
      );
    } finally {
      cancelToken?._detach(client);
      client.close(force: true);
    }
  }
}

@immutable
class GeminiChatTurn {
  const GeminiChatTurn({
    required this.role,
    required this.text,
  });

  /// `'user'` or `'model'`.
  final String role;
  final String text;
}

@immutable
class GeminiCloudResponse {
  const GeminiCloudResponse({
    required this.text,
    required this.modelUsed,
  });

  final String text;
  final String modelUsed;
}

enum GeminiErrorKind {
  network,
  auth,
  rate,
  notFound,
  badRequest,
  blocked,
  cancelled,
  unknown,
}

class GeminiCloudException implements Exception {
  const GeminiCloudException({
    required this.kind,
    required this.message,
    this.statusCode,
  });

  final GeminiErrorKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class GeminiCancelToken {
  bool _cancelled = false;
  HttpClient? _activeClient;

  bool get isCancelled => _cancelled;

  void _attach(HttpClient client) {
    _activeClient = client;
    if (_cancelled) {
      client.close(force: true);
    }
  }

  void _detach(HttpClient client) {
    if (identical(_activeClient, client)) {
      _activeClient = null;
    }
  }

  void cancel() {
    _cancelled = true;
    _activeClient?.close(force: true);
    _activeClient = null;
  }
}
