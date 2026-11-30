import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_input.dart';

/// Form tambah / ubah Target Menabung Bertujuan (Point 7)
class GoalFormModal extends StatefulWidget {
  final SavingGoalModel? existingGoal;
  final String userId;
  final Future<void> Function(SavingGoalModel goal) onSave;

  const GoalFormModal({
    super.key,
    this.existingGoal,
    required this.userId,
    required this.onSave,
  });

  @override
  State<GoalFormModal> createState() => _GoalFormModalState();
}

class _GoalFormModalState extends State<GoalFormModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _targetController;
  late final TextEditingController _currentController;

  late String _iconName;
  late String _colorHex;
  DateTime? _targetDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final g = widget.existingGoal;
    _titleController = TextEditingController(text: g?.title ?? '');
    _targetController = TextEditingController(
      text: g != null ? g.targetAmount.toString() : '',
    );
    _currentController = TextEditingController(
      text: g != null ? g.currentAmount.toString() : '0',
    );
    _iconName = g?.iconName ?? 'Wallet';
    _colorHex = g?.colorHex ?? CategoryIcons.availableColors.first;
    _targetDate = g?.targetDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _targetController.dispose();
    _currentController.dispose();
    super.dispose();
  }

  Future<void> _pickTargetDate() async {
    AudioService().playClickSound();
    final now = DateTime.now();
    final initial = _targetDate != null && _targetDate!.isAfter(now)
        ? _targetDate!
        : now.add(const Duration(days: 90));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 20, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _targetDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final title = _titleController.text.trim();
    final targetAmount = CurrencyFormatter.parseCleanInt(_targetController.text);
    final currentAmount = CurrencyFormatter.parseCleanInt(_currentController.text);

    setState(() => _isSaving = true);
    try {
      final now = DateTime.now();
      final existing = widget.existingGoal;
      final goal = SavingGoalModel(
        id: existing?.id ?? 'goal_${now.millisecondsSinceEpoch}',
        userId: existing?.userId ?? widget.userId,
        title: title,
        targetAmount: targetAmount,
        currentAmount: currentAmount < 0 ? 0 : currentAmount,
        targetDate: _targetDate,
        iconName: _iconName,
        colorHex: _colorHex,
        createdAt: existing?.createdAt ?? now,
        items: existing?.items ?? const [],
        folders: existing?.folders ?? const [],
      );
      await widget.onSave(goal);
      if (mounted) {
        Navigator.of(context).pop(true);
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
    final dateText = _targetDate == null
        ? 'Tidak ada tenggat'
        : DateFormat('dd MMM yyyy', 'id_ID').format(_targetDate!);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          NeoInput(
            label: 'Nama Folder Target / Wishlist',
            hintText: 'Contoh: Modifikasi Motor, Dana Darurat',
            controller: _titleController,
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Nama target wajib diisi';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          if (widget.existingGoal?.hasWishlistItems == true)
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
                    'TOTAL TARGET OTOMATIS',
                    style: TextStyle(
                      color: textCol,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${CurrencyFormatter.formatRupiah(widget.existingGoal!.effectiveTargetAmount)} (dari ${widget.existingGoal!.totalItemCount} item wishlist)',
                    style: TextStyle(
                      color: NeoColors.blueAccentText(context),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            )
          else
            NeoInput(
              label: 'Nominal Target Manual (Rp, Opsional jika pakai item)',
              hintText: 'Kosongkan atau isi 0 jika akan menambah daftar item',
              controller: _targetController,
              keyboardType: TextInputType.number,
              validator: (val) {
                final amount = CurrencyFormatter.parseCleanInt(val ?? '0');
                if (amount < 0) {
                  return 'Nominal tidak boleh negatif';
                }
                return null;
              },
            ),
          const SizedBox(height: 14),
          NeoInput(
            label: 'Saldo Terkumpul Saat Ini (Rp)',
            hintText: '0',
            controller: _currentController,
            keyboardType: TextInputType.number,
            validator: (val) {
              final amount = CurrencyFormatter.parseCleanInt(val ?? '0');
              if (amount < 0) {
                return 'Nominal tidak boleh negatif';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Text(
            'TENGGAT WAKTU (OPSIONAL)',
            style: TextStyle(
              color: textCol,
              fontWeight: FontWeight.w900,
              fontSize: 12,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _pickTargetDate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: NeoColors.surfaceSecondary(context),
                      border: Border.all(color: borderCol, width: 2),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.calendar_today, size: 16, color: textCol),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            dateText,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: _targetDate == null ? mutedCol : textCol,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_targetDate != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    AudioService().playClickSound();
                    setState(() => _targetDate = null);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: NeoColors.dangerRedLight,
                      border: Border.all(color: NeoColors.black, width: 2),
                    ),
                    child: const Icon(Icons.close, size: 18, color: NeoColors.black),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'IKON TARGET',
            style: TextStyle(
              color: textCol,
              fontWeight: FontWeight.w900,
              fontSize: 12,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: CategoryIcons.map.entries.take(12).map((entry) {
              final selected = _iconName == entry.key;
              return InkWell(
                onTap: () {
                  AudioService().playClickSound();
                  setState(() => _iconName = entry.key);
                },
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: selected
                        ? CategoryIcons.parseColor(_colorHex)
                        : NeoColors.surfaceSecondary(context),
                    border: Border.all(
                      color: selected ? NeoColors.black : borderCol,
                      width: selected ? 2.5 : 1.5,
                    ),
                    boxShadow: selected ? NeoColors.hardShadow(offset: 2) : const [],
                  ),
                  child: Icon(
                    entry.value,
                    size: 18,
                    color: selected ? NeoColors.white : textCol,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'WARNA AKSEN',
            style: TextStyle(
              color: textCol,
              fontWeight: FontWeight.w900,
              fontSize: 12,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: CategoryIcons.availableColors.take(10).map((hex) {
              final selected = _colorHex == hex;
              return InkWell(
                onTap: () {
                  AudioService().playClickSound();
                  setState(() => _colorHex = hex);
                },
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: CategoryIcons.parseColor(hex),
                    border: Border.all(
                      color: selected ? NeoColors.black : borderCol,
                      width: selected ? 3 : 1.5,
                    ),
                    boxShadow: selected ? NeoColors.hardShadow(offset: 2) : const [],
                  ),
                  child: selected
                      ? const Icon(Icons.check, size: 16, color: NeoColors.white)
                      : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          NeoButton(
            text: widget.existingGoal == null ? 'SIMPAN TARGET' : 'PERBARUI TARGET',
            variant: NeoButtonVariant.primary,
            isLoading: _isSaving,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
