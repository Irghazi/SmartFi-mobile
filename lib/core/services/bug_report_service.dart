import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/support_config.dart';

class BugReportPayload {
  final String category; // 'bug' | 'suggestion' | 'other'
  final String title;
  final String description;
  final String reporterEmail;
  final String reporterName;
  final String userId;
  final String appVersion;
  final int buildNumber;
  final String platform;

  const BugReportPayload({
    required this.category,
    required this.title,
    required this.description,
    required this.reporterEmail,
    required this.reporterName,
    required this.userId,
    required this.appVersion,
    required this.buildNumber,
    required this.platform,
  });

  String get categoryLabel {
    switch (category) {
      case 'suggestion':
        return 'Saran Fitur';
      case 'other':
        return 'Lainnya';
      case 'bug':
      default:
        return 'Bug / Error';
    }
  }
}

class BugReportResult {
  final bool savedToFirestore;
  final bool sentToEmailRelay;
  final bool savedLocally;
  final String message;

  const BugReportResult({
    required this.savedToFirestore,
    required this.sentToEmailRelay,
    required this.savedLocally,
    required this.message,
  });
}

/// Layanan Hybrid Bug Report:
/// 1) Mengarsipkan laporan ke Cloud Firestore (`bug_reports`)
/// 2) Mengirim otomatis ke inbox support (smartfisupport@gmail.com) via HTTP relay
///    (Web3Forms / Formspree) tanpa perlu membuka aplikasi Gmail.
class BugReportService {
  static const MethodChannel _httpChannel =
      MethodChannel('com.smartfi.mobile/http');
  static const String _web3FormsEndpoint = 'https://api.web3forms.com/submit';
  static const String _localBackupKey = 'smartfi_local_bug_reports';

  final http.Client? _customClient;
  final String? _overrideWeb3FormsKey;
  final String? _overrideRelayUrl;

  BugReportService({
    http.Client? client,
    String? overrideWeb3FormsKey,
    String? overrideRelayUrl,
  })  : _customClient = client,
        _overrideWeb3FormsKey = overrideWeb3FormsKey,
        _overrideRelayUrl = overrideRelayUrl;

  String get _effectiveAccessKey =>
      (_overrideWeb3FormsKey ?? SupportConfig.web3FormsAccessKey).trim();

  String get _effectiveRelayUrl =>
      (_overrideRelayUrl ?? SupportConfig.customRelayUrl).trim();

  bool get hasEmailRelay =>
      _effectiveRelayUrl.isNotEmpty || _effectiveAccessKey.isNotEmpty;

  Future<bool> _postRelay(Map<String, dynamic> body) async {
    final targetUrl =
        _effectiveRelayUrl.isNotEmpty ? _effectiveRelayUrl : _web3FormsEndpoint;
    final encodedBody = jsonEncode(body);

    if (_customClient == null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      try {
        final nativeRes = await _httpChannel
            .invokeMapMethod<String, dynamic>('postJson', {
              'url': targetUrl,
              'body': encodedBody,
              'headers': const {'Accept': 'application/json'},
              'timeoutMs': 15000,
            })
            .timeout(const Duration(seconds: 18));

        if (nativeRes != null) {
          final code = (nativeRes['statusCode'] as num?)?.toInt() ?? 500;
          final resBody = (nativeRes['body'] as String?) ?? '';
          if (code >= 200 && code < 300) {
            if (targetUrl == _web3FormsEndpoint && resBody.isNotEmpty) {
              try {
                final decoded = jsonDecode(resBody);
                if (decoded is Map && decoded['success'] == false) {
                  return false;
                }
              } catch (_) {}
            }
            return true;
          }
          return false;
        }
      } on MissingPluginException {
        // Fallback ke Dart http.Client di test / non-Android
      } catch (e) {
        debugPrint('BugReport native relay error: $e');
        return false;
      }
    }

    final client = _customClient ?? http.Client();
    try {
      final response = await client
          .post(
            Uri.parse(targetUrl),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: encodedBody,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (targetUrl == _web3FormsEndpoint && response.body.isNotEmpty) {
          try {
            final decoded = jsonDecode(response.body);
            if (decoded is Map && decoded['success'] == false) {
              return false;
            }
          } catch (_) {}
        }
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('BugReport HTTP relay error: $e');
      return false;
    } finally {
      if (_customClient == null) {
        client.close();
      }
    }
  }

  Future<void> _saveLocalCopy(BugReportPayload payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingRaw = prefs.getString(_localBackupKey);
      final List<dynamic> list =
          existingRaw != null && existingRaw.isNotEmpty ? jsonDecode(existingRaw) : [];
      list.insert(0, {
        'category': payload.category,
        'title': payload.title,
        'description': payload.description,
        'reporterEmail': payload.reporterEmail,
        'reporterName': payload.reporterName,
        'userId': payload.userId,
        'appVersion': '${payload.appVersion}+${payload.buildNumber}',
        'platform': payload.platform,
        'createdAt': DateTime.now().toIso8601String(),
      });
      if (list.length > 20) {
        list.removeRange(20, list.length);
      }
      await prefs.setString(_localBackupKey, jsonEncode(list));
    } catch (_) {}
  }

