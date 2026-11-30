import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../transactions/providers/transaction_provider.dart';

class SavingGoalsNotifier extends StateNotifier<List<SavingGoalModel>> {
  final Ref _ref;
  final String? _userId;

  SavingGoalsNotifier(this._ref, this._userId) : super(const []) {
    if (_userId != null) {
      loadGoals();
    }
  }

  String get _storageKey => 'smartfi_saving_goals_${_userId ?? 'guest'}';

  Future<void> loadGoals() async {
    final uid = _userId;
    if (uid == null) {
      if (mounted) state = const [];
      return;
    }

    // 1. Muat cepat dari cache lokal
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(raw);
        final list = decoded
            .map((e) => SavingGoalModel.fromJson(e as Map<String, dynamic>))
            .toList();
        if (mounted) state = list;
      }
    } catch (_) {}

    // 2. Sinkronkan dari dokumen `users/{uid}` di Cloud Firestore (jika aktif)
    if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser?.uid == uid) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get()
            .timeout(const Duration(seconds: 4));
        final cloudRaw = doc.data()?['savingGoals'];
        if (cloudRaw is List) {
          final cloudList = cloudRaw
              .whereType<Map>()
              .map((e) => SavingGoalModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (mounted) state = cloudList;
          await _saveLocal(cloudList);
        }
      } catch (_) {}
    }
  }

  Future<void> _saveLocal(List<SavingGoalModel> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(list.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _persist(List<SavingGoalModel> list) async {
    await _saveLocal(list);
    final uid = _userId;
    if (uid != null &&
        Firebase.apps.isNotEmpty &&
        FirebaseAuth.instance.currentUser?.uid == uid) {
      unawaited(
        FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .set(
              {'savingGoals': list.map((e) => e.toJson()).toList()},
              SetOptions(merge: true),
            )
            .timeout(const Duration(milliseconds: 900))
            .catchError((_) {}),
      );
    }
  }

  Future<void> addGoal(SavingGoalModel goal) async {
    final updated = [goal, ...state];
    state = updated;
    await _persist(updated);
  }

  Future<void> updateGoal(SavingGoalModel goal) async {
    final updated = state.map((g) => g.id == goal.id ? goal : g).toList();
    state = updated;
    await _persist(updated);
  }

  Future<void> deleteGoal(String goalId) async {
    final updated = state.where((g) => g.id != goalId).toList();
    state = updated;
    await _persist(updated);
  }

  /// Menambahkan setoran tabungan ke suatu target, dengan opsi mencatatnya
  /// sebagai transaksi alokasi tabungan sehingga saldo aktif tetap akurat.
  Future<void> topUpGoal({
    required String goalId,
    required int amount,
    bool recordTransaction = true,
  }) async {
    if (amount <= 0) {
      throw Exception('Nominal setoran harus lebih dari Rp 0.');
    }

    final targetIndex = state.indexWhere((g) => g.id == goalId);
    if (targetIndex == -1) return;
    final goal = state[targetIndex];

    if (recordTransaction) {
      final txs =
          _ref.read(transactionsProvider).asData?.value ?? const <TransactionModel>[];
      final currentBalance =
          txs.where((t) => t.isIncome).fold<int>(0, (s, t) => s + t.nominal) -
              txs.where((t) => t.isExpense).fold<int>(0, (s, t) => s + t.nominal);
      if (amount > currentBalance) {
        final safeBal = currentBalance < 0 ? 0 : currentBalance;
        throw Exception(
          'Saldo terkini (${CurrencyFormatter.formatRupiah(safeBal)}) tidak mencukupi untuk menyisihkan ${CurrencyFormatter.formatRupiah(amount)}.',
        );
      }

      final now = DateTime.now();
      final tx = TransactionModel(
        id: 'tx_goal_${now.millisecondsSinceEpoch}',
        userId: goal.userId,
        type: 'expense',
        nominal: amount,
        description: 'Setoran Target: ${goal.title}',
        categoryId: null,
        categoryName: 'Tabungan Target',
        transactionDate: now,
        createdAt: now,
      );
      await _ref.read(transactionsProvider.notifier).addTransaction(tx);
    }

    final updatedGoal = goal.copyWith(currentAmount: goal.currentAmount + amount);
    final updatedList = state.map((g) => g.id == goalId ? updatedGoal : g).toList();
    state = updatedList;
    await _persist(updatedList);
  }

  Future<void> _updateSingleGoal(
    String goalId,
    SavingGoalModel Function(SavingGoalModel goal) updater,
  ) async {
    if (!state.any((g) => g.id == goalId)) return;
    final updatedList =
        state.map((g) => g.id == goalId ? updater(g) : g).toList();
    state = updatedList;
    await _persist(updatedList);
  }

  Future<void> addSubFolder({
    required String goalId,
    required WishlistFolderModel folder,
  }) async {
    await _updateSingleGoal(
      goalId,
      (goal) => goal.copyWith(folders: [...goal.folders, folder]),
    );
  }

  Future<void> renameSubFolder({
    required String goalId,
    required String folderId,
    required String newName,
  }) async {
    final cleanName = newName.trim();
    if (cleanName.isEmpty) return;
    await _updateSingleGoal(
      goalId,
      (goal) => goal.copyWith(
        folders: goal.folders
            .map((f) => f.id == folderId ? f.copyWith(name: cleanName) : f)
            .toList(),
      ),
    );
  }

  Future<void> deleteSubFolder({
    required String goalId,
    required String folderId,
  }) async {
    await _updateSingleGoal(
      goalId,
      (goal) => goal.copyWith(
        folders: goal.folders.where((f) => f.id != folderId).toList(),
      ),
    );
  }

  Future<void> addWishlistItem({
    required String goalId,
    String? folderId,
    required WishlistItemModel item,
  }) async {
    await _updateSingleGoal(goalId, (goal) {
      if (folderId == null) {
        return goal.copyWith(items: [...goal.items, item]);
      }
      return goal.copyWith(
        folders: goal.folders
            .map((f) => f.id == folderId
                ? f.copyWith(items: [...f.items, item])
                : f)
            .toList(),
      );
    });
  }

  Future<void> updateWishlistItem({
    required String goalId,
    String? folderId,
    required WishlistItemModel item,
  }) async {
    await _updateSingleGoal(goalId, (goal) {
      if (folderId == null) {
        return goal.copyWith(
          items: goal.items.map((i) => i.id == item.id ? item : i).toList(),
        );
      }
      return goal.copyWith(
        folders: goal.folders
            .map((f) => f.id == folderId
                ? f.copyWith(
                    items: f.items
                        .map((i) => i.id == item.id ? item : i)
                        .toList(),
                  )
                : f)
            .toList(),
      );
    });
  }

  Future<void> deleteWishlistItem({
    required String goalId,
    String? folderId,
    required String itemId,
  }) async {
    await _updateSingleGoal(goalId, (goal) {
      if (folderId == null) {
        return goal.copyWith(
          items: goal.items.where((i) => i.id != itemId).toList(),
        );
      }
      return goal.copyWith(
        folders: goal.folders
            .map((f) => f.id == folderId
                ? f.copyWith(
                    items: f.items.where((i) => i.id != itemId).toList(),
                  )
                : f)
            .toList(),
      );
    });
  }

  /// Mengubah status item wishlist menjadi Sudah Dibeli / Belum Dibeli.
  /// Jika [deductFromGoalBalance] true saat menandai terbeli, dana tabungan
  /// pada folder akan dikurangi sesuai subtotal item.
  Future<void> toggleItemPurchased({
    required String goalId,
    String? folderId,
    required String itemId,
    bool deductFromGoalBalance = false,
  }) async {
    final targetIndex = state.indexWhere((g) => g.id == goalId);
    if (targetIndex == -1) return;
    final goal = state[targetIndex];

    WishlistItemModel? targetItem;
    if (folderId == null) {
      for (final item in goal.items) {
        if (item.id == itemId) {
          targetItem = item;
          break;
        }
      }
    } else {
      for (final folder in goal.folders) {
        if (folder.id == folderId) {
          for (final item in folder.items) {
            if (item.id == itemId) {
              targetItem = item;
              break;
            }
          }
          break;
        }
      }
    }
    if (targetItem == null) return;

    final nextPurchased = !targetItem.isPurchased;
    var nextCurrentAmount = goal.currentAmount;

    if (nextPurchased && deductFromGoalBalance) {
      if (goal.currentAmount < targetItem.subtotal) {
        throw Exception(
          'Dana tabungan folder (${CurrencyFormatter.formatRupiah(goal.currentAmount)}) belum mencukupi untuk membeli "${targetItem.name}" (${CurrencyFormatter.formatRupiah(targetItem.subtotal)}).',
        );
      }
      nextCurrentAmount = goal.currentAmount - targetItem.subtotal;
    }

    await _updateSingleGoal(goalId, (g) {
      if (folderId == null) {
        return g.copyWith(
          currentAmount: nextCurrentAmount,
          items: g.items
              .map((i) => i.id == itemId
                  ? i.copyWith(isPurchased: nextPurchased)
                  : i)
              .toList(),
        );
      }
      return g.copyWith(
        currentAmount: nextCurrentAmount,
        folders: g.folders
            .map((f) => f.id == folderId
                ? f.copyWith(
                    items: f.items
                        .map((i) => i.id == itemId
                            ? i.copyWith(isPurchased: nextPurchased)
                            : i)
                        .toList(),
                  )
                : f)
            .toList(),
      );
    });
  }
}

final savingGoalsProvider =
    StateNotifierProvider<SavingGoalsNotifier, List<SavingGoalModel>>((ref) {
  final userId = ref.watch(authStateProvider.select((s) => s.asData?.value?.id));
  return SavingGoalsNotifier(ref, userId);
});
