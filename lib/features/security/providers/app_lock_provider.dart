import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/app_lock_service.dart';

class AppLockState {
  final bool isLoaded;
  final bool isEnabled;
  final bool hasPin;
  final bool useBiometric;
  final bool isBiometricSupported;
  final bool isLocked;

  const AppLockState({
    this.isLoaded = false,
    this.isEnabled = false,
    this.hasPin = false,
    this.useBiometric = false,
    this.isBiometricSupported = false,
    this.isLocked = false,
  });

  AppLockState copyWith({
    bool? isLoaded,
    bool? isEnabled,
    bool? hasPin,
    bool? useBiometric,
    bool? isBiometricSupported,
    bool? isLocked,
  }) {
    return AppLockState(
      isLoaded: isLoaded ?? this.isLoaded,
      isEnabled: isEnabled ?? this.isEnabled,
      hasPin: hasPin ?? this.hasPin,
      useBiometric: useBiometric ?? this.useBiometric,
      isBiometricSupported: isBiometricSupported ?? this.isBiometricSupported,
      isLocked: isLocked ?? this.isLocked,
    );
  }
}

class AppLockNotifier extends StateNotifier<AppLockState> {
  final AppLockService _service;

  AppLockNotifier(this._service) : super(const AppLockState()) {
    init();
  }

  Future<void> init() async {
    final config = await _service.loadConfig();
    final bioSupported = await _service.canUseBiometric();
    if (!mounted) return;
    state = AppLockState(
      isLoaded: true,
      isEnabled: config.isEnabled,
      hasPin: config.hasPin,
      useBiometric: config.useBiometric && bioSupported,
      isBiometricSupported: bioSupported,
      isLocked: config.isEnabled && config.hasPin,
    );
  }

  Future<void> setupPin(String pin) async {
    await _service.savePin(pin);
    if (!mounted) return;
    state = state.copyWith(
      isLoaded: true,
      isEnabled: true,
      hasPin: true,
      isLocked: false,
    );
  }

  Future<void> setEnabled(bool enabled) async {
    await _service.setLockEnabled(enabled);
    if (!mounted) return;
    state = state.copyWith(
      isEnabled: enabled && state.hasPin,
      useBiometric: enabled ? state.useBiometric : false,
      isLocked: false,
    );
  }

  Future<void> setUseBiometric(bool enabled) async {
    await _service.setBiometricEnabled(enabled);
    if (!mounted) return;
    state = state.copyWith(useBiometric: enabled && state.isBiometricSupported);
  }

  Future<bool> unlockWithPin(String pin) async {
    final ok = await _service.verifyPin(pin);
    if (ok && mounted) {
      state = state.copyWith(isLocked: false);
    }
    return ok;
  }

  Future<bool> unlockWithBiometric() async {
    if (!state.useBiometric || !state.isBiometricSupported) return false;
    final ok = await _service.authenticateBiometric();
    if (ok && mounted) {
      await _service.clearFailedAttempts();
      state = state.copyWith(isLocked: false);
    }
    return ok;
  }

  Future<int> getRemainingCooldownSeconds() {
    return _service.getRemainingCooldownSeconds();
  }

  void lockIfEnabled() {
    if (!state.isEnabled || !state.hasPin) return;
    if (_service.consumeSuppressionIfActive()) return;
    if (!state.isLocked && mounted) {
      state = state.copyWith(isLocked: true);
    }
  }
}

final appLockProvider = StateNotifierProvider<AppLockNotifier, AppLockState>((ref) {
  return AppLockNotifier(AppLockService());
});
