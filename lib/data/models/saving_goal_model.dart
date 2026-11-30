import 'package:cloud_firestore/cloud_firestore.dart';

/// Item wishlist ("file") di dalam folder Target Menabung Bertujuan
class WishlistItemModel {
  final String id;
  final String name;
  final int price;
  final int quantity;
  final bool isPurchased;
  final String note;

  const WishlistItemModel({
    required this.id,
    required this.name,
    required this.price,
    this.quantity = 1,
    this.isPurchased = false,
    this.note = '',
  });

  int get safePrice => price < 0 ? 0 : price;
  int get safeQuantity => quantity < 1 ? 1 : quantity;
  int get subtotal => safePrice * safeQuantity;

  WishlistItemModel copyWith({
    String? id,
    String? name,
    int? price,
    int? quantity,
    bool? isPurchased,
    String? note,
  }) {
    return WishlistItemModel(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      isPurchased: isPurchased ?? this.isPurchased,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': safePrice,
      'quantity': safeQuantity,
      'isPurchased': isPurchased,
      'note': note,
    };
  }

  factory WishlistItemModel.fromJson(Map<String, dynamic> json) {
    final parsedQty = (json['quantity'] as num?)?.toInt() ?? 1;
    final parsedPrice = (json['price'] as num?)?.toInt() ?? 0;
    return WishlistItemModel(
      id: json['id'] as String? ?? 'item_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Item',
      price: parsedPrice < 0 ? 0 : parsedPrice,
      quantity: parsedQty < 1 ? 1 : parsedQty,
      isPurchased: json['isPurchased'] == true,
      note: (json['note'] as String? ?? '').trim(),
    );
  }
}

/// Sub-folder pengelompokan item di dalam Target Menabung (mis. Kaki-kaki, Mesin)
class WishlistFolderModel {
  final String id;
  final String name;
  final List<WishlistItemModel> items;

  const WishlistFolderModel({
    required this.id,
    required this.name,
    this.items = const [],
  });

  int get totalAmount => items.fold<int>(0, (acc, item) => acc + item.subtotal);
  int get purchasedAmount => items
      .where((item) => item.isPurchased)
      .fold<int>(0, (acc, item) => acc + item.subtotal);
  int get remainingAmount => items
      .where((item) => !item.isPurchased)
      .fold<int>(0, (acc, item) => acc + item.subtotal);
  int get purchasedCount => items.where((item) => item.isPurchased).length;
  bool get isAllPurchased => items.isNotEmpty && purchasedCount == items.length;

  WishlistFolderModel copyWith({
    String? id,
    String? name,
    List<WishlistItemModel>? items,
  }) {
    return WishlistFolderModel(
      id: id ?? this.id,
      name: name ?? this.name,
      items: items ?? this.items,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }

  factory WishlistFolderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final parsedItems = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => WishlistItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <WishlistItemModel>[];

    return WishlistFolderModel(
      id: json['id'] as String? ?? 'folder_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Sub-Folder',
      items: parsedItems,
    );
  }
}

/// Model Folder Target Menabung Bertujuan & Wishlist Saving (Point 7 + Folder/Item)
class SavingGoalModel {
  final String id;
  final String userId;
  final String title;
  final int targetAmount;
  final int currentAmount;
  final DateTime? targetDate;
  final String iconName;
  final String colorHex;
  final DateTime createdAt;
  final List<WishlistItemModel> items;
  final List<WishlistFolderModel> folders;

