import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'app_lock_service.dart';

/// Layanan native pengenalan suara bahasa Indonesia untuk Smart Input AI
class VoiceInputService {
  static final VoiceInputService _instance = VoiceInputService._internal();
  factory VoiceInputService() => _instance;
  VoiceInputService._internal();

  static const MethodChannel _channel = MethodChannel('com.smartfi.mobile/voice');

  Future<String> listenIndonesian({
    String prompt = 'Ucapkan transaksi, misal: Makan siang 25 ribu',
  }) async {
    AppLockService().suppressNextResumeLock();
    try {
      final result = await _channel.invokeMethod<String>(
        'startVoiceInput',
        {'prompt': prompt},
      );
      return (result ?? '').trim();
    } on MissingPluginException {
      throw Exception('Input suara hanya tersedia di perangkat Android.');
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'Gagal memproses input suara.');
    } catch (e) {
      debugPrint('VoiceInputService error: $e');
      rethrow;
    }
  }
}