  Future<BugReportResult> submitReport(BugReportPayload payload) async {
    if (payload.title.trim().isEmpty) {
      throw Exception('Judul laporan wajib diisi.');
    }
    if (payload.description.trim().length < 10) {
      throw Exception('Mohon jelaskan detail masalah/saran minimal 10 karakter.');
    }

    var savedToFirestore = false;
    var sentToEmailRelay = false;
    var savedLocally = false;

    // 1. Arsipkan ke Cloud Firestore (koleksi `bug_reports`)
    if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null) {
      final authUid = FirebaseAuth.instance.currentUser!.uid;
      try {
        await FirebaseFirestore.instance
            .collection('bug_reports')
            .add({
              'userId': authUid,
              'category': payload.category,
              'categoryLabel': payload.categoryLabel,
              'title': payload.title.trim(),
              'description': payload.description.trim(),
              'reporterEmail': payload.reporterEmail.trim(),
              'reporterName': payload.reporterName.trim(),
              'appVersion': payload.appVersion,
              'buildNumber': payload.buildNumber,
              'platform': payload.platform,
              'targetEmail': SupportConfig.supportEmail,
              'status': 'open',
              'createdAt': Timestamp.fromDate(DateTime.now()),
            })
            .timeout(const Duration(seconds: 4));
        savedToFirestore = true;
      } catch (e) {
        debugPrint('Gagal menyimpan arsip bug_reports ke Firestore: $e');
      }
    }

    // 2. Kirim ke inbox support via HTTP relay jika access key / URL relay terkonfigurasi
    if (hasEmailRelay) {
      final formattedMessage = '''
Kategori : ${payload.categoryLabel}
Versi App: v${payload.appVersion} (Build ${payload.buildNumber})
Platform : ${payload.platform}
Pengirim : ${payload.reporterName} (${payload.reporterEmail.isNotEmpty ? payload.reporterEmail : '-'})
User ID  : ${payload.userId}

Deskripsi Laporan:
${payload.description.trim()}
''';

      final relayBody = <String, dynamic>{
        if (_effectiveAccessKey.isNotEmpty) 'access_key': _effectiveAccessKey,
        'subject':
            '[SmartFi ${payload.categoryLabel}] v${payload.appVersion}+${payload.buildNumber} - ${payload.title.trim()}',
        'from_name': 'SmartFi Support (${payload.reporterName})',
        if (payload.reporterEmail.trim().isNotEmpty) ...{
          'email': payload.reporterEmail.trim(),
          'replyto': payload.reporterEmail.trim(),
        },
        'message': formattedMessage,
        'category': payload.categoryLabel,
        'app_version': '${payload.appVersion}+${payload.buildNumber}',
        'platform': payload.platform,
        'user_id': payload.userId,
        'to': SupportConfig.supportEmail,
      };

      sentToEmailRelay = await _postRelay(relayBody);
    }

    if (!savedToFirestore && !sentToEmailRelay) {
      await _saveLocalCopy(payload);
      savedLocally = true;
    }

    String msg;
    if (sentToEmailRelay && savedToFirestore) {
      msg =
          'Laporan berhasil dikirim ke ${SupportConfig.supportEmail} dan diarsipkan!';
    } else if (sentToEmailRelay) {
      msg = 'Laporan berhasil dikirim ke ${SupportConfig.supportEmail}!';
    } else if (savedToFirestore) {
      msg = 'Laporan berhasil dikirim dan tersimpan di server SmartFi!';
    } else if (!hasEmailRelay && Firebase.apps.isEmpty) {
      msg = 'Laporan disimpan secara lokal (mode offline).';
    } else {
      throw Exception(
        'Gagal mengirim laporan. Periksa koneksi internet Anda lalu coba lagi.',
      );
    }

    return BugReportResult(
      savedToFirestore: savedToFirestore,
      sentToEmailRelay: sentToEmailRelay,
      savedLocally: savedLocally,
      message: msg,
    );
  }
}
