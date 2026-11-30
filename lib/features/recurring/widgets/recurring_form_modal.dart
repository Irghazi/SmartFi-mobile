import 'package:flutter/material.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/recurring_transaction_model.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_input.dart';
import '../../../shared/widgets/neo_modal.dart';

class RecurringFormModal {
  RecurringFormModal._();

  static Future<void> show({
    required BuildContext context,
    required String userId,
    required List<CategoryModel> categories,
    RecurringTransactionModel? editingRule,
    required Future<void> Function(RecurringTransactionModel rule) onSave,
  }) {
    return NeoModal.show(
      context: context,
      title: editingRule == null ? 'Tambah Transaksi Rutin' : 'Ubah Transaksi Rutin',
      child: _RecurringFormContent(
        userId: userId,
        categories: categories,
        editingRule: editingRule,
        onSave: onSave,
      ),
    );
  }
}

class _RecurringFormContent extends StatefulWidget {
  final String userId;
  final List<CategoryModel> categories;
  final RecurringTransactionModel? editingRule;
  final Future<void> Function(RecurringTransactionModel rule) onSave;

  const _RecurringFormContent({
    required this.userId,
    required this.categories,
    this.editingRule,
    required this.onSave,
  });

  @override
  State<_RecurringFormContent> createState() => _RecurringFormContentState();
}

class _RecurringFormContentState extends State<_RecurringFormContent> {
  late TextEditingController _titleController;
  late TextEditingController _nominalController;
  late String _type;
  late String _categoryName;
  late String _frequency; // 'monthly' | 'weekly'
  late int _dayOfMonth;
  late int _dayOfWeek;
  late bool _autoCreate;
  bool _isSaving = false;
  String? _errorMsg;

  String _resolveCategory(String type, String current) {
    final avail = widget.categories
        .where((c) => c.type == type)
        .map((c) => c.name)
        .toList();
    if (avail.contains(current)) return current;
    if (avail.isNotEmpty) return avail.first;
    return type == 'income' ? 'Gaji' : 'Makanan';
  }

  @override
  void initState() {
    super.initState();
    final r = widget.editingRule;
    _titleController = TextEditingController(text: r?.title ?? '');
    _nominalController = TextEditingController(
      text: r != null && r.nominal > 0 ? CurrencyFormatter.formatNumber(r.nominal) : '',
    );
    _type = r?.type ?? 'expense';
    _categoryName = _resolveCategory(_type, r?.categoryName ?? 'Makanan');
    _frequency = r?.frequency ?? 'monthly';
    _dayOfMonth = r?.dayOfMonth ?? DateTime.now().day;
    _dayOfWeek = r?.dayOfWeek ?? DateTime.now().weekday;
    _autoCreate = r?.autoCreate ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _nominalController.dispose();
    super.dispose();
  }

  void _onNominalChanged(String val) {
    if (_errorMsg != null) setState(() => _errorMsg = null);
    final clean = val.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) {
      _nominalController.value = const TextEditingValue(text: '');
      return;
    }
    final parsed = int.tryParse(clean) ?? 0;
    final formatted = CurrencyFormatter.formatNumber(parsed);
    _nominalController.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final cleanNom = _nominalController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final nominal = int.tryParse(cleanNom) ?? 0;

    if (title.isEmpty) {
      setState(() => _errorMsg = 'Nama transaksi rutin wajib diisi.');
      return;
    }
    if (nominal <= 0) {
      setState(() => _errorMsg = 'Nominal harus lebih dari Rp 0.');
      return;
    }

    setState(() {
      _errorMsg = null;
      _isSaving = true;
    });

