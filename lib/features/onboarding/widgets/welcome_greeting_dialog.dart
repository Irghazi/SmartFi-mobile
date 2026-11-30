import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../shared/widgets/neo_button.dart';

/// Dialog sambutan pengguna baru sebelum memulai tutorial interaktif
class WelcomeGreetingDialog extends StatelessWidget {
  final String userName;
  final bool isReplay;
  final VoidCallback onStartTutorial;
  final VoidCallback onSkip;

  const WelcomeGreetingDialog({
    super.key,
    required this.userName,
    this.isReplay = false,
    required this.onStartTutorial,
    required this.onSkip,
  });

  static Future<String?> show(
    BuildContext context, {
    required String userName,
    bool isReplay = false,
  }) {
    AudioService().playClickSound();
    return showGeneralDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xB3000000),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogCtx, _, __) {
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6.0, sigmaY: 6.0),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Center(
              child: WelcomeGreetingDialog(
                userName: userName,
                isReplay: isReplay,
                onStartTutorial: () => Navigator.of(dialogCtx).pop('start'),
                onSkip: () => Navigator.of(dialogCtx).pop('skip'),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final borderCol = NeoColors.border(context);
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: NeoColors.surface(context),
          border: Border.all(color: borderCol, width: 4),
          boxShadow: NeoColors.hardShadow(offset: 8),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: NeoColors.yellowAccent,
                      border: Border.all(color: NeoColors.black, width: 2.5),
                      boxShadow: NeoColors.hardShadow(offset: 3),
                    ),
                    child: const Icon(
                      Icons.waving_hand_rounded,
                      color: NeoColors.black,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isReplay
                              ? 'PANDUAN SMARTFI'
                              : 'SELAMAT DATANG!',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: NeoColors.blueAccentText(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Halo, $userName',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: textCol,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: NeoColors.surfaceSecondary(context),
                  border: Border.all(color: borderCol, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isReplay
                          ? 'Mari lihat kembali fungsi setiap halaman dan tombol penting di SmartFi.'
                          : 'Terima kasih telah bergabung dengan SmartFi! Mari ikuti panduan singkat agar Anda langsung menguasai semua fitur pencatatan cerdas, Wishlist Saving, dan Mentor AI.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                        color: textCol,
                      ),
                    ),
                    if (!isReplay) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Setelah panduan selesai, Anda akan dipandu mengisi saldo awal dompet Anda.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: mutedCol,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              NeoButton(
                text: 'MULAI TUTORIAL',
                variant: NeoButtonVariant.primary,
                icon: const Icon(
                  Icons.explore_outlined,
                  size: 18,
                  color: NeoColors.white,
                ),
                onPressed: onStartTutorial,
              ),
              const SizedBox(height: 10),
              NeoButton(
                text: 'LEWATI TUTORIAL',
                variant: NeoButtonVariant.outline,
                onPressed: onSkip,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
