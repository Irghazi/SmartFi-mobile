import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/recurring_transaction_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../transactions/providers/transaction_provider.dart';

class RecurringNotifier extends StateNotifier<List<RecurringTransactionModel>> {
  final Ref _ref;
  final String? _userId;
  bool _hasProcessedOnLaunch = false;

  RecurringNotifier(this._ref, this._userId) : super(const []) {
    if (_userId != null) {
      loadRules();
    }
  }

  String get _storageKey => 'smartfi_recurring_rules_${_userId ?? 'guest'}';

  Future<void> loadRules() async {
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
            .map((e) => RecurringTransactionModel.fromJson(e as Map<String, dynamic>))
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
        final cloudRaw = doc.data()?['recurringRules'];
        if (cloudRaw is List) {
          final cloudList = cloudRaw
              .whereType<Map>()
              .map((e) => RecurringTransactionModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (mounted) state = cloudList;
          await _saveLocal(cloudList);
        }
      } catch (_) {}
    }

    if (!_hasProcessedOnLaunch) {
      _hasProcessedOnLaunch = true;
      await processDueRules();
    }
  }

  Future<void> _saveLocal(List<RecurringTransactionModel> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(list.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _persist(List<RecurringTransactionModel> list) async {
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
              {'recurringRules': list.map((e) => e.toJson()).toList()},
              SetOptions(merge: true),
            )
            .timeout(const Duration(milliseconds: 900))
            .catchError((_) {}),
      );
    }
  }

  Future<void> addRule(RecurringTransactionModel rule) async {
    final updated = [rule, ...state];
    state = updated;
    await _persist(updated);
    await processDueRules();
  }

  Future<void> updateRule(RecurringTransactionModel rule) async {
    final updated = state.map((r) => r.id == rule.id ? rule : r).toList();
    state = updated;
    await _persist(updated);
  }

  Future<void> deleteRule(String ruleId) async {
    final updated = state.where((r) => r.id != ruleId).toList();
    state = updated;
    await _persist(updated);
  }

  Future<void> toggleActive(String ruleId) async {
    final updated = state
        .map((r) => r.id == ruleId ? r.copyWith(isActive: !r.isActive) : r)
        .toList();
    state = updated;
    await _persist(updated);
  }

  /// Mencatat 1 aturan jatuh tempo ke transaksi nyata (dipakai oleh Auto-Catat & tombol 1-Tap Catat)
  Future<void> recordRuleNow(
    RecurringTransactionModel rule, {
    DateTime? now,
    bool checkBalance = true,
  }) async {
    final refDate = now ?? DateTime.now();
    final txs = _ref.read(transactionsProvider).asData?.value ?? const <TransactionModel>[];

    if (checkBalance && rule.isExpense) {
      final currentBalance =
          txs.where((t) => t.isIncome).fold<int>(0, (s, t) => s + t.nominal) -
              txs.where((t) => t.isExpense).fold<int>(0, (s, t) => s + t.nominal);
      if (rule.nominal > currentBalance) {
        final safeBal = currentBalance < 0 ? 0 : currentBalance;
        throw Exception(
          'Saldo tidak mencukupi untuk mencatat "${rule.title}" (${CurrencyFormatter.formatRupiah(rule.nominal)}). Saldo tersedia: ${CurrencyFormatter.formatRupiah(safeBal)}.',
        );
      }
    }

    final tx = TransactionModel(
      id: 'tx_rec_${refDate.millisecondsSinceEpoch}_${rule.id}',
      userId: rule.userId,
      type: rule.type,
      nominal: rule.nominal,
      description: '${rule.title} (Rutin)',
      categoryId: rule.categoryId,
      categoryName: rule.categoryName,
      transactionDate: refDate,
      createdAt: refDate,
    );

    await _ref.read(transactionsProvider.notifier).addTransaction(tx);

    final periodKey = rule.currentPeriodKey(refDate);
    final updated = state
        .map((r) => r.id == rule.id ? r.copyWith(lastProcessedPeriod: periodKey) : r)
        .toList();
    state = updated;
    await _persist(updated);
  }

  /// Mengeksekusi aturan `autoCreate == true` yang sudah jatuh tempo
  /// dan memicu pengingat notifikasi untuk tagihan manual yang jatuh tempo.
  Future<int> processDueRules({DateTime? now}) async {
    final refDate = now ?? DateTime.now();
    var currentRules = List<RecurringTransactionModel>.from(state);
    int autoCreatedCount = 0;
    final manualDueTitles = <String>[];

    for (final rule in currentRules) {
      if (!rule.isDueNow(refDate)) continue;

      if (rule.autoCreate) {
        try {
          await recordRuleNow(rule, now: refDate, checkBalance: true);
          autoCreatedCount++;
        } catch (_) {
          // Jika saldo tidak mencukupi, biarkan tetap berstatus jatuh tempo agar muncul pengingat
          manualDueTitles.add(rule.title);
        }
      } else {
        manualDueTitles.add(rule.title);
      }
    }

    if (manualDueTitles.isNotEmpty) {
      final firstTitle = manualDueTitles.first;
      final extra = manualDueTitles.length > 1
          ? ' (+${manualDueTitles.length - 1} lainnya)'
          : '';
      unawaited(
        NotificationService().showDueBillReminder(
          title: 'Tagihan / Jadwal Rutin Jatuh Tempo!',
          body: '$firstTitle$extra sudah jatuh tempo. Ketuk untuk mencatat dengan 1 ketukan di SmartFi.',
          dedupKey:
              '${refDate.year}-${refDate.month}-${refDate.day}_${manualDueTitles.length}',
        ),
      );
    }

    return autoCreatedCount;
  }
}

final recurringProvider =
    StateNotifierProvider<RecurringNotifier, List<RecurringTransactionModel>>((ref) {
  final userId = ref.watch(authStateProvider.select((s) => s.asData?.value?.id));
  return RecurringNotifier(ref, userId);
});

/// Daftar transaksi rutin yang sedang jatuh tempo & menunggu pencatatan manual
final dueRecurringProvider = Provider<List<RecurringTransactionModel>>((ref) {
  final rules = ref.watch(recurringProvider);
  final now = DateTime.now();
  return rules.where((r) => r.isDueNow(now)).toList();
});