  const SavingGoalModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.targetAmount,
    this.currentAmount = 0,
    this.targetDate,
    this.iconName = 'Wallet',
    this.colorHex = '#3B82F6',
    required this.createdAt,
    this.items = const [],
    this.folders = const [],
  });

  List<WishlistItemModel> get allItems => [
        ...items,
        ...folders.expand((f) => f.items),
      ];

  bool get hasWishlistItems =>
      items.isNotEmpty || folders.any((f) => f.items.isNotEmpty);

  bool get hasFolders => folders.isNotEmpty;

  int get totalItemCount => allItems.length;

  int get purchasedItemCount =>
      allItems.where((item) => item.isPurchased).length;

  int get itemsTotalAmount =>
      allItems.fold<int>(0, (acc, item) => acc + item.subtotal);

  int get purchasedAmount => allItems
      .where((item) => item.isPurchased)
      .fold<int>(0, (acc, item) => acc + item.subtotal);

  int get unpurchasedAmount => allItems
      .where((item) => !item.isPurchased)
      .fold<int>(0, (acc, item) => acc + item.subtotal);

  /// Jika memiliki item wishlist, total target otomatis dijumlahkan dari seluruh item;
  /// jika belum ada item, memakai nominal target manual.
  int get effectiveTargetAmount =>
      hasWishlistItems ? itemsTotalAmount : targetAmount;

  /// Total nilai yang telah tercapai (dana tabungan di folder + item yang sudah dibeli)
  int get achievedAmount => currentAmount + purchasedAmount;

  double get progress {
    final target = effectiveTargetAmount;
    if (target <= 0) return 0.0;
    return (achievedAmount / target).clamp(0.0, 1.0);
  }

  int get progressPercent => (progress * 100).round();

  int get remainingAmount {
    final diff = effectiveTargetAmount - achievedAmount;
    return diff > 0 ? diff : 0;
  }

  bool get isCompleted {
    final target = effectiveTargetAmount;
    if (hasWishlistItems) {
      return totalItemCount > 0 &&
          (purchasedItemCount == totalItemCount || achievedAmount >= target);
    }
    return target > 0 && currentAmount >= target;
  }

  /// Estimasi setoran bulanan yang disarankan berdasarkan sisa target & tenggat
  int? recommendedMonthlyDeposit([DateTime? now]) {
    if (isCompleted || targetDate == null) return null;
    final ref = now ?? DateTime.now();
    final diffDays =
        targetDate!.difference(DateTime(ref.year, ref.month, ref.day)).inDays;
    if (diffDays <= 0) return remainingAmount;
    final months = (diffDays / 30.0).ceil().clamp(1, 120);
    return (remainingAmount / months).ceil();
  }

  SavingGoalModel copyWith({
    String? id,
    String? userId,
    String? title,
    int? targetAmount,
    int? currentAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
    String? iconName,
    String? colorHex,
    DateTime? createdAt,
    List<WishlistItemModel>? items,
    List<WishlistFolderModel>? folders,
  }) {
    return SavingGoalModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      currentAmount: currentAmount ?? this.currentAmount,
      targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
      folders: folders ?? this.folders,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'targetAmount': effectiveTargetAmount,
      'currentAmount': currentAmount,
      'targetDate': targetDate?.toIso8601String(),
      'iconName': iconName,
      'colorHex': colorHex,
      'createdAt': createdAt.toIso8601String(),
      'items': items.map((e) => e.toJson()).toList(),
      'folders': folders.map((e) => e.toJson()).toList(),
    };
  }

  factory SavingGoalModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      return DateTime.now();
    }

    DateTime? parseNullableDate(dynamic value) {
      if (value == null) return null;
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    final rawItems = json['items'];
    final parsedItems = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => WishlistItemModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <WishlistItemModel>[];

    final rawFolders = json['folders'];
    final parsedFolders = rawFolders is List
        ? rawFolders
            .whereType<Map>()
            .map((e) => WishlistFolderModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <WishlistFolderModel>[];

    return SavingGoalModel(
      id: json['id'] as String? ?? 'goal_${DateTime.now().millisecondsSinceEpoch}',
      userId: json['userId'] as String? ?? '',
      title: json['title'] as String? ?? 'Target Tabungan',
      targetAmount: (json['targetAmount'] as num?)?.toInt() ?? 0,
      currentAmount: (json['currentAmount'] as num?)?.toInt() ?? 0,
      targetDate: parseNullableDate(json['targetDate']),
      iconName: json['iconName'] as String? ?? 'Wallet',
      colorHex: json['colorHex'] as String? ?? '#3B82F6',
      createdAt: parseDate(json['createdAt']),
      items: parsedItems,
      folders: parsedFolders,
    );
  }
}
