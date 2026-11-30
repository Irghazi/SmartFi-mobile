import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../../../shared/widgets/neo_input.dart';
import '../../../shared/widgets/neo_modal.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/saving_goals_provider.dart';
import '../widgets/goal_form_modal.dart';
import '../widgets/goal_topup_modal.dart';
import '../widgets/wishlist_item_modal.dart';

/// Halaman Explorer Detail Folder & Item untuk Wishlist Saving
class GoalDetailScreen extends ConsumerStatefulWidget {
  final String goalId;

  const GoalDetailScreen({
    super.key,
    required this.goalId,
  });

  @override
  ConsumerState<GoalDetailScreen> createState() => _GoalDetailScreenState();
}

class _GoalDetailScreenState extends ConsumerState<GoalDetailScreen> {
  final Set<String> _collapsedFolders = {};

  Future<void> _openTopUpModal(SavingGoalModel goal) async {
    await NeoModal.show(
      context: context,
      title: 'Setor Target Tabungan',
      blurBackground: true,
      child: GoalTopUpModal(goal: goal),
    );
  }

  Future<void> _openEditGoalModal(SavingGoalModel goal, String userId) async {
    await NeoModal.show(
      context: context,
      title: 'Edit Folder Target',
      blurBackground: true,
      child: GoalFormModal(
        existingGoal: goal,
        userId: userId,
        onSave: (updated) =>
            ref.read(savingGoalsProvider.notifier).updateGoal(updated),
      ),
    );
  }

