import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/widgets/blueprint_background.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_card.dart';
import '../../../shared/widgets/neo_modal.dart';
import '../../auth/providers/auth_provider.dart';
import '../../categories/providers/category_provider.dart';
import '../../goals/providers/saving_goals_provider.dart';
import '../../onboarding/providers/onboarding_provider.dart';
import '../../recurring/providers/recurring_provider.dart';
import '../../security/providers/app_lock_provider.dart';
import '../../security/widgets/security_settings_card.dart';
import '../../update/providers/app_update_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/app_update_card.dart';
import '../widgets/audio_settings_card.dart';
import '../widgets/balance_correction_card.dart';
import '../widgets/bug_report_card.dart';
import '../widgets/danger_zone_card.dart';
import '../widgets/notification_settings_card.dart';
import '../widgets/profile_settings_card.dart';
import '../widgets/savings_target_card.dart';
import '../widgets/subscription_info_card.dart';
import '../widgets/theme_settings_card.dart';

class _SettingsTileItem {
  final String title;
  final String description;
  final IconData icon;
  final Color iconBgColor;
  final Color iconColor;
  final String? badgeText;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _SettingsTileItem({
    required this.title,
    required this.description,
    required this.icon,
    required this.iconBgColor,
    this.iconColor = NeoColors.black,
    this.badgeText,
    this.badgeColor,
    required this.onTap,
  });
}

