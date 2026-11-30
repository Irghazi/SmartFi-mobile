import 'package:cloud_firestore/cloud_firestore.dart';

/// Model transaksi rutin & tagihan terjadwal (Point 5)
class RecurringTransactionModel {
  final String id;
  final String userId;
  final String title;
  final String type; // 'income' | 'expense'
  final int nominal;
  final String? categoryId;
  final String categoryName;
  final String frequency; // 'monthly' | 'weekly'
  final int dayOfMonth; // 1..31 (jika monthly)
  final int dayOfWeek; // 1..7 (DateTime.monday..sunday jika weekly)
  final bool autoCreate;
  final bool isActive;
  final String? lastProcessedPeriod; // 'yyyy-MM' atau 'yyyy-MM-dd'
  final DateTime createdAt;

  const RecurringTransactionModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.type,
    required this.nominal,
    this.categoryId,
    required this.categoryName,
    this.frequency = 'monthly',
    this.dayOfMonth = 1,
    this.dayOfWeek = 1,
    this.autoCreate = false,
    this.isActive = true,
    this.lastProcessedPeriod,
    required this.createdAt,
  });

  bool get isIncome => type == 'income';
  bool get isExpense => type == 'expense';
  bool get isMonthly => frequency == 'monthly';
  bool get isWeekly => frequency == 'weekly';

  /// Kode periode aktif saat ini untuk mencegah duplikasi eksekusi
  String currentPeriodKey(DateTime now) {
    if (isWeekly) {
      final monday = now.subtract(Duration(days: now.weekday - 1));
      final mm = monday.month.toString().padLeft(2, '0');
      final dd = monday.day.toString().padLeft(2, '0');
      return 'w_${monday.year}-$mm-$dd';
    }
    final mm = now.month.toString().padLeft(2, '0');
    return 'm_${now.year}-$mm';
  }

  /// Tanggal jatuh tempo untuk siklus saat ini
  DateTime currentCycleDueDate(DateTime now) {
    if (isWeekly) {
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      return monday.add(Duration(days: (dayOfWeek - 1).clamp(0, 6)));
    }
    final lastDayOfMonth = DateTime(now.year, now.month + 1, 0).day;
    final clampedDay = dayOfMonth.clamp(1, lastDayOfMonth);
    return DateTime(now.year, now.month, clampedDay);
  }

  /// Apakah transaksi rutin ini sudah jatuh tempo di siklus berjalan & belum diproses
  bool isDueNow(DateTime now) {
    if (!isActive) return false;
    final periodKey = currentPeriodKey(now);
    if (lastProcessedPeriod == periodKey) return false;

    final today = DateTime(now.year, now.month, now.day);
    final dueDate = currentCycleDueDate(now);
    return !today.isBefore(dueDate);
  }

  String get scheduleLabel {
    if (isWeekly) {
      const days = [
        'Senin',
        'Selasa',
        'Rabu',
        'Kamis',
        'Jumat',
        'Sabtu',
        'Minggu',
      ];
      return 'Setiap ${days[(dayOfWeek - 1).clamp(0, 6)]}';
    }
    return 'Setiap tanggal $dayOfMonth';
  }

  RecurringTransactionModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? type,
    int? nominal,
    String? categoryId,
    String? categoryName,
    String? frequency,
    int? dayOfMonth,
    int? dayOfWeek,
    bool? autoCreate,
    bool? isActive,
    String? lastProcessedPeriod,
    DateTime? createdAt,
  }) {
    return RecurringTransactionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      type: type ?? this.type,
      nominal: nominal ?? this.nominal,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      frequency: frequency ?? this.frequency,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      autoCreate: autoCreate ?? this.autoCreate,
      isActive: isActive ?? this.isActive,
      lastProcessedPeriod: lastProcessedPeriod ?? this.lastProcessedPeriod,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'type': type,
      'nominal': nominal,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'frequency': frequency,
      'dayOfMonth': dayOfMonth,
      'dayOfWeek': dayOfWeek,
      'autoCreate': autoCreate,
      'isActive': isActive,
      'lastProcessedPeriod': lastProcessedPeriod,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory RecurringTransactionModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    return RecurringTransactionModel(
      id: json['id'] as String? ?? 'rec_${DateTime.now().millisecondsSinceEpoch}',
      userId: json['userId'] as String? ?? '',
      title: json['title'] as String? ?? 'Transaksi Rutin',
      type: json['type'] as String? ?? 'expense',
      nominal: (json['nominal'] as num?)?.toInt() ?? 0,
      categoryId: json['categoryId'] as String?,
      categoryName: json['categoryName'] as String? ?? 'Lainnya',
      frequency: json['frequency'] as String? ?? 'monthly',
      dayOfMonth: ((json['dayOfMonth'] as num?)?.toInt() ?? 1).clamp(1, 31),
      dayOfWeek: ((json['dayOfWeek'] as num?)?.toInt() ?? 1).clamp(1, 7),
      autoCreate: json['autoCreate'] as bool? ?? false,
      isActive: json['isActive'] as bool? ?? true,
      lastProcessedPeriod: json['lastProcessedPeriod'] as String?,
      createdAt: parseDate(json['createdAt']),
    );
  }
}
