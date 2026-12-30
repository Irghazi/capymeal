import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class AiHttpResponse {
  final int statusCode;
  final String body;

  const AiHttpResponse({required this.statusCode, required this.body});
}

typedef AiHttpPost = Future<AiHttpResponse> Function({
  required Uri url,
  required Map<String, String> headers,
  required String body,
  required Duration timeout,
});

/// OpenAI-compatible client for BangunWebAI (`https://router.bangunweb.com/v1`,
/// model `deepseek-v4.1-flash`) with automatic failover across primary & backup API keys.
class BangunWebAiClient {
  static const MethodChannel _nativeHttp =
      MethodChannel('com.capymeal.capymeal/http');

  static const String _envBaseUrl = String.fromEnvironment(
    'AI_BASE_URL',
    defaultValue: 'https://router.bangunweb.com/v1',
  );
  static const String _envModel = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'deepseek-v4.1-flash',
  );
  static const String _envVisionModel = String.fromEnvironment(
    'AI_VISION_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );
  static const String _envPrimaryKey = String.fromEnvironment('AI_API_KEY');
  static const String _envBackupKeys =
      String.fromEnvironment('AI_BACKUP_API_KEYS');

  final String baseUrl;
  final String model;
  final String visionModel;
  final List<String> apiKeys;
  final AiHttpPost _post;

  BangunWebAiClient({
    String? baseUrl,
    String? model,
    String? visionModel,
    List<String>? apiKeys,
    AiHttpPost? post,
  })  : baseUrl = (baseUrl ?? _envBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        model = model ?? _envModel,
        visionModel = visionModel ?? _envVisionModel,
        apiKeys = apiKeys ?? _resolveEnvKeys(),
        _post = post ?? _defaultPost;

  bool get isConfigured => apiKeys.isNotEmpty;

  static List<String> _resolveEnvKeys() {
    final keys = <String>[];
    void addIfValid(String raw) {
      final clean = raw.trim();
      if (clean.isNotEmpty && !keys.contains(clean)) keys.add(clean);
    }

    addIfValid(_envPrimaryKey);
    for (final part in _envBackupKeys.split(',')) {
      addIfValid(part);
    }
    return keys;
  }

  /// Sends a chat completion request, rotating through all configured keys on failure.
  /// Defaults to `maxTokens: 2048` so reasoning models (`deepseek-v4.1-flash`) never
  /// exhaust their output budget inside `reasoning_content` before producing `content`.
  Future<String?> completeChat({
    required List<Map<String, dynamic>> messages,
    String? modelOverride,
    double temperature = 0.4,
    int maxTokens = 2048,
    bool expectJson = false,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    if (apiKeys.isEmpty) return null;

    final targetModel =
        (modelOverride != null && modelOverride.trim().isNotEmpty)
            ? modelOverride.trim()
            : model;
    final url = Uri.parse('$baseUrl/chat/completions');
    final payload = <String, dynamic>{
      'model': targetModel,
      'messages': messages,
      'temperature': temperature,
      'max_tokens': maxTokens,
      if (expectJson) 'response_format': {'type': 'json_object'},
    };
    final encodedBody = jsonEncode(payload);

    for (final key in apiKeys) {
      try {
        final response = await _post(
          url: url,
          headers: {
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: encodedBody,
          timeout: timeout,
        );

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final parsed = jsonDecode(response.body) as Map<String, dynamic>;
          final choices = parsed['choices'] as List<dynamic>? ?? const [];
          if (choices.isEmpty) continue;
          final msg = choices.first['message'] as Map<String, dynamic>?;
          final content = msg?['content']?.toString().trim();
          if (content != null && content.isNotEmpty) return content;
        }
        debugPrint(
          'BangunWebAI ($targetModel) status ${response.statusCode}, mencoba kunci cadangan...',
        );
      } catch (e) {
        debugPrint('BangunWebAI ($targetModel) error ($e), mencoba kunci cadangan...');
      }
    }
    return null;
  }

  static Future<AiHttpResponse> _defaultPost({
    required Uri url,
    required Map<String, String> headers,
    required String body,
    required Duration timeout,
  }) async {
    // Prefer Android native HttpURLConnection (Happy Eyeballs) matching SmartFi Mobile.
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final nativeRes = await _nativeHttp.invokeMapMethod<String, dynamic>(
          'postJson',
          {
            'url': url.toString(),
            'headers': headers,
            'body': body,
            'timeoutMs': timeout.inMilliseconds,
          },
        );
        if (nativeRes != null) {
          return AiHttpResponse(
            statusCode: (nativeRes['statusCode'] as num).toInt(),
            body: nativeRes['body'] as String? ?? '',
          );
        }
      } catch (_) {
        // Fallback smoothly to Dart http client below.
      }
    }

    final res =
        await http.post(url, headers: headers, body: body).timeout(timeout);
    return AiHttpResponse(statusCode: res.statusCode, body: res.body);
  }
}
