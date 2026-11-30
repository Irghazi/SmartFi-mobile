import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_input.dart';
import '../providers/saving_goals_provider.dart';

/// Modal setor dana ke Target Menabung Bertujuan (Point 7)
class GoalTopUpModal extends ConsumerStatefulWidget {
  final SavingGoalModel goal;

  const GoalTopUpModal({
    super.key,
    required this.goal,
  });

  @override
  ConsumerState<GoalTopUpModal> createState() => _GoalTopUpModalState();
}

class _GoalTopUpModalState extends ConsumerState<GoalTopUpModal> {
  final _amountController = TextEditingController();
  bool _recordTransaction = true;
  bool _isSaving = false;
  String? _errorText;

  static const List<int> _quickAmounts = [50000, 100000, 250000, 500000];

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = CurrencyFormatter.parseCleanInt(_amountController.text);
    if (amount <= 0) {
      setState(() => _errorText = 'Nominal setoran harus lebih dari Rp 0');
      return;
    }

    setState(() {
      _errorText = null;
      _isSaving = true;
    });

    try {
      await ref.read(savingGoalsProvider.notifier).topUpGoal(
            goalId: widget.goal.id,
            amount: amount,
            recordTransaction: _recordTransaction,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil menambah ${CurrencyFormatter.formatRupiah(amount)} ke "${widget.goal.title}"!',
            ),
            backgroundColor: NeoColors.successGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: NeoColors.surfaceSecondary(context),
            border: Border.all(color: borderCol, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.goal.title,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: textCol,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Terkumpul ${CurrencyFormatter.formatRupiah(widget.goal.achievedAmount)} dari ${CurrencyFormatter.formatRupiah(widget.goal.effectiveTargetAmount)}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: mutedCol,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        NeoInput(
          label: 'Nominal Setoran (Rp)',
          hintText: 'Contoh: 100000',
          controller: _amountController,
          keyboardType: TextInputType.number,
          errorText: _errorText,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _quickAmounts.map((nominal) {
            return InkWell(
              onTap: () {
                AudioService().playClickSound();
                setState(() {
                  _amountController.text = nominal.toString();
                  _errorText = null;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: NeoColors.primaryBlueLight,
                  border: Border.all(color: NeoColors.black, width: 2),
                  boxShadow: NeoColors.hardShadow(offset: 2),
                ),
                child: Text(
                  '+${CurrencyFormatter.formatNumber(nominal)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    color: NeoColors.black,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      'Potong dari Saldo Aktif',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: textCol,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Catat otomatis sebagai alokasi tabungan agar saldo dompet tetap akurat.',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                        color: mutedCol,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _recordTransaction,
                activeThumbColor: NeoColors.black,
                activeTrackColor: NeoColors.successGreenLight,
                onChanged: (val) {
                  AudioService().playClickSound();
                  setState(() => _recordTransaction = val);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        NeoButton(
          text: 'SETOR SEKARANG',
          variant: NeoButtonVariant.success,
          isLoading: _isSaving,
          icon: const Icon(Icons.savings, size: 18, color: NeoColors.black),
          onPressed: _submit,
        ),
      ],
    );
  }
}
