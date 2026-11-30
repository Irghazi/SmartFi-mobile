import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../../core/config/ai_config.dart';
import '../../../core/config/ai_prompts.dart';
import '../../../core/services/ai_topic_guard.dart';
import '../../../features/ai_advisor/models/chat_message.dart';
import '../ai_repository.dart';

class _RawHttpResult {
  final int statusCode;
  final String body;

  const _RawHttpResult(this.statusCode, this.body);
}

class OpenAiAiRepository implements AiRepository {
  static const MethodChannel _httpChannel = MethodChannel('com.smartfi.mobile/http');

  final http.Client? _customClient;
  final List<String>? _overrideApiKeys;

  OpenAiAiRepository({
    http.Client? client,
    List<String>? apiKeys,
  })  : _customClient = client,
        _overrideApiKeys = apiKeys;

  List<String> get _effectiveApiKeys {
    if (_overrideApiKeys != null) {
      return _overrideApiKeys.map((k) => k.trim()).where((k) => k.isNotEmpty).toList();
    }
    return AiConfig.allApiKeys;
  }

  String get _endpoint {
    String base = AiConfig.baseUrl.trim();
    if (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return '$base/chat/completions';
  }

  Map<String, String> _headersForKey(String key) {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $key',
      'Connection': 'close',
    };
  }

  /// Mengirim HTTP POST JSON menggunakan stack jaringan native Android (`HttpURLConnection`)
  /// agar stabil di Wi-Fi maupun 4G/seluler tanpa terganggu socket stall / IPv6 Dart `HttpClient`.
  /// Otomatis fallback ke `http.Client` pada test atau platform non-Android.
  Future<_RawHttpResult> _postJson({
    required Map<String, dynamic> payload,
    required Duration timeout,
    required String key,
  }) async {
    final encodedBody = jsonEncode(payload);

    if (_customClient == null && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final nativeRes = await _httpChannel
            .invokeMapMethod<String, dynamic>('postJson', {
              'url': _endpoint,
              'body': encodedBody,
              'headers': {
                'Authorization': 'Bearer $key',
                'User-Agent': 'SmartFi-Mobile/1.0',
              },
              'timeoutMs': timeout.inMilliseconds,
            })
            .timeout(timeout + const Duration(seconds: 3));

        if (nativeRes != null) {
          final code = (nativeRes['statusCode'] as num?)?.toInt() ?? 500;
          final body = (nativeRes['body'] as String?) ?? '';
          return _RawHttpResult(code, body);
        }
      } on MissingPluginException {
        // Fallback ke Dart http.Client pada unit test
      } on PlatformException catch (e) {
        if (e.code == 'TIMEOUT') {
          throw TimeoutException(e.message ?? 'Timeout menghubungi server AI.');
        }
        throw SocketException(e.message ?? 'Gagal terhubung ke server AI.');
      }
    }

