import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../shared/widgets/blueprint_background.dart';
import '../../../shared/widgets/neo_card.dart';
import '../providers/app_lock_provider.dart';

/// Layar kunci keamanan Neobrutalism (PIN 6-digit + Biometrik)
class AppLockOverlay extends ConsumerStatefulWidget {
  const AppLockOverlay({super.key});

  @override
  ConsumerState<AppLockOverlay> createState() => _AppLockOverlayState();
}

class _AppLockOverlayState extends ConsumerState<AppLockOverlay> {
  String _enteredPin = '';
  String? _errorText;
  bool _isVerifying = false;
  bool _autoBiometricTriggered = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncCooldown();
      _maybeAutoPromptBiometric();
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _syncCooldown() async {
    final secs = await ref.read(appLockProvider.notifier).getRemainingCooldownSeconds();
    if (!mounted || secs <= 0) return;
    _startCooldownTimer(secs);
  }

  void _startCooldownTimer(int seconds) {
    _cooldownTimer?.cancel();
    setState(() {
      _cooldownSeconds = seconds;
      _errorText = 'Terlalu banyak percobaan salah. Tunggu $seconds detik.';
      _isVerifying = false;
      _enteredPin = '';
    });
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() {
          _cooldownSeconds = 0;
          _errorText = null;
        });
      } else {
        setState(() {
          _cooldownSeconds--;
          _errorText =
              'Terlalu banyak percobaan salah. Tunggu $_cooldownSeconds detik.';
        });
      }
    });
  }

  Future<void> _maybeAutoPromptBiometric() async {
    if (_autoBiometricTriggered || !mounted) return;
    final lockState = ref.read(appLockProvider);
    if (lockState.isLocked && lockState.useBiometric && lockState.isBiometricSupported) {
      _autoBiometricTriggered = true;
      await ref.read(appLockProvider.notifier).unlockWithBiometric();
    }
  }

  Future<void> _onDigitPressed(String digit) async {
    if (_isVerifying || _cooldownSeconds > 0 || _enteredPin.length >= 6) return;
    AudioService().playClickSound();
    final next = '$_enteredPin$digit';
    setState(() {
      _enteredPin = next;
      _errorText = null;
    });

    if (next.length == 6) {
      setState(() => _isVerifying = true);
      final ok = await ref.read(appLockProvider.notifier).unlockWithPin(next);
      if (!mounted) return;
      if (!ok) {
        final cooldown =
            await ref.read(appLockProvider.notifier).getRemainingCooldownSeconds();
        if (!mounted) return;
        if (cooldown > 0) {
          _startCooldownTimer(cooldown);
        } else {
          setState(() {
            _enteredPin = '';
            _errorText = 'PIN salah. Silakan coba lagi.';
            _isVerifying = false;
          });
        }
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty || _isVerifying) return;
    AudioService().playClickSound();
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _errorText = null;
    });
  }

  Widget _buildKeyButton({
    required BuildContext context,
    required Widget child,
    required VoidCallback? onTap,
    Color? bgColor,
  }) {
    final borderCol = NeoColors.border(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: bgColor ?? NeoColors.surfaceSecondary(context),
          border: Border.all(color: borderCol, width: 2.5),
          boxShadow: NeoColors.hardShadow(offset: 3),
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockProvider);
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);

    return Scaffold(
      body: BlueprintBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: NeoCard(
                  shadowOffset: 8,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: NeoColors.yellowAccent,
                          border: Border.all(color: NeoColors.black, width: 3),
                          boxShadow: NeoColors.hardShadow(offset: 3),
                        ),
                        child: const Icon(Icons.lock, size: 28, color: NeoColors.black),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'SMARTFI TERKUNCI',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          letterSpacing: 0.6,
                          color: textCol,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Masukkan PIN 6 angka untuk melanjutkan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: mutedCol,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Indikator 6 Kotak PIN (responsif untuk layar sempit 320px)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 264),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(6, (idx) {
                            final filled = idx < _enteredPin.length;
                            return Expanded(
                              child: Container(
                                height: 40,
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                decoration: BoxDecoration(
                                  color: filled
                                      ? NeoColors.primaryBlue
                                      : NeoColors.surfaceSecondary(context),
                                  border: Border.all(
                                    color: _errorText != null
                                        ? NeoColors.dangerRed
                                        : borderCol,
                                    width: 2.5,
                                  ),
                                  boxShadow: NeoColors.hardShadow(offset: 2),
                                ),
                                alignment: Alignment.center,
                                child: filled
                                    ? Container(
                                        width: 10,
                                        height: 10,
                                        decoration: const BoxDecoration(
                                          color: NeoColors.white,
                                          shape: BoxShape.circle,
                                        ),
                                      )
                                    : null,
                              ),
                            );
                          }),
                        ),
                      ),

                      if (_errorText != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: NeoColors.dangerRed,
                            border: Border.all(color: NeoColors.black, width: 2),
                          ),
                          child: Text(
                            _errorText!,
                            style: const TextStyle(
                              color: NeoColors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),

                      // Keypad Angka 1-9, Bio, 0, Hapus
                      for (final row in [
                        ['1', '2', '3'],
                        ['4', '5', '6'],
                        ['7', '8', '9'],
                      ]) ...[
                        Row(
                          children: [
                            for (int i = 0; i < row.length; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              Expanded(
                                child: _buildKeyButton(
                                  context: context,
                                  onTap: () => _onDigitPressed(row[i]),
                                  child: Text(
                                    row[i],
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: textCol,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],

                      Row(
                        children: [
                          Expanded(
                            child: (lockState.useBiometric &&
                                    lockState.isBiometricSupported)
                                ? _buildKeyButton(
                                    context: context,
                                    bgColor: NeoColors.primaryBlueLight,
                                    onTap: () {
                                      AudioService().playClickSound();
                                      ref
                                          .read(appLockProvider.notifier)
                                          .unlockWithBiometric();
                                    },
                                    child: const Icon(
                                      Icons.fingerprint,
                                      size: 26,
                                      color: NeoColors.black,
                                    ),
                                  )
                                : const SizedBox(height: 54),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildKeyButton(
                              context: context,
                              onTap: () => _onDigitPressed('0'),
                              child: Text(
                                '0',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: textCol,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildKeyButton(
                              context: context,
                              bgColor: NeoColors.dangerRedLight,
                              onTap: _onBackspace,
                              child: const Icon(
                                Icons.backspace_outlined,
                                size: 22,
                                color: NeoColors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