  Future<void> _openSubFolderNameModal(
    SavingGoalModel goal, {
    WishlistFolderModel? existing,
  }) async {
    final controller = TextEditingController(text: existing?.name ?? '');
    String? errorMsg;

    final savedName = await NeoModal.show<String>(
      context: context,
      title: existing == null ? 'Buat Sub-Folder' : 'Ubah Nama Sub-Folder',
      blurBackground: true,
      child: StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              NeoInput(
                label: 'Nama Sub-Folder',
                hintText: 'Contoh: Kaki-kaki, Mesin, Body & Lampu',
                controller: controller,
                errorText: errorMsg,
              ),
              const SizedBox(height: 16),
              NeoButton(
                text: existing == null ? 'BUAT SUB-FOLDER' : 'SIMPAN NAMA',
                variant: NeoButtonVariant.primary,
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.isEmpty) {
                    setModalState(() => errorMsg = 'Nama sub-folder wajib diisi');
                    return;
                  }
                  Navigator.of(modalCtx).pop(text);
                },
              ),
            ],
          );
        },
      ),
    );

    controller.dispose();
    if (savedName == null) return;

    final notifier = ref.read(savingGoalsProvider.notifier);
    if (existing == null) {
      await notifier.addSubFolder(
        goalId: goal.id,
        folder: WishlistFolderModel(
          id: 'folder_${DateTime.now().microsecondsSinceEpoch}',
          name: savedName,
        ),
      );
    } else {
      await notifier.renameSubFolder(
        goalId: goal.id,
        folderId: existing.id,
        newName: savedName,
      );
    }
  }

  Future<void> _confirmDeleteSubFolder(
    SavingGoalModel goal,
    WishlistFolderModel folder,
  ) async {
    final confirmed = await NeoModal.show<bool>(
      context: context,
      title: 'Hapus Sub-Folder?',
      blurBackground: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Hapus sub-folder "${folder.name}" beserta ${folder.items.length} item di dalamnya?',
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
      await ref
          .read(savingGoalsProvider.notifier)
          .deleteSubFolder(goalId: goal.id, folderId: folder.id);
    }
  }

  Future<void> _openItemModal(
    SavingGoalModel goal, {
    String? folderId,
    required String folderLabel,
    WishlistItemModel? existingItem,
  }) async {
    await NeoModal.show(
      context: context,
      title: existingItem == null ? 'Tambah Item Wishlist' : 'Edit Item Wishlist',
      blurBackground: true,
      child: WishlistItemModal(
        existingItem: existingItem,
        folderLabel: folderLabel,
        onSave: (item) async {
          final notifier = ref.read(savingGoalsProvider.notifier);
          if (existingItem == null) {
            await notifier.addWishlistItem(
              goalId: goal.id,
              folderId: folderId,
              item: item,
            );
          } else {
            await notifier.updateWishlistItem(
              goalId: goal.id,
              folderId: folderId,
              item: item,
            );
          }
        },
      ),
    );
  }

  Future<void> _handleToggleItem(
    SavingGoalModel goal, {
    String? folderId,
    required WishlistItemModel item,
  }) async {
    AudioService().playClickSound();
    final notifier = ref.read(savingGoalsProvider.notifier);

    if (item.isPurchased) {
      await notifier.toggleItemPurchased(
        goalId: goal.id,
        folderId: folderId,
        itemId: item.id,
      );
      return;
    }

    final canUseGoalCash = goal.currentAmount >= item.subtotal;
    final choice = await NeoModal.show<String>(
      context: context,
      title: 'Tandai Item Terbeli',
      blurBackground: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${item.name} (${CurrencyFormatter.formatRupiah(item.subtotal)})',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            'Dana tabungan tersedia di folder ini: ${CurrencyFormatter.formatRupiah(goal.currentAmount)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: NeoColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 16),
          if (canUseGoalCash) ...[
            NeoButton(
              text: 'PAKAI DANA FOLDER',
              variant: NeoButtonVariant.success,
              icon: const Icon(Icons.savings, size: 18, color: NeoColors.black),
              onPressed: () => Navigator.of(context).pop('deduct'),
            ),
            const SizedBox(height: 6),
            Text(
              'Memotong dana tabungan folder sebesar harga item (tidak memotong ulang saldo dompet).',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 11,
                color: NeoColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 12),
          ],
          NeoButton(
            text: 'TANDAI TERBELI SAJA',
            variant: canUseGoalCash
                ? NeoButtonVariant.outline
                : NeoButtonVariant.primary,
            onPressed: () => Navigator.of(context).pop('mark_only'),
          ),
        ],
      ),
    );

    if (choice == null) return;
    try {
      await notifier.toggleItemPurchased(
        goalId: goal.id,
        folderId: folderId,
        itemId: item.id,
        deductFromGoalBalance: choice == 'deduct',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: NeoColors.dangerRed,
          ),
        );
      }
    }
  }

  Widget _buildItemTile(
    SavingGoalModel goal, {
    String? folderId,
    required String folderLabel,
    required WishlistItemModel item,
  }) {
    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);
    final isReadyToBuy =
        !item.isPurchased && goal.currentAmount >= item.subtotal;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: item.isPurchased
            ? NeoColors.successGreenLight.withValues(alpha: 0.25)
            : NeoColors.surfaceSecondary(context),
        border: Border.all(
          color: item.isPurchased ? NeoColors.successGreen : borderCol,
          width: 2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _handleToggleItem(
              goal,
              folderId: folderId,
              item: item,
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 2, right: 8),
              child: Icon(
                item.isPurchased
                    ? Icons.check_box
                    : Icons.check_box_outline_blank,
                size: 22,
                color: item.isPurchased ? NeoColors.successGreen : textCol,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: textCol,
                        decoration: item.isPurchased
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (item.safeQuantity > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: NeoColors.primaryBlueLight,
                          border: Border.all(color: NeoColors.black, width: 1.5),
                        ),
                        child: Text(
                          'x${item.safeQuantity}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                            color: NeoColors.black,
                          ),
                        ),
                      ),
                    if (isReadyToBuy)
                      const NeoBadge(
                        text: 'SIAP DIBELI',
                        backgroundColor: NeoColors.yellowAccent,
                        fontSize: 9,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  item.safeQuantity > 1
                      ? '${CurrencyFormatter.formatRupiah(item.safePrice)} × ${item.safeQuantity} = ${CurrencyFormatter.formatRupiah(item.subtotal)}'
                      : CurrencyFormatter.formatRupiah(item.subtotal),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: item.isPurchased
                        ? NeoColors.incomeText(context)
                        : NeoColors.blueAccentText(context),
                  ),
                ),
                if (item.note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.note,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      color: mutedCol,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            children: [
              InkWell(
                onTap: () => _openItemModal(
                  goal,
                  folderId: folderId,
                  folderLabel: folderLabel,
                  existingItem: item,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.edit, size: 17, color: textCol),
                ),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: () {
                  AudioService().playClickSound();
                  ref.read(savingGoalsProvider.notifier).deleteWishlistItem(
                        goalId: goal.id,
                        folderId: folderId,
                        itemId: item.id,
                      );
                },
                child: Icon(
                  Icons.delete_outline,
                  size: 17,
                  color: NeoColors.expenseText(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(authStateProvider).valueOrNull?.id ?? 'guest';
    final goals = ref.watch(savingGoalsProvider);
    SavingGoalModel? goal;
    for (final g in goals) {
      if (g.id == widget.goalId) {
        goal = g;
        break;
      }
    }

    final textCol = NeoColors.text(context);
    final mutedCol = NeoColors.mutedText(context);
    final borderCol = NeoColors.border(context);

    if (goal == null) {
      return Scaffold(
        appBar: const NeoAppBar(title: 'Detail Wishlist', showWishlistShortcut: false),
        body: BlueprintBackground(
          child: Center(
            child: NeoCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Folder wishlist tidak ditemukan.',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: textCol,
                    ),
                  ),
                  const SizedBox(height: 12),
                  NeoButton(
                    text: 'KEMBALI',
                    isFullWidth: false,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final accent = CategoryIcons.parseColor(goal.colorHex);
    final monthlyHint = goal.recommendedMonthlyDeposit();

    return Scaffold(
      appBar: NeoAppBar(
        title: goal.title,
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
            // Kartu Ringkasan Proyek Wishlist
            NeoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accent,
                          border: Border.all(color: NeoColors.black, width: 2),
                          boxShadow: NeoColors.hardShadow(offset: 2),
                        ),
                        child: Icon(
                          CategoryIcons.getIcon(goal.iconName),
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
                                      fontSize: 16,
                                      color: textCol,
                                    ),
                                  ),
                                ),
                                NeoBadge(
                                  text: goal.isCompleted
                                      ? 'TERCAPAI'
                                      : '${goal.progressPercent}%',
                                  backgroundColor: goal.isCompleted
                                      ? NeoColors.successGreenLight
                                      : NeoColors.primaryBlueLight,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              goal.hasWishlistItems
                                  ? '${goal.folders.length} sub-folder • ${goal.purchasedItemCount}/${goal.totalItemCount} item selesai'
                                  : 'Target tabungan umum (belum ada rincian item)',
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
                    height: 16,
                    decoration: BoxDecoration(
                      color: NeoColors.surfaceSecondary(context),
                      border: Border.all(color: borderCol, width: 2),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: goal.progress,
                      child: Container(
                        color: goal.isCompleted ? NeoColors.successGreen : accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: NeoColors.surfaceSecondary(context),
                      border: Border.all(color: borderCol, width: 2),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _MetricBlock(
                                label: goal.hasWishlistItems
                                    ? 'TOTAL SEMUA ITEM'
                                    : 'TOTAL TARGET',
                                value: CurrencyFormatter.formatRupiah(
                                  goal.effectiveTargetAmount,
                                ),
                                valueColor: textCol,
                              ),
                            ),
                            Expanded(
                              child: _MetricBlock(
                                label: 'DANA FOLDER',
                                value: CurrencyFormatter.formatRupiah(
                                  goal.currentAmount,
                                ),
                                valueColor: NeoColors.incomeText(context),
                                alignEnd: true,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricBlock(
                                label: 'SUDAH TERBELI',
                                value: CurrencyFormatter.formatRupiah(
                                  goal.purchasedAmount,
                                ),
                                valueColor: NeoColors.blueAccentText(context),
                              ),
                            ),
                            Expanded(
                              child: _MetricBlock(
                                label: 'SISA KEBUTUHAN',
                                value: CurrencyFormatter.formatRupiah(
                                  goal.remainingAmount,
                                ),
                                valueColor: NeoColors.expenseText(context),
                                alignEnd: true,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (goal.targetDate != null || monthlyHint != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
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
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: NeoButton(
                          text: 'SETOR DANA',
                          variant: NeoButtonVariant.success,
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 12,
                          ),
                          icon: const Icon(
                            Icons.add_card,
                            size: 16,
                            color: NeoColors.black,
                          ),
                          onPressed: () => _openTopUpModal(goal!),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _openEditGoalModal(goal!, userId),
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
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Tombol Aksi Tambah Sub-Folder & Tambah Item Langsung
            Row(
              children: [
                Expanded(
                  child: NeoButton(
                    text: 'SUB-FOLDER',
                    variant: NeoButtonVariant.warning,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 10,
                    ),
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 17,
                      color: NeoColors.black,
                    ),
                    onPressed: () => _openSubFolderNameModal(goal!),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: NeoButton(
                    text: 'TAMBAH ITEM',
                    variant: NeoButtonVariant.primary,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 10,
                    ),
                    icon: const Icon(
                      Icons.note_add_outlined,
                      size: 17,
                      color: NeoColors.white,
                    ),
                    onPressed: () => _openItemModal(
                      goal!,
                      folderLabel: goal.title,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Daftar Sub-Folder (Accordion)
            ...goal.folders.map((folder) {
              final isExpanded = !_collapsedFolders.contains(folder.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: NeoCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: () {
                          AudioService().playClickSound();
                          setState(() {
                            if (isExpanded) {
                              _collapsedFolders.add(folder.id);
                            } else {
                              _collapsedFolders.remove(folder.id);
                            }
                          });
                        },
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: NeoColors.yellowAccent,
                                border: Border.all(
                                  color: NeoColors.black,
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                isExpanded ? Icons.folder_open : Icons.folder,
                                size: 19,
                                color: NeoColors.black,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    folder.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      color: textCol,
                                    ),
                                  ),
                                  Text(
                                    '${folder.purchasedCount}/${folder.items.length} item • Subtotal ${CurrencyFormatter.formatRupiah(folder.totalAmount)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                      color: mutedCol,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              color: textCol,
                            ),
                          ],
                        ),
                      ),
                      if (isExpanded) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: NeoButton(
                                text: '+ ITEM KE FOLDER INI',
                                variant: NeoButtonVariant.secondary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                  horizontal: 10,
                                ),
                                onPressed: () => _openItemModal(
                                  goal!,
                                  folderId: folder.id,
                                  folderLabel: '${goal.title} / ${folder.name}',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _openSubFolderNameModal(
                                goal!,
                                existing: folder,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: NeoColors.surfaceSecondary(context),
                                  border: Border.all(
                                    color: borderCol,
                                    width: 2,
                                  ),
                                ),
                                child: Icon(
                                  Icons.drive_file_rename_outline,
                                  size: 16,
                                  color: textCol,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () => _confirmDeleteSubFolder(
                                goal!,
                                folder,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: NeoColors.dangerRedLight,
                                  border: Border.all(
                                    color: NeoColors.black,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: NeoColors.black,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (folder.items.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              'Belum ada item di sub-folder ini.',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                color: mutedCol,
                              ),
                            ),
                          )
                        else
                          ...folder.items.map(
                            (item) => _buildItemTile(
                              goal!,
                              folderId: folder.id,
                              folderLabel: '${goal.title} / ${folder.name}',
                              item: item,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              );
            }),

            // Daftar Item Langsung di Folder Utama
            if (goal.items.isNotEmpty)
              NeoCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 18, color: textCol),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ITEM UTAMA (${goal.items.length})',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              color: textCol,
                            ),
                          ),
                        ),
                        Text(
                          CurrencyFormatter.formatRupiah(
                            goal.items.fold<int>(0, (s, i) => s + i.subtotal),
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            color: NeoColors.blueAccentText(context),
                          ),
                        ),
                      ],
                    ),
                    ...goal.items.map(
                      (item) => _buildItemTile(
                        goal!,
                        folderId: null,
                        folderLabel: goal.title,
                        item: item,
                      ),
                    ),
                  ],
                ),
              ),

            if (!goal.hasWishlistItems && !goal.hasFolders)
              NeoCard(
                child: Column(
                  children: [
                    Icon(Icons.folder_copy_outlined, size: 38, color: mutedCol),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada sub-folder atau item wishlist.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: textCol,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tambahkan sub-folder (mis. Kaki-kaki, Mesin) atau item beserta harganya untuk menghitung total biaya proyek secara otomatis.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: mutedCol,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricBlock extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final bool alignEnd;

  const _MetricBlock({
    required this.label,
    required this.value,
    required this.valueColor,
    this.alignEnd = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 9.5,
            color: NeoColors.mutedText(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 13,
            color: valueColor,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
