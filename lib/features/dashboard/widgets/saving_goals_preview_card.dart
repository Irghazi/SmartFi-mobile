import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/category_model.dart';
import '../../../shared/widgets/neo_badge.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_card.dart';
import '../../goals/providers/saving_goals_provider.dart';

/// Kartu ringkasan Target Menabung Bertujuan di halaman Dashboard (Point 7)
class SavingGoalsPreviewCard extends ConsumerWidget {
  const SavingGoalsPreviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(savingGoalsProvider);
    final previewGoals = goals.take(3).toList();
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);

    return NeoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: NeoColors.successGreenLight,
                  border: Border.all(color: NeoColors.black, width: 2),
                ),
                child: const Icon(Icons.flag, size: 18, color: NeoColors.black),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'TARGET TABUNGAN',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    letterSpacing: 0.4,
                    color: textCol,
                  ),
                ),
              ),
              NeoBadge(
                text: '${goals.length} TARGET',
                backgroundColor: NeoColors.primaryBlueLight,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (previewGoals.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: NeoColors.surfaceSecondary(context),
                border: Border.all(color: borderCol, width: 2),
              ),
              child: Text(
                'Belum ada target menabung. Tetapkan target Dana Darurat atau wishlistmu sekarang.',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: mutedCol,
                ),
              ),
            )
          else
            ...previewGoals.map((goal) {
              final accent = CategoryIcons.parseColor(goal.colorHex);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => GoRouter.maybeOf(context)?.push('/goals/${goal.id}'),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: NeoColors.surfaceSecondary(context),
                      border: Border.all(color: borderCol, width: 2),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              goal.hasWishlistItems || goal.hasFolders
                                  ? Icons.folder
                                  : CategoryIcons.getIcon(goal.iconName),
                              size: 16,
                              color: accent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                goal.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color: textCol,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${goal.progressPercent}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                color: goal.isCompleted
                                    ? NeoColors.incomeText(context)
                                    : textCol,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: 10,
                          decoration: BoxDecoration(
                            color: NeoColors.surface(context),
                            border: Border.all(color: borderCol, width: 1.5),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: goal.progress,
                            child: Container(
                              color: goal.isCompleted ? NeoColors.successGreen : accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          goal.hasWishlistItems
                              ? '${CurrencyFormatter.formatRupiah(goal.achievedAmount)} / ${CurrencyFormatter.formatRupiah(goal.effectiveTargetAmount)} • ${goal.purchasedItemCount}/${goal.totalItemCount} item'
                              : '${CurrencyFormatter.formatRupiah(goal.currentAmount)} / ${CurrencyFormatter.formatRupiah(goal.effectiveTargetAmount)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            color: mutedCol,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 6),
          NeoButton(
            text: goals.isEmpty ? 'BUAT TARGET TABUNGAN' : 'KELOLA TARGET TABUNGAN',
            variant: NeoButtonVariant.secondary,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            icon: const Icon(Icons.savings, size: 18, color: NeoColors.black),
            onPressed: () => context.push('/goals'),
          ),
        ],
      ),
    );
  }
}
