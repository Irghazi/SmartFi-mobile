import 'package:flutter/material.dart';

import '../../../core/services/audio_service.dart';
import '../../../core/theme/neo_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../shared/widgets/neo_button.dart';
import '../../../shared/widgets/neo_input.dart';

/// Form tambah / ubah Item Wishlist (wajib Nama & Harga, opsional Qty & Catatan)
class WishlistItemModal extends StatefulWidget {
  final WishlistItemModel? existingItem;
  final String folderLabel;
  final Future<void> Function(WishlistItemModel item) onSave;

  const WishlistItemModal({
    super.key,
    this.existingItem,
    required this.folderLabel,
    required this.onSave,
  });

  @override
  State<WishlistItemModal> createState() => _WishlistItemModalState();
}

class _WishlistItemModalState extends State<WishlistItemModal> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _noteController;

  late int _quantity;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.existingItem;
    _nameController = TextEditingController(text: item?.name ?? '');
    _priceController = TextEditingController(
      text: item != null ? item.price.toString() : '',
    );
    _noteController = TextEditingController(text: item?.note ?? '');
    _quantity = item?.safeQuantity ?? 1;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int get _previewSubtotal {
    final price = CurrencyFormatter.parseCleanInt(_priceController.text);
    return (price < 0 ? 0 : price) * _quantity;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final name = _nameController.text.trim();
    final price = CurrencyFormatter.parseCleanInt(_priceController.text);
    final note = _noteController.text.trim();

    setState(() => _isSaving = true);
    try {
      final existing = widget.existingItem;
      final item = WishlistItemModel(
        id: existing?.id ?? 'item_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        price: price,
        quantity: _quantity,
        isPurchased: existing?.isPurchased ?? false,
        note: note,
      );
      await widget.onSave(item);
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

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: NeoColors.surfaceSecondary(context),
              border: Border.all(color: borderCol, width: 2),
            ),
            child: Row(
              children: [
                Icon(Icons.folder_outlined, size: 16, color: textCol),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Lokasi: ${widget.folderLabel}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: textCol,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NeoInput(
            label: 'Nama Item (Wajib)',
            hintText: 'Contoh: Knalpot Racing / Ban Pirelli',
            controller: _nameController,
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Nama item wajib diisi';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          NeoInput(
            label: 'Harga Satuan Rp (Wajib)',
            hintText: 'Contoh: 850000',
            controller: _priceController,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            validator: (val) {
              final price = CurrencyFormatter.parseCleanInt(val ?? '');
              if (price <= 0) {
                return 'Harga item harus lebih dari Rp 0';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'JUMLAH (QTY)',
                      style: TextStyle(
                        color: textCol,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Subtotal: ${CurrencyFormatter.formatRupiah(_previewSubtotal)}',
                      style: TextStyle(
                        color: NeoColors.blueAccentText(context),
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: NeoColors.surfaceSecondary(context),
                  border: Border.all(color: borderCol, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: _quantity > 1
                          ? () {
                              AudioService().playClickSound();
                              setState(() => _quantity--);
                            }
                          : null,
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.remove,
                          size: 18,
                          color: _quantity > 1 ? textCol : mutedCol,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '$_quantity',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: textCol,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        AudioService().playClickSound();
                        setState(() => _quantity++);
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        child: Icon(Icons.add, size: 18, color: textCol),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          NeoInput(
            label: 'Catatan / Toko (Opsional)',
            hintText: 'Contoh: Merek, ukuran, atau nama toko',
            controller: _noteController,
          ),
          const SizedBox(height: 18),
          NeoButton(
            text: widget.existingItem == null ? 'TAMBAH ITEM' : 'SIMPAN PERUBAHAN',
            variant: NeoButtonVariant.primary,
            isLoading: _isSaving,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
