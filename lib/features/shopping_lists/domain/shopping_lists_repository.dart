import 'shopping_list.dart';

/// Kontrak repositori Daftar Belanja & Auto-Deduct Budget (`UC-15` - `UC-20`).
abstract interface class ShoppingListsRepository {
  Future<List<ShoppingList>> fetchLists();

  Future<List<ShoppingItem>> fetchAllItems();

  Future<ShoppingList> createList({
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  });

  Future<ShoppingList> updateList({
    required int id,
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  });

  Future<void> deleteList(int id);

  Future<ShoppingItem> addItem({
    required int shoppingListId,
    required String name,
    required double estimatedPrice,
  });

  Future<ShoppingItem> updateItem({
    required int id,
    required String name,
    required double estimatedPrice,
  });

  Future<void> deleteItem(int id);

  /// Menandai item sudah dibeli secara atomik & idempoten (`UC-19`, `UC-20`).
  Future<PurchaseItemResult> markItemPurchased({
    required int itemId,
    double? actualPrice,
    int? accountId,
    int? budgetId,
    bool overrideAccount = false,
    bool overrideBudget = false,
  });
}
