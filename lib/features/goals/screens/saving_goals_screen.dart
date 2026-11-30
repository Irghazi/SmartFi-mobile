import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../shared/widgets/blueprint_background.dart';
import '../../../shared/widgets/neo_app_bar.dart';
import '../../../shared/widgets/neo_badge.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_card.dart';
import '../../../shared/widgets/neo_modal.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/saving_goals_provider.dart';
import '../widgets/goal_form_modal.dart';
import '../widgets/goal_topup_modal.dart';

/// Layar Target Menabung Bertujuan / Wishlist Tracker (Point 7)
class SavingGoalsScreen extends ConsumerWidget {
  const SavingGoalsScreen({super.key});

  Future<void> _openGoalForm(
    BuildContext context,
    WidgetRef ref,
    String userId, {
    SavingGoalModel? existing,
  }) async {
    await NeoModal.show(
      context: context,
      title: existing == null ? 'Buat Target Tabungan' : 'Edit Target Tabungan',
      child: GoalFormModal(
        existingGoal: existing,
        userId: userId,
        onSave: (goal) async {
          final notifier = ref.read(savingGoalsProvider.notifier);
          if (existing == null) {
            await notifier.addGoal(goal);
          } else {
            await notifier.updateGoal(goal);
          }
        },
      ),
    );
  }

  Future<void> _openTopUpModal(BuildContext context, SavingGoalModel goal) async {
    await NeoModal.show(
      context: context,
      title: 'Setor Target Tabungan',
      child: GoalTopUpModal(goal: goal),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    SavingGoalModel goal,
  ) async {
    final confirmed = await NeoModal.show<bool>(
      context: context,
      title: 'Hapus Target?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Hapus target "${goal.title}"? Riwayat transaksi tabungan yang sudah tercatat tidak akan terhapus.',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: NeoButton(
                  text: 'BATAL',
                  variant: NeoButtonVariant.outline,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NeoButton(
                  text: 'HAPUS',
                  variant: NeoButtonVariant.danger,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(savingGoalsProvider.notifier).deleteGoal(goal.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(authStateProvider).asData?.value?.id ?? 'guest';
    final goals = ref.watch(savingGoalsProvider);

    final totalSaved = goals.fold<int>(0, (s, g) => s + g.achievedAmount);
    final totalTarget = goals.fold<int>(0, (s, g) => s + g.effectiveTargetAmount);
    final completedCount = goals.where((g) => g.isCompleted).length;

    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);

    return Scaffold(
      appBar: NeoAppBar(
        title: 'Wishlist Saving',
        showWishlistShortcut: false,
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
                          color: NeoColors.successGreenLight,
                          border: Border.all(color: NeoColors.black, width: 2),
                          boxShadow: NeoColors.hardShadow(offset: 2),
                        ),
                        child: const Icon(Icons.flag, size: 24, color: NeoColors.black),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TARGET MENABUNG BERTUJUAN',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: textCol,
                              ),
                            ),
                            Text(
                              '${goals.length} target • $completedCount tercapai',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: mutedCol,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: NeoColors.surfaceSecondary(context),
                      border: Border.all(color: borderCol, width: 2),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'TERKUMPUL',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                  color: mutedCol,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                CurrencyFormatter.formatRupiah(totalSaved),
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: NeoColors.incomeText(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'TOTAL TARGET',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                  color: mutedCol,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                CurrencyFormatter.formatRupiah(totalTarget),
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: textCol,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  NeoButton(
                    text: 'BUAT TARGET BARU',
                    variant: NeoButtonVariant.primary,
                    icon: const Icon(Icons.add, size: 18, color: NeoColors.white),
                    onPressed: () => _openGoalForm(context, ref, userId),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (goals.isEmpty)
              NeoCard(
                child: Column(
                  children: [
                    Icon(Icons.savings_outlined, size: 42, color: mutedCol),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada target tabungan.',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: textCol,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Buat target Dana Darurat, Gadget, Liburan, atau wishlist lain dan pantau progresnya di sini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: mutedCol,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...goals.map((goal) {
                final accent = CategoryIcons.parseColor(goal.colorHex);
                final monthlyHint = goal.recommendedMonthlyDeposit();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: NeoCard(
                    onTap: () => context.push('/goals/${goal.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: accent,
                                border: Border.all(color: NeoColors.black, width: 2),
                                boxShadow: NeoColors.hardShadow(offset: 2),
                              ),
                              child: Icon(
                                goal.hasWishlistItems || goal.hasFolders
                                    ? Icons.folder
                                    : CategoryIcons.getIcon(goal.iconName),
                                size: 22,
                                color: NeoColors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          goal.title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                            color: textCol,
                                          ),
                                        ),
                                      ),
                                      if (goal.isCompleted)
                                        const NeoBadge(
                                          text: 'TERCAPAI',
                                          backgroundColor: NeoColors.successGreenLight,
                                        )
                                      else
                                        NeoBadge(
                                          text: '${goal.progressPercent}%',
                                          backgroundColor: NeoColors.primaryBlueLight,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${CurrencyFormatter.formatRupiah(goal.achievedAmount)} / ${CurrencyFormatter.formatRupiah(goal.effectiveTargetAmount)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: mutedCol,
                                    ),
                                  ),
                                  if (goal.hasWishlistItems || goal.hasFolders) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '${goal.folders.length} sub-folder • ${goal.purchasedItemCount}/${goal.totalItemCount} item dibeli',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11,
                                        color: NeoColors.blueAccentText(context),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          height: 16,
                          decoration: BoxDecoration(
                            color: NeoColors.surfaceSecondary(context),
                            border: Border.all(color: borderCol, width: 2),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: goal.progress,
                            child: Container(color: goal.isCompleted ? NeoColors.successGreen : accent),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (goal.targetDate != null || !goal.isCompleted)
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            children: [
                              if (!goal.isCompleted)
                                Text(
                                  'Kurang ${CurrencyFormatter.formatRupiah(goal.remainingAmount)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: mutedCol,
                                  ),
                                ),
                              if (goal.targetDate != null)
                                Text(
                                  'Tenggat: ${DateFormat('dd MMM yyyy', 'id_ID').format(goal.targetDate!)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: mutedCol,
                                  ),
                                ),
                              if (monthlyHint != null && monthlyHint > 0)
                                Text(
                                  'Saran setor: ${CurrencyFormatter.formatRupiah(monthlyHint)}/bln',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11,
                                    color: NeoColors.blueAccentText(context),
                                  ),
                                ),
                            ],
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: NeoButton(
                                text: 'BUKA FOLDER',
                                variant: NeoButtonVariant.secondary,
                                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                                icon: const Icon(Icons.folder_open, size: 16, color: NeoColors.black),
                                onPressed: () => context.push('/goals/${goal.id}'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: NeoButton(
                                text: 'SETOR',
                                variant: NeoButtonVariant.success,
                                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                                icon: const Icon(Icons.add_card, size: 16, color: NeoColors.black),
                                onPressed: () => _openTopUpModal(context, goal),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _openGoalForm(context, ref, userId, existing: goal),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: NeoColors.surfaceSecondary(context),
                                  border: Border.all(color: borderCol, width: 2),
                                  boxShadow: NeoColors.hardShadow(offset: 2),
                                ),
                                child: Icon(Icons.edit, size: 18, color: textCol),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _confirmDelete(context, ref, goal),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: NeoColors.dangerRedLight,
                                  border: Border.all(color: NeoColors.black, width: 2),
                                  boxShadow: NeoColors.hardShadow(offset: 2),
                                ),
                                child: const Icon(Icons.delete_outline, size: 18, color: NeoColors.black),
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
