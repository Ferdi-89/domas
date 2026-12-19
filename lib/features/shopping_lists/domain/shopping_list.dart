import '../../transactions/domain/ledger_transaction.dart';

/// Entitas daftar belanja terencana terhubung kategori (`public.shopping_lists`).
class ShoppingList {
  const ShoppingList({
    required this.id,
    required this.userId,
    required this.categoryId,
    this.accountId,
    this.budgetId,
    required this.title,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String userId;
  final int categoryId;
  final int? accountId;
  final int? budgetId;
  final String title;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory ShoppingList.fromMap(Map<String, dynamic> map) {
    return ShoppingList(
      id: (map['id'] as num).toInt(),
      userId: (map['user_id'] ?? '').toString(),
      categoryId: (map['category_id'] as num).toInt(),
      accountId: (map['account_id'] as num?)?.toInt(),
      budgetId: (map['budget_id'] as num?)?.toInt(),
      title: (map['title'] ?? '').toString(),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((map['updated_at'] ?? '').toString()),
    );
  }

  ShoppingList copyWith({
    int? id,
    String? userId,
    int? categoryId,
    int? accountId,
    bool clearAccountId = false,
    int? budgetId,
    bool clearBudgetId = false,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ShoppingList(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      categoryId: categoryId ?? this.categoryId,
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      budgetId: clearBudgetId ? null : (budgetId ?? this.budgetId),
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Entitas item pada daftar belanja (`public.shopping_items`).
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.shoppingListId,
    required this.name,
    required this.estimatedPrice,
    this.actualPrice,
    this.isPurchased = false,
    this.purchasedAt,
    this.createdAt,
  });

  final int id;
  final int shoppingListId;
  final String name;
  final double estimatedPrice;
  final double? actualPrice;
  final bool isPurchased;
  final DateTime? purchasedAt;
  final DateTime? createdAt;

  double get effectivePrice => actualPrice ?? estimatedPrice;

  factory ShoppingItem.fromMap(Map<String, dynamic> map) {
    return ShoppingItem(
      id: (map['id'] as num).toInt(),
      shoppingListId: (map['shopping_list_id'] as num).toInt(),
      name: (map['name'] ?? '').toString(),
      estimatedPrice: _parseDouble(map['estimated_price']),
      actualPrice: map['actual_price'] != null
          ? _parseDouble(map['actual_price'])
          : null,
      isPurchased: map['is_purchased'] as bool? ?? false,
      purchasedAt: DateTime.tryParse((map['purchased_at'] ?? '').toString()),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
    );
  }

  ShoppingItem copyWith({
    int? id,
    int? shoppingListId,
    String? name,
    double? estimatedPrice,
    double? actualPrice,
    bool? isPurchased,
    DateTime? purchasedAt,
    DateTime? createdAt,
  }) {
    return ShoppingItem(
      id: id ?? this.id,
      shoppingListId: shoppingListId ?? this.shoppingListId,
      name: name ?? this.name,
      estimatedPrice: estimatedPrice ?? this.estimatedPrice,
      actualPrice: actualPrice ?? this.actualPrice,
      isPurchased: isPurchased ?? this.isPurchased,
      purchasedAt: purchasedAt ?? this.purchasedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static double _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }
}

/// Hasil pemanggilan RPC atomik `mark_shopping_item_purchased`.
class PurchaseItemResult {
  const PurchaseItemResult({
    required this.alreadyPurchased,
    required this.item,
    this.transaction,
    this.accountBalance,
  });

  final bool alreadyPurchased;
  final ShoppingItem item;
  final LedgerTransaction? transaction;
  final double? accountBalance;
}

class ShoppingSummary {
  const ShoppingSummary({
    required this.totalItems,
    required this.purchasedItems,
    required this.totalEstimated,
    required this.totalPurchasedActual,
  });

  final int totalItems;
  final int purchasedItems;
  final double totalEstimated;
  final double totalPurchasedActual;

  int get pendingItems => totalItems - purchasedItems;
}

/// Kalkulator & validator domain murni untuk modul Shopping List (`UC-15` - `UC-20`).
class ShoppingListCalculator {
  const ShoppingListCalculator._();

  static ShoppingSummary summarize(List<ShoppingItem> items) {
    int purchased = 0;
    double estimated = 0;
    double actual = 0;

    for (final item in items) {
      estimated += item.estimatedPrice;
      if (item.isPurchased) {
        purchased++;
        actual += item.effectivePrice;
      }
    }

    return ShoppingSummary(
      totalItems: items.length,
      purchasedItems: purchased,
      totalEstimated: estimated,
      totalPurchasedActual: actual,
    );
  }
}
