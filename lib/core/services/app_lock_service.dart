import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Layanan keamanan lokal untuk PIN 6-digit & Biometrik Android
class AppLockService {
  static final AppLockService _instance = AppLockService._internal();
  factory AppLockService() => _instance;
  AppLockService._internal();

  static const MethodChannel _channel =
      MethodChannel('com.smartfi.mobile/security');

  static const String _enabledKey = 'smartfi_lock_enabled';
  static const String _pinHashKey = 'smartfi_lock_pin_hash';
  static const String _pinSaltKey = 'smartfi_lock_pin_salt';
  static const String _biometricKey = 'smartfi_lock_biometric';
  static const String _failedAttemptsKey = 'smartfi_lock_failed_attempts';
  static const String _lockedUntilMsKey = 'smartfi_lock_locked_until_ms';

  static const int maxFailedAttempts = 5;
  static const int cooldownDurationSeconds = 30;

  DateTime? _suppressUntil;

  /// Mencegah lock screen muncul ketika pengguna kembali dari dialog sistem
  /// (mis. Voice Input, BiometricPrompt, DatePicker, atau Share Sheet)
  void suppressNextResumeLock({
    Duration duration = const Duration(seconds: 20),
  }) {
    _suppressUntil = DateTime.now().add(duration);
  }

  bool consumeSuppressionIfActive() {
    final until = _suppressUntil;
    _suppressUntil = null;
    if (until == null) return false;
    return DateTime.now().isBefore(until);
  }

  /// Hash deterministik berbasis SHA-256 style / salted mixer (tanpa dependensi eksternal)
  static String hashPin(String pin, String salt) {
    final input = utf8.encode('$salt::smartfi::$pin');
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (int round = 0; round < 64; round++) {
      for (int i = 0; i < input.length; i++) {
        h1 ^= (input[i] + round) & 0xff;
        h1 = (h1 * 0x01000193) & 0xffffffff;
        h2 = ((h2 << 5) - h2 + input[i] + h1) & 0xffffffff;
      }
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}_${h2.toRadixString(16).padLeft(8, '0')}';
  }

  String _generateSalt() {
    final rng = Random.secure();
    return List.generate(12, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<({bool isEnabled, bool hasPin, bool useBiometric})> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_enabledKey) ?? false;
    final hash = prefs.getString(_pinHashKey) ?? '';
    final biometric = prefs.getBool(_biometricKey) ?? false;
    return (
      isEnabled: enabled && hash.isNotEmpty,
      hasPin: hash.isNotEmpty,
      useBiometric: biometric,
    );
  }

  Future<void> savePin(String pin) async {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      throw Exception('PIN wajib terdiri dari 6 angka.');
    }
    final prefs = await SharedPreferences.getInstance();
    final salt = _generateSalt();
    final digest = hashPin(pin, salt);
    await prefs.setString(_pinSaltKey, salt);
    await prefs.setString(_pinHashKey, digest);
    await prefs.setBool(_enabledKey, true);
    await clearFailedAttempts();
  }

  Future<bool> verifyPin(String pin) async {
    final cooldown = await getRemainingCooldownSeconds();
    if (cooldown > 0) return false;

    final prefs = await SharedPreferences.getInstance();
    final salt = prefs.getString(_pinSaltKey) ?? '';
    final storedHash = prefs.getString(_pinHashKey) ?? '';
    if (salt.isEmpty || storedHash.isEmpty) return false;

    final isMatch = hashPin(pin, salt) == storedHash;
    if (isMatch) {
      await clearFailedAttempts();
    } else {
      await recordFailedAttempt();
    }
    return isMatch;
  }

  Future<int> getRemainingCooldownSeconds([DateTime? now]) async {
    final prefs = await SharedPreferences.getInstance();
    final lockedUntilMs = prefs.getInt(_lockedUntilMsKey) ?? 0;
    if (lockedUntilMs <= 0) return 0;
    final refMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final diffMs = lockedUntilMs - refMs;
    if (diffMs <= 0) {
      await prefs.remove(_lockedUntilMsKey);
      return 0;
    }
    return (diffMs / 1000).ceil();
  }

  Future<int> recordFailedAttempt([DateTime? now]) async {
    final prefs = await SharedPreferences.getInstance();
    final attempts = (prefs.getInt(_failedAttemptsKey) ?? 0) + 1;
    await prefs.setInt(_failedAttemptsKey, attempts);
    if (attempts >= maxFailedAttempts) {
      final ref = now ?? DateTime.now();
      final untilMs =
          ref.add(const Duration(seconds: cooldownDurationSeconds)).millisecondsSinceEpoch;
      await prefs.setInt(_lockedUntilMsKey, untilMs);
      await prefs.setInt(_failedAttemptsKey, 0);
      return cooldownDurationSeconds;
    }
    return 0;
  }

  Future<void> clearFailedAttempts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_failedAttemptsKey);
    await prefs.remove(_lockedUntilMsKey);
  }

  Future<void> setLockEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    if (!enabled) {
      await prefs.setBool(_biometricKey, false);
    }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricKey, enabled);
  }

  Future<bool> canUseBiometric() async {
    try {
      final supported = await _channel.invokeMethod<bool>('canUseBiometric');
      return supported ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateBiometric() async {
    suppressNextResumeLock();
    try {
      final ok = await _channel.invokeMethod<bool>('authenticateBiometric', {
        'title': 'Buka Kunci SmartFi',
        'subtitle': 'Verifikasi sidik jari atau kunci perangkat untuk melanjutkan',
      });
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
