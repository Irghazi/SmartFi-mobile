import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../shared/widgets/neo_badge.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_card.dart';
import '../../../shared/widgets/neo_input.dart';
import '../../../shared/widgets/neo_modal.dart';
import '../providers/app_lock_provider.dart';

/// Kartu pengaturan keamanan aplikasi (PIN 6-digit & Biometrik)
class SecuritySettingsCard extends ConsumerWidget {
  const SecuritySettingsCard({super.key});

  Future<void> _showPinSetupModal(
    BuildContext context,
    WidgetRef ref, {
    required bool isChanging,
  }) async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? errorMsg;

    await NeoModal.show(
      context: context,
      title: isChanging ? 'Ubah PIN Keamanan' : 'Buat PIN Keamanan',
      child: StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Masukkan 6 angka PIN untuk melindungi data keuangan SmartFi Anda.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              NeoInput(
                label: 'PIN BARU (6 ANGKA)',
                controller: pinController,
                hintText: 'Contoh: 123456',
                keyboardType: TextInputType.number,
                obscureText: true,
                onChanged: (_) {
                  if (pinController.text.length > 6) {
                    pinController.text = pinController.text.substring(0, 6);
                    pinController.selection =
                        TextSelection.collapsed(offset: pinController.text.length);
                  }
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
              ),
              const SizedBox(height: 12),
              NeoInput(
                label: 'KONFIRMASI PIN',
                controller: confirmController,
                hintText: 'Ulangi 6 angka PIN',
                keyboardType: TextInputType.number,
                obscureText: true,
                errorText: errorMsg,
                onChanged: (_) {
                  if (confirmController.text.length > 6) {
                    confirmController.text =
                        confirmController.text.substring(0, 6);
                    confirmController.selection = TextSelection.collapsed(
                        offset: confirmController.text.length);
                  }
                  if (errorMsg != null) setModalState(() => errorMsg = null);
                },
              ),
              const SizedBox(height: 18),
              NeoButton(
                text: 'Simpan PIN',
                variant: NeoButtonVariant.primary,
                onPressed: () async {
                  final pin = pinController.text.trim();
                  final confirm = confirmController.text.trim();
                  if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
                    setModalState(() => errorMsg = 'PIN harus tepat 6 angka.');
                    return;
                  }
                  if (pin != confirm) {
                    setModalState(
                        () => errorMsg = 'Konfirmasi PIN tidak sama.');
                    return;
                  }
                  await ref.read(appLockProvider.notifier).setupPin(pin);
                  if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('PIN keamanan berhasil diaktifkan!'),
                        backgroundColor: NeoColors.successGreen,
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );

    pinController.dispose();
    confirmController.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lockState = ref.watch(appLockProvider);
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);
    final secondaryCol = NeoColors.surfaceSecondary(context);

    return NeoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: lockState.isEnabled
                      ? NeoColors.successGreenLight
                      : NeoColors.headerBg(context),
                  border: Border.all(
                    color: lockState.isEnabled ? NeoColors.black : borderCol,
                    width: 2,
                  ),
                  boxShadow: NeoColors.hardShadow(offset: 2),
                ),
                child: Icon(
                  Icons.shield_outlined,
                  color: lockState.isEnabled ? NeoColors.black : textCol,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'KEAMANAN APLIKASI',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      'KUNCI PIN 6 ANGKA & SIDIK JARI',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: mutedCol,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              NeoBadge(
                text: lockState.isEnabled ? 'AKTIF' : 'NONAKTIF',
                backgroundColor: lockState.isEnabled
                    ? NeoColors.successGreenLight
                    : NeoColors.disabledSurface(context),
                textColor: lockState.isEnabled ? NeoColors.textDark : textCol,
                fontSize: 9,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Toggle Kunci Aplikasi
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: secondaryCol,
              border: Border.all(color: borderCol, width: 2),
              boxShadow: NeoColors.hardShadow(offset: 2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'KUNCI SAAT BUKA APLIKASI',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Minta PIN tiap membuka atau kembali ke SmartFi',
                        style: TextStyle(fontSize: 9, color: mutedCol),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: lockState.isEnabled,
                  activeTrackColor: NeoColors.successGreenLight,
                  activeThumbColor: NeoColors.successGreen,
                  onChanged: (val) async {
                    AudioService().playClickSound();
                    if (val && !lockState.hasPin) {
                      await _showPinSetupModal(context, ref, isChanging: false);
                    } else {
                      await ref.read(appLockProvider.notifier).setEnabled(val);
                    }
                  },
                ),
              ],
            ),
          ),

          if (lockState.isEnabled && lockState.isBiometricSupported) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: secondaryCol,
                border: Border.all(color: borderCol, width: 2),
                boxShadow: NeoColors.hardShadow(offset: 2),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'BUKA DENGAN SIDIK JARI / BIOMETRIK',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Gunakan sensor biometrik perangkat Anda',
                          style: TextStyle(fontSize: 9, color: mutedCol),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: lockState.useBiometric,
                    activeTrackColor: NeoColors.primaryBlueLight,
                    activeThumbColor: NeoColors.primaryBlue,
                    onChanged: (val) async {
                      AudioService().playClickSound();
                      HapticFeedback.selectionClick();
                      await ref
                          .read(appLockProvider.notifier)
                          .setUseBiometric(val);
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),

          NeoButton(
            text: lockState.hasPin ? 'Ubah PIN 6 Angka' : 'Atur PIN Keamanan',
            variant: NeoButtonVariant.outline,
            icon: Icon(Icons.pin_outlined, size: 18, color: textCol),
            onPressed: () => _showPinSetupModal(
              context,
              ref,
              isChanging: lockState.hasPin,
            ),
          ),
        ],
      ),
    );
  }
}