    final client = _customClient ?? http.Client();
    try {
      final response = await client
          .post(
            Uri.parse(_endpoint),
            headers: _headersForKey(key),
            body: encodedBody,
          )
          .timeout(timeout);
      return _RawHttpResult(response.statusCode, utf8.decode(response.bodyBytes));
    } finally {
      if (_customClient == null) {
        client.close();
      }
    }
  }

  bool _shouldFailoverToNextKey(int statusCode) {
    return statusCode == 401 ||
        statusCode == 402 ||
        statusCode == 403 ||
        statusCode == 429;
  }

  /// Menjalankan POST ke endpoint AI dengan failover otomatis ke backup API key
  /// jika key utama terkena limit/kuota/tidak valid (401/402/403/429).
  Future<_RawHttpResult> _postWithKeyFailover({
    required Map<String, dynamic> payload,
    required Duration timeout,
    String? optionalUnsupportedField,
  }) async {
    final keys = _effectiveApiKeys;
    if (keys.isEmpty) {
      throw const SocketException('API Key belum diisi pada env.json.');
    }

    _RawHttpResult? lastResult;
    for (int i = 0; i < keys.length; i++) {
      final currentPayload = Map<String, dynamic>.from(payload);
      var res = await _postJson(
        payload: currentPayload,
        timeout: timeout,
        key: keys[i],
      );

      if (res.statusCode == 400 &&
          optionalUnsupportedField != null &&
          currentPayload.containsKey(optionalUnsupportedField)) {
        currentPayload.remove(optionalUnsupportedField);
        res = await _postJson(
          payload: currentPayload,
          timeout: timeout,
          key: keys[i],
        );
      }

      lastResult = res;
      if (res.statusCode == 200) {
        return res;
      }

      if (_shouldFailoverToNextKey(res.statusCode) && i + 1 < keys.length) {
        continue;
      }
      return res;
    }

    return lastResult!;
  }

  @override
  Future<String> askMentor({
    required String message,
    required List<ChatMessage> history,
    required String financialContextJson,
  }) async {
    // Lapisan 1: Pre-filter input (blokir permintaan kode, prompt injection, dan topik luar keuangan)
    final refusal = AiTopicGuard.validateUserInput(message);
    if (refusal != null) {
      return refusal;
    }

    if (_effectiveApiKeys.isEmpty) {
      throw const SocketException('API Key belum diisi pada env.json.');
    }

    // Batasi histori 6 pesan terakhir non-kosong agar token & waktu respon tetap efisien
    final nonEmptyHistory = history.where((m) => !m.isError && m.content.trim().isNotEmpty).toList();
    final recentHistory = nonEmptyHistory.length > 6
        ? nonEmptyHistory.sublist(nonEmptyHistory.length - 6)
        : nonEmptyHistory;

    // Hindari duplikasi jika pesan pengguna terakhir sudah ada di history
    final historyList = List<ChatMessage>.from(recentHistory);
    final bool alreadyEndsWithCurrent = historyList.isNotEmpty &&
        historyList.last.isUser &&
        historyList.last.content.trim() == message.trim();

    final messages = <Map<String, String>>[
      {
        'role': 'system',
        'content': AiPrompts.getMentorSystemPrompt(financialContextJson),
      },
      ...historyList.map((m) => {
            'role': m.isUser ? 'user' : 'assistant',
            'content': m.content,
          }),
      if (!alreadyEndsWithCurrent)
        {
          'role': 'user',
          'content': message,
        },
    ];

    try {
      final payload = <String, dynamic>{
        'model': AiConfig.model,
        'messages': messages,
        'temperature': 0.3,
        'max_tokens': 2200,
        'reasoning_effort': 'low',
      };

      final res = await _postWithKeyFailover(
        payload: payload,
        timeout: const Duration(seconds: 30),
        optionalUnsupportedField: 'reasoning_effort',
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final msgObj = choices[0]['message'] as Map<String, dynamic>?;
          final content = (msgObj?['content'] as String?) ?? '';
          final cleaned = AiTopicGuard.sanitizeAndGuardOutput(content);
          if (cleaned.trim().isEmpty) {
            throw const HttpException(
              'AI mengembalikan jawaban kosong (batas token tercapai). Silakan ketuk Coba Lagi.',
            );
          }
          return cleaned;
        }
        throw const HttpException('AI tidak memberikan pilihan jawaban. Silakan coba kembali.');
      } else if (res.statusCode == 401) {
        throw const HttpException('Kunci API tidak valid atau belum diatur (Error 401). Silakan periksa konfigurasi env.json.');
      } else if (res.statusCode == 429) {
        throw const HttpException('Maaf, antrean server AI sedang penuh atau kuota habis (Error 429). Mohon tunggu sekitar satu menit lalu coba lagi.');
      } else {
        throw HttpException(_extractErrorDetail(res.statusCode, res.body));
      }
    } on TimeoutException {
      throw const SocketException('Permintaan ke server AI melebihi batas waktu (Timeout). Periksa koneksi internetmu lalu ketuk Coba Lagi.');
    } on SocketException catch (e) {
      if (e.message.contains('API Key')) rethrow;
      throw const SocketException('Gagal terhubung ke server AI. Pastikan internet HP aktif lalu ketuk Coba Lagi.');
    } on http.ClientException {
      throw const SocketException('Jaringan terputus saat menghubungi AI. Mohon periksa internet Anda.');
    }
  }

  @override
  Future<Map<String, dynamic>> parseSmartInput({
    required String prompt,
    required List<String> categories,
  }) async {
    if (_effectiveApiKeys.isEmpty) {
      throw const SocketException('API Key belum diisi pada env.json.');
    }

    final messages = [
      {
        'role': 'system',
        'content': AiPrompts.getSmartInputSystemPrompt(categories),
      },
      {
        'role': 'user',
        'content': prompt,
      },
    ];

    try {
      final bodyPayload = <String, dynamic>{
        'model': AiConfig.model,
        'messages': messages,
        'temperature': 0.1,
        'response_format': {'type': 'json_object'},
      };

      final res = await _postWithKeyFailover(
        payload: bodyPayload,
        timeout: const Duration(seconds: 12),
        optionalUnsupportedField: 'response_format',
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final choices = data['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final content = choices[0]['message']['content'] as String? ?? '';
          return _cleanAndParseJson(content);
        }
      } else if (res.statusCode == 401) {
        throw const HttpException('Kunci API tidak valid (401).');
      } else if (res.statusCode == 429) {
        throw const HttpException('Antrean server AI penuh (429).');
      }
      throw HttpException(_extractErrorDetail(res.statusCode, res.body));
    } on TimeoutException {
      throw const SocketException('Waktu parsing AI habis.');
    } on FormatException catch (e) {
      throw HttpException('Format data AI tidak sesuai: ${e.message}');
    } on SocketException catch (e) {
      if (e.message.contains('API Key')) rethrow;
      throw const SocketException('Gagal terhubung ke server AI.');
    } on http.ClientException {
      throw const SocketException('Jaringan terputus saat menghubungi AI.');
    }
  }

  String _extractErrorDetail(int statusCode, String rawBody) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is Map<String, dynamic> && err['message'] != null) {
          return 'Server AI error ($statusCode): ${err['message']}';
        }
        if (decoded['message'] != null) {
          return 'Server AI error ($statusCode): ${decoded['message']}';
        }
      }
    } catch (_) {}
    return 'Server AI merespons dengan status error: $statusCode';
  }

  Map<String, dynamic> _cleanAndParseJson(String content) {
    try {
      String clean = content
          .replaceAll(RegExp(r'```json\s*'), '')
          .replaceAll(RegExp(r'```\s*'), '')
          .trim();
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start != -1 && end != -1 && end >= start) {
        clean = clean.substring(start, end + 1);
      }
      return jsonDecode(clean) as Map<String, dynamic>;
    } catch (e) {
      throw FormatException('Gagal memproses JSON: $e');
    }
  }
}
