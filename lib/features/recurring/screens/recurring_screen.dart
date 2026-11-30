import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/recurring_transaction_model.dart';
import '../../../shared/widgets/blueprint_background.dart';
import '../../../shared/widgets/neo_app_bar.dart';
import '../../../shared/widgets/neo_badge.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_card.dart';
import '../../auth/providers/auth_provider.dart';
import '../../categories/providers/category_provider.dart';
import '../providers/recurring_provider.dart';
import '../widgets/recurring_form_modal.dart';

/// Layar pengelolaan Transaksi Rutin & Pengingat Tagihan Otomatis (Point 5)
class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  Future<void> _recordDue(
    BuildContext context,
    WidgetRef ref,
    RecurringTransactionModel rule,
  ) async {
    try {
      await ref.read(recurringProvider.notifier).recordRuleNow(rule);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${rule.title}" berhasil dicatat!'),
            backgroundColor: NeoColors.successGreen,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: NeoColors.dangerRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(authStateProvider).asData?.value?.id;
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? CategoryModel.defaultCategories;
    final rules = ref.watch(recurringProvider);
    final dueRules = ref.watch(dueRecurringProvider);

    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);

    return Scaffold(
      appBar: NeoAppBar(
        title: 'Transaksi Rutin',
        leading: GestureDetector(
          onTap: () {
            AudioService().playClickSound();
            Navigator.of(context).pop();
          },
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: NeoColors.surfaceSecondary(context),
              border: Border.all(color: borderCol, width: 2.0),
              boxShadow: NeoColors.hardShadow(offset: 2.0),
            ),
            child: Icon(Icons.arrow_back, color: textCol, size: 20),
          ),
        ),
      ),
      body: BlueprintBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            NeoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: NeoColors.yellowAccent,
                          border: Border.all(color: NeoColors.black, width: 2),
                          boxShadow: NeoColors.hardShadow(offset: 2),
                        ),
                        child: const Icon(Icons.event_repeat, size: 24, color: NeoColors.black),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'TRANSAKSI RUTIN & TAGIHAN',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                letterSpacing: 0.4,
                              ),
                            ),
                            Text(
                              'Jadwalkan gaji atau tagihan rutin agar tidak terlewat.',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                                color: mutedCol,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  NeoButton(
                    text: 'Tambah Jadwal Rutin',
                    icon: const Icon(Icons.add, color: NeoColors.white),
                    onPressed: userId == null
                        ? null
                        : () {
                            RecurringFormModal.show(
                              context: context,
                              userId: userId,
                              categories: categories,
                              onSave: (rule) async {
                                await ref.read(recurringProvider.notifier).addRule(rule);
                              },
                            );
                          },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Bagian Tagihan Jatuh Tempo
            if (dueRules.isNotEmpty) ...[
              NeoCard(
                backgroundColor: NeoColors.yellowAccent,
                borderColor: NeoColors.black,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.notifications_active,
                            size: 20, color: NeoColors.black),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'JATUH TEMPO (${dueRules.length})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              color: NeoColors.textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...dueRules.map((rule) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: NeoColors.white,
                          border: Border.all(color: NeoColors.black, width: 2),
                          boxShadow: NeoColors.hardShadow(offset: 2),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rule.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                      color: NeoColors.textDark,
                                    ),
                                  ),
                                  Text(
                                    '${CurrencyFormatter.formatRupiah(rule.nominal)} • ${rule.scheduleLabel}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                      color: NeoColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            NeoButton(
                              text: 'Catat',
                              isFullWidth: false,
                              variant: NeoButtonVariant.success,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              onPressed: () => _recordDue(context, ref, rule),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            if (rules.isEmpty)
              NeoCard(
                child: Column(
                  children: [
                    Icon(Icons.event_note, size: 40, color: mutedCol),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada jadwal transaksi rutin.',
                      style: TextStyle(fontWeight: FontWeight.w800, color: textCol),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tambahkan jadwal seperti Gaji bulanan, Kos, Listrik, atau Internet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: mutedCol),
                    ),
                  ],
                ),
              )
            else
              ...rules.map((rule) {
                final isDue = rule.isDueNow(DateTime.now());
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: NeoCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rule.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: textCol,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${rule.isIncome ? '+' : '-'} ${CurrencyFormatter.formatRupiah(rule.nominal)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      color: rule.isIncome
                                          ? NeoColors.incomeText(context)
                                          : NeoColors.expenseText(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: rule.isActive,
                              activeTrackColor: NeoColors.primaryBlueLight,
                              activeThumbColor: NeoColors.primaryBlue,
                              onChanged: (_) {
                                AudioService().playClickSound();
                                ref.read(recurringProvider.notifier).toggleActive(rule.id);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            NeoBadge(text: rule.categoryName, fontSize: 9),
                            NeoBadge(
                              text: rule.scheduleLabel,
                              backgroundColor: NeoColors.primaryBlueLight,
                              fontSize: 9,
                            ),
                            NeoBadge(
                              text: rule.autoCreate ? 'OTOMATIS' : 'PENGINGAT',
                              backgroundColor: rule.autoCreate
                                  ? NeoColors.successGreenLight
                                  : NeoColors.surfaceSecondary(context),
                              textColor: rule.autoCreate ? NeoColors.textDark : textCol,
                              fontSize: 9,
                            ),
                            if (isDue)
                              const NeoBadge(
                                text: 'JATUH TEMPO',
                                backgroundColor: NeoColors.dangerRedLight,
                                fontSize: 9,
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            if (isDue) ...[
                              Expanded(
                                child: NeoButton(
                                  text: 'Catat Sekarang',
                                  variant: NeoButtonVariant.success,
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  onPressed: () => _recordDue(context, ref, rule),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: NeoButton(
                                text: 'Ubah',
                                variant: NeoButtonVariant.outline,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                onPressed: userId == null
                                    ? null
                                    : () {
                                        RecurringFormModal.show(
                                          context: context,
                                          userId: userId,
                                          categories: categories,
                                          editingRule: rule,
                                          onSave: (updated) async {
                                            await ref
                                                .read(recurringProvider.notifier)
                                                .updateRule(updated);
                                          },
                                        );
                                      },
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                AudioService().playClickSound();
                                ref.read(recurringProvider.notifier).deleteRule(rule.id);
                              },
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: NeoColors.dangerRedLight,
                                  border: Border.all(color: NeoColors.black, width: 2),
                                  boxShadow: NeoColors.hardShadow(offset: 2),
                                ),
                                child: const Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: NeoColors.black,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
