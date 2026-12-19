import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/shopping_list.dart';
import '../domain/shopping_lists_repository.dart';

/// Implementasi [ShoppingListsRepository] berbasis Supabase PostgREST + RPC atomik.
class SupabaseShoppingListsRepository implements ShoppingListsRepository {
  SupabaseShoppingListsRepository(this._client);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  @override
  Future<List<ShoppingList>> fetchLists() async {
    try {
      final rows = await _client
          .from('shopping_lists')
          .select()
          .order('created_at', ascending: false)
          .order('id', ascending: false);

      return rows
          .map<ShoppingList>(
            (row) => ShoppingList.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<List<ShoppingItem>> fetchAllItems() async {
    try {
      final rows = await _client
          .from('shopping_items')
          .select()
          .order('is_purchased', ascending: true)
          .order('id', ascending: true);

      return rows
          .map<ShoppingItem>(
            (row) => ShoppingItem.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<ShoppingList> createList({
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    try {
      final userId = _requireUserId();
      final payload = <String, dynamic>{
        'user_id': userId,
        'title': title.trim(),
        'category_id': categoryId,
        'account_id': accountId,
        'budget_id': ?budgetId,
      };
      final row = await _client
          .from('shopping_lists')
          .insert(payload)
          .select()
          .single();

      return ShoppingList.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<ShoppingList> updateList({
    required int id,
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    try {
      final userId = _requireUserId();
      final payload = <String, dynamic>{
        'title': title.trim(),
        'category_id': categoryId,
        'account_id': accountId,
        'budget_id': budgetId,
      };
      try {
        final row = await _client
            .from('shopping_lists')
            .update(payload)
            .eq('id', id)
            .eq('user_id', userId)
            .select()
            .single();

        return ShoppingList.fromMap(Map<String, dynamic>.from(row));
      } on PostgrestException catch (colError) {
        if (budgetId == null &&
            (colError.code == '42703' || colError.code == 'PGRST204')) {
          payload.remove('budget_id');
          final row = await _client
              .from('shopping_lists')
              .update(payload)
              .eq('id', id)
              .eq('user_id', userId)
              .select()
              .single();
          return ShoppingList.fromMap(Map<String, dynamic>.from(row));
        }
        rethrow;
      }
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteList(int id) async {
    try {
      final userId = _requireUserId();
      await _client
          .from('shopping_lists')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<ShoppingItem> addItem({
    required int shoppingListId,
    required String name,
    required double estimatedPrice,
  }) async {
    try {
      final row = await _client
          .from('shopping_items')
          .insert(<String, dynamic>{
            'shopping_list_id': shoppingListId,
            'name': name.trim(),
            'estimated_price': estimatedPrice,
          })
          .select()
          .single();

      return ShoppingItem.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<ShoppingItem> updateItem({
    required int id,
    required String name,
    required double estimatedPrice,
  }) async {
    try {
      final row = await _client
          .from('shopping_items')
          .update(<String, dynamic>{
            'name': name.trim(),
            'estimated_price': estimatedPrice,
          })
          .eq('id', id)
          .select()
          .single();

      return ShoppingItem.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteItem(int id) async {
    try {
      await _client.from('shopping_items').delete().eq('id', id);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<PurchaseItemResult> markItemPurchased({
    required int itemId,
    double? actualPrice,
    int? accountId,
    int? budgetId,
    bool overrideAccount = false,
    bool overrideBudget = false,
  }) async {
    final baseParams = <String, dynamic>{
      'p_item_id': itemId,
      'p_actual_price': actualPrice,
      'p_account_id': accountId,
    };
    final fullParams = <String, dynamic>{
      ...baseParams,
      'p_budget_id': budgetId,
      'p_override_account': overrideAccount,
      'p_override_budget': overrideBudget,
    };

    try {
      dynamic result;
      try {
        result = await _client.rpc(
          'mark_shopping_item_purchased',
          params: fullParams,
        );
      } on PostgrestException catch (error) {
        if (error.code == 'PGRST202') {
          result = await _client.rpc(
            'mark_shopping_item_purchased',
            params: baseParams,
          );
          final data = Map<String, dynamic>.from(result as Map);
          final txRaw = data['transaction'];
          if (txRaw is Map && (budgetId != null || overrideBudget)) {
            final txId = (txRaw['id'] as num?)?.toInt();
            if (txId != null) {
              try {
                final userId = _requireUserId();
                final updatedTxRow = await _client
                    .from('transactions')
                    .update(<String, dynamic>{'budget_id': budgetId})
                    .eq('id', txId)
                    .eq('user_id', userId)
                    .select()
                    .single();
                data['transaction'] = updatedTxRow;
                result = data;
              } on PostgrestException catch (colError) {
                if (budgetId != null ||
                    (colError.code != '42703' && colError.code != 'PGRST204')) {
                  rethrow;
                }
              }
            }
          }
        } else {
          rethrow;
        }
      }

      final data = Map<String, dynamic>.from(result as Map);
      final item = ShoppingItem.fromMap(
        Map<String, dynamic>.from(data['item'] as Map),
      );
      final txRaw = data['transaction'];
      final tx = txRaw is Map
          ? LedgerTransaction.fromMap(Map<String, dynamic>.from(txRaw))
          : null;
      final balanceRaw = data['account_balance'];

      return PurchaseItemResult(
        alreadyPurchased: data['already_purchased'] as bool? ?? false,
        item: item,
        transaction: tx,
        accountBalance: balanceRaw is num ? balanceRaw.toDouble() : null,
      );
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }
}

class UnconfiguredShoppingListsRepository implements ShoppingListsRepository {
  const UnconfiguredShoppingListsRepository();

  @override
  Future<List<ShoppingList>> fetchLists() async => const <ShoppingList>[];

  @override
  Future<List<ShoppingItem>> fetchAllItems() async => const <ShoppingItem>[];

  @override
  Future<ShoppingList> createList({
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<ShoppingList> updateList({
    required int id,
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<void> deleteList(int id) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<ShoppingItem> addItem({
    required int shoppingListId,
    required String name,
    required double estimatedPrice,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<ShoppingItem> updateItem({
    required int id,
    required String name,
    required double estimatedPrice,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<void> deleteItem(int id) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<PurchaseItemResult> markItemPurchased({
    required int itemId,
    double? actualPrice,
    int? accountId,
    int? budgetId,
    bool overrideAccount = false,
    bool overrideBudget = false,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }
}