    try {
      final matchingCats = (widget.categories.isNotEmpty
              ? widget.categories
              : CategoryModel.defaultCategories)
          .where((c) => c.type == _type && c.name == _categoryName)
          .toList();

      final rule = RecurringTransactionModel(
        id: widget.editingRule?.id ?? 'rec_${DateTime.now().millisecondsSinceEpoch}',
        userId: widget.userId,
        title: title,
        type: _type,
        nominal: nominal,
        categoryId: matchingCats.isNotEmpty ? matchingCats.first.id : null,
        categoryName: _categoryName,
        frequency: _frequency,
        dayOfMonth: _dayOfMonth,
        dayOfWeek: _dayOfWeek,
        autoCreate: _autoCreate,
        isActive: widget.editingRule?.isActive ?? true,
        lastProcessedPeriod: widget.editingRule?.lastProcessedPeriod,
        createdAt: widget.editingRule?.createdAt ?? DateTime.now(),
      );

      await widget.onSave(rule);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString().replaceFirst('Exception: ', '');
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableCategories = widget.categories
        .where((c) => c.type == _type)
        .map((c) => c.name)
        .toList();
    if (!availableCategories.contains(_categoryName)) {
      availableCategories.insert(0, _categoryName);
    }

    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final surfaceCol = NeoColors.surface(context);
    final borderCol = NeoColors.border(context);
    final secondaryCol = NeoColors.surfaceSecondary(context);

    const weekDays = [
      (1, 'Senin'),
      (2, 'Selasa'),
      (3, 'Rabu'),
      (4, 'Kamis'),
      (5, 'Jumat'),
      (6, 'Sabtu'),
      (7, 'Minggu'),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NeoInput(
          label: 'Nama Jadwal / Tagihan',
          controller: _titleController,
          hintText: 'Contoh: Gaji Bulanan / Bayar Wi-Fi',
        ),
        const SizedBox(height: 14),

        Text(
          'TIPE TRANSAKSI',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: textCol),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () {
                  AudioService().playClickSound();
                  setState(() {
                    _type = 'expense';
                    _categoryName = _resolveCategory('expense', _categoryName);
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _type == 'expense' ? NeoColors.dangerRed : surfaceCol,
                    border: Border.all(
                      color: _type == 'expense' ? NeoColors.black : borderCol,
                      width: 2,
                    ),
                    boxShadow: _type == 'expense' ? NeoColors.hardShadow(offset: 2) : [],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'PENGELUARAN',
                    style: TextStyle(
                      color: _type == 'expense' ? NeoColors.textLight : textCol,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  AudioService().playClickSound();
                  setState(() {
                    _type = 'income';
                    _categoryName = _resolveCategory('income', _categoryName);
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _type == 'income' ? NeoColors.successGreen : surfaceCol,
                    border: Border.all(
                      color: _type == 'income' ? NeoColors.black : borderCol,
                      width: 2,
                    ),
                    boxShadow: _type == 'income' ? NeoColors.hardShadow(offset: 2) : [],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'PEMASUKAN',
                    style: TextStyle(
                      color: _type == 'income' ? NeoColors.textLight : textCol,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Text(
          'KATEGORI',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: textCol),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: surfaceCol,
            border: Border.all(color: borderCol, width: 2),
            boxShadow: NeoColors.hardShadow(offset: 2),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              dropdownColor: surfaceCol,
              value: _categoryName,
              items: availableCategories
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Text(c,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: textCol)),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _categoryName = val);
              },
            ),
          ),
        ),
        const SizedBox(height: 14),

        NeoInput(
          label: 'Nominal (Rp)',
          controller: _nominalController,
          hintText: '150.000',
          keyboardType: TextInputType.number,
          errorText: _errorMsg,
          onChanged: _onNominalChanged,
        ),
        const SizedBox(height: 14),

        Text(
          'FREKUENSI JADWAL',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: textCol),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () {
                  AudioService().playClickSound();
                  setState(() => _frequency = 'monthly');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _frequency == 'monthly'
                        ? NeoColors.yellowAccent
                        : surfaceCol,
                    border: Border.all(
                      color: _frequency == 'monthly' ? NeoColors.black : borderCol,
                      width: 2,
                    ),
                    boxShadow: _frequency == 'monthly'
                        ? NeoColors.hardShadow(offset: 2)
                        : [],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'BULANAN',
                    style: TextStyle(
                      color: _frequency == 'monthly' ? NeoColors.textDark : textCol,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  AudioService().playClickSound();
                  setState(() => _frequency = 'weekly');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _frequency == 'weekly'
                        ? NeoColors.yellowAccent
                        : surfaceCol,
                    border: Border.all(
                      color: _frequency == 'weekly' ? NeoColors.black : borderCol,
                      width: 2,
                    ),
                    boxShadow: _frequency == 'weekly'
                        ? NeoColors.hardShadow(offset: 2)
                        : [],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'MINGGUAN',
                    style: TextStyle(
                      color: _frequency == 'weekly' ? NeoColors.textDark : textCol,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (_frequency == 'monthly') ...[
          Text(
            'TANGGAL JATUH TEMPO (1–31)',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: textCol),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: surfaceCol,
              border: Border.all(color: borderCol, width: 2),
              boxShadow: NeoColors.hardShadow(offset: 2),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                dropdownColor: surfaceCol,
                value: _dayOfMonth,
                items: List.generate(31, (i) => i + 1)
                    .map((d) => DropdownMenuItem(
                          value: d,
                          child: Text('Tanggal $d setiap bulan',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: textCol)),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _dayOfMonth = val);
                },
              ),
            ),
          ),
        ] else ...[
          Text(
            'HARI JATUH TEMPO',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: textCol),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: surfaceCol,
              border: Border.all(color: borderCol, width: 2),
              boxShadow: NeoColors.hardShadow(offset: 2),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                dropdownColor: surfaceCol,
                value: _dayOfWeek,
                items: weekDays
                    .map((entry) => DropdownMenuItem(
                          value: entry.$1,
                          child: Text('Setiap hari ${entry.$2}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: textCol)),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _dayOfWeek = val);
                },
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: secondaryCol,
            border: Border.all(color: borderCol, width: 2),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CATAT OTOMATIS SAAT JATUH TEMPO',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: textCol,
                      ),
                    ),
                    Text(
                      'Jika mati, muncul pengingat 1-ketuk untuk konfirmasi',
                      style: TextStyle(fontSize: 10, color: mutedCol),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _autoCreate,
                activeTrackColor: NeoColors.successGreenLight,
                activeThumbColor: NeoColors.successGreen,
                onChanged: (val) {
                  AudioService().playClickSound();
                  setState(() => _autoCreate = val);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        NeoButton(
          text: widget.editingRule == null ? 'Simpan Jadwal' : 'Perbarui Jadwal',
          isLoading: _isSaving,
          onPressed: _submit,
        ),
      ],
    );
  }
}