/// Layar Pengaturan & Preferensi SmartFi dalam layout Grid Card Kiri-Kanan
/// dengan jendela detail terpusat berlatar gelap & blur.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _openDetailModal(
    BuildContext context, {
    required String title,
    required Widget detailWidget,
  }) {
    return NeoModal.show<void>(
      context: context,
      title: title,
      blurBackground: true,
      contentPadding: const EdgeInsets.all(10),
      child: detailWidget,
    );
  }

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    AudioService().playClickSound();

    final confirm = await NeoModal.show<bool>(
      context: context,
      title: 'Konfirmasi Keluar',
      blurBackground: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Apakah Anda yakin ingin keluar dari akun SmartFi ini?',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: NeoButton(
                  text: 'Batal',
                  variant: NeoButtonVariant.outline,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NeoButton(
                  text: 'Keluar',
                  variant: NeoButtonVariant.danger,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);

    final user = ref.watch(authStateProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);
    final updateState = ref.watch(appUpdateProvider);
    final lockState = ref.watch(appLockProvider);
    final goals = ref.watch(savingGoalsProvider);
    final dueRecurring = ref.watch(dueRecurringProvider);
    final categories = ref.watch(categoriesProvider).asData?.value ?? const [];

    final isDark = settings.themeMode == 'dark';
    final isAudioActive = !settings.isClickMuted || !settings.isAiMuted;

    final items = <_SettingsTileItem>[
      _SettingsTileItem(
        title: 'Profil Akun',
        description: user?.name.trim().isNotEmpty == true
            ? '${user!.name} • Ubah nama tampilan & info akun'
            : 'Kelola nama tampilan & informasi akun',
        icon: Icons.person,
        iconBgColor: NeoColors.primaryBlueLight,
        onTap: () => _openDetailModal(
          context,
          title: 'Profil Akun',
          detailWidget: const ProfileSettingsCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Target Bulanan',
        description:
            '${CurrencyFormatter.formatRupiah(settings.savingsTarget)}/bln • Atur target menabung',
        icon: Icons.savings_outlined,
        iconBgColor: NeoColors.successGreenLight,
        onTap: () => _openDetailModal(
          context,
          title: 'Target Tabungan Bulanan',
          detailWidget: const SavingsTargetCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Tema Tampilan',
        description: isDark
            ? 'Mode Gelap aktif • Pilih tampilan terang/gelap'
            : 'Mode Terang aktif • Pilih tampilan terang/gelap',
        icon: isDark ? Icons.dark_mode : Icons.light_mode,
        iconBgColor: NeoColors.yellowAccent,
        badgeText: isDark ? 'GELAP' : 'TERANG',
        badgeColor: NeoColors.yellowAccent,
        onTap: () => _openDetailModal(
          context,
          title: 'Tema Tampilan',
          detailWidget: const ThemeSettingsCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Efek Suara',
        description: isAudioActive
            ? 'Suara klik & AI aktif • Atur audio interaktif'
            : 'Semua suara dimatikan • Atur audio interaktif',
        icon: isAudioActive ? Icons.volume_up : Icons.volume_off,
        iconBgColor: NeoColors.primaryBlueLight,
        badgeText: isAudioActive ? 'AKTIF' : 'HENING',
        badgeColor: isAudioActive
            ? NeoColors.successGreenLight
            : NeoColors.disabledSurface(context),
        onTap: () => _openDetailModal(
          context,
          title: 'Efek Suara Aplikasi',
          detailWidget: const AudioSettingsCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Notifikasi',
        description: settings.isReminderActive
            ? 'Pengingat ${settings.reminderTime} WIB & deteksi anomali'
            : 'Atur pengingat harian & batas belanja anomali',
        icon: Icons.notifications_active,
        iconBgColor: NeoColors.yellowAccent,
        badgeText: settings.isReminderActive ? 'AKTIF' : null,
        badgeColor: NeoColors.successGreenLight,
        onTap: () => _openDetailModal(
          context,
          title: 'Pengaturan Notifikasi',
          detailWidget: const NotificationSettingsCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Koreksi Saldo',
        description: 'Sesuaikan saldo dompet agar cocok dengan uang nyata',
        icon: Icons.account_balance_wallet_outlined,
        iconBgColor: NeoColors.successGreenLight,
        onTap: () => _openDetailModal(
          context,
          title: 'Koreksi Saldo Dompet',
          detailWidget: const BalanceCorrectionCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Keamanan PIN',
        description: lockState.isEnabled
            ? 'Kunci 6 angka aktif${lockState.useBiometric ? ' + Biometrik' : ''}'
            : 'Aktifkan PIN 6 angka & kunci sidik jari',
        icon: Icons.shield_outlined,
        iconBgColor: lockState.isEnabled
            ? NeoColors.successGreenLight
            : NeoColors.surfaceSecondary(context),
        badgeText: lockState.isEnabled ? 'AKTIF' : null,
        badgeColor: NeoColors.successGreenLight,
        onTap: () => _openDetailModal(
          context,
          title: 'Keamanan Aplikasi',
          detailWidget: const SecuritySettingsCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Pembaruan App',
        description: updateState.hasUpdate
            ? 'Versi baru v${updateState.updateInfo!.latestVersion} siap diunduh'
            : '${updateState.currentVersion.displayLabel} • Cek rilis terbaru',
        icon: Icons.system_update,
        iconBgColor: updateState.hasUpdate
            ? NeoColors.yellowAccent
            : NeoColors.primaryBlueLight,
        badgeText: updateState.hasUpdate ? 'UPDATE' : null,
        badgeColor: NeoColors.yellowAccent,
        onTap: () => _openDetailModal(
          context,
          title: 'Pembaruan Aplikasi',
          detailWidget: const AppUpdateCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Langganan',
        description: 'Lihat status paket SmartFi dan kuota fitur AI',
        icon: Icons.workspace_premium,
        iconBgColor: NeoColors.yellowAccent,
        onTap: () => _openDetailModal(
          context,
          title: 'Status Langganan',
          detailWidget: const SubscriptionInfoCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Target Tabungan',
        description: goals.isEmpty
            ? 'Buat & pantau target wishlist bertenggat waktu'
            : '${goals.length} target aktif • Buka daftar tabungan',
        icon: Icons.flag,
        iconBgColor: NeoColors.successGreenLight,
        onTap: () => context.push('/goals'),
      ),
      _SettingsTileItem(
        title: 'Jadwal Rutin',
        description: dueRecurring.isNotEmpty
            ? '${dueRecurring.length} tagihan jatuh tempo menunggu konfirmasi'
            : 'Atur tagihan & pemasukan rutin mingguan/bulanan',
        icon: Icons.event_repeat,
        iconBgColor: dueRecurring.isNotEmpty
            ? NeoColors.yellowAccent
            : NeoColors.primaryBlueLight,
        badgeText: dueRecurring.isNotEmpty ? '${dueRecurring.length} DUE' : null,
        badgeColor: NeoColors.yellowAccent,
        onTap: () => context.push('/recurring'),
      ),
      _SettingsTileItem(
        title: 'Kelola Kategori',
        description: categories.isNotEmpty
            ? '${categories.length} kategori • Tambah atau ubah kategori'
            : 'Atur kategori pemasukan dan pengeluaran Anda',
        icon: Icons.category,
        iconBgColor: NeoColors.surfaceSecondary(context),
        onTap: () => context.push('/categories'),
      ),
      _SettingsTileItem(
        title: 'Panduan App',
        description: 'Putar ulang sambutan & tutorial interaktif fitur SmartFi',
        icon: Icons.help_outline,
        iconBgColor: NeoColors.primaryBlueLight,
        onTap: () => ref.read(onboardingProvider.notifier).replayTutorial(
              uid: user?.id,
              userName: user?.name ?? 'Pengguna SmartFi',
            ),
      ),
      _SettingsTileItem(
        title: 'Lapor Bug & Saran',
        description: 'Kirim keluhan atau masukan langsung ke tim SmartFi',
        icon: Icons.bug_report_outlined,
        iconBgColor: NeoColors.dangerRedLight,
        onTap: () => _openDetailModal(
          context,
          title: 'Lapor Bug & Saran',
          detailWidget: const BugReportCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Zona Bahaya',
        description: 'Reset seluruh riwayat transaksi atau data lokal aplikasi',
        icon: Icons.warning_amber_rounded,
        iconBgColor: NeoColors.dangerRedLight,
        onTap: () => _openDetailModal(
          context,
          title: 'Zona Bahaya',
          detailWidget: const DangerZoneCard(),
        ),
      ),
      _SettingsTileItem(
        title: 'Keluar Akun',
        description: 'Akhiri sesi SmartFi Anda pada perangkat ini',
        icon: Icons.logout,
        iconBgColor: NeoColors.dangerRed,
        iconColor: NeoColors.white,
        onTap: () => _handleLogout(context, ref),
      ),
    ];

    // Susun item berpasangan (kiri & kanan) agar grid bebas overflow di layar sempit 320px
    final rows = <Widget>[];
    for (int i = 0; i < items.length; i += 2) {
      final leftItem = items[i];
      final rightItem = i + 1 < items.length ? items[i + 1] : null;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _SettingsGridCard(item: leftItem)),
                const SizedBox(width: 12),
                Expanded(
                  child: rightItem != null
                      ? _SettingsGridCard(item: rightItem)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return BlueprintBackground(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header Pengaturan
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: NeoColors.surface(context),
                  border: Border.all(color: borderCol, width: 2),
                  boxShadow: NeoColors.hardShadow(offset: 3),
                ),
                child: Icon(Icons.settings, size: 24, color: textCol),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PENGATURAN',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        color: textCol,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'KETUK KARTU UNTUK MEMBUKA DETAIL PENGATURAN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: mutedCol,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...rows,
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _SettingsGridCard extends StatelessWidget {
  final _SettingsTileItem item;

  const _SettingsGridCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);

    return NeoCard(
      borderWidth: 3.0,
      shadowOffset: 5.0,
      padding: const EdgeInsets.all(12.0),
      onTap: item.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: item.iconBgColor,
                  border: Border.all(color: NeoColors.black, width: 2.0),
                  boxShadow: NeoColors.hardShadow(offset: 2.0),
                ),
                child: Icon(
                  item.icon,
                  size: 20,
                  color: item.iconColor,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: item.badgeText != null
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: item.badgeColor ?? NeoColors.yellowAccent,
                            border: Border.all(color: NeoColors.black, width: 1.5),
                          ),
                          child: Text(
                            item.badgeText!,
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: NeoColors.black,
                              letterSpacing: 0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        )
                      : Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: mutedCol,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.title.toUpperCase(),
            style: TextStyle(
              fontSize: 12.0,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
              color: textCol,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            item.description,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: mutedCol,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
