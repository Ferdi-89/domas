import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/shopping_list.dart';
import '../domain/shopping_lists_repository.dart';

/// Implementasi [ShoppingListsRepository] berbasis Cloud Firestore
/// (`shopping_lists`, `shopping_items`) dengan pembelian atomik via
/// transaksi Firestore (pengganti RPC `mark_shopping_item_purchased`).
class FirestoreShoppingListsRepository implements ShoppingListsRepository {
  FirestoreShoppingListsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _lists =>
      _firestore.collection('shopping_lists');

  CollectionReference<Map<String, dynamic>> get _items =>
      _firestore.collection('shopping_items');

  String _requireUserId() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  Map<String, dynamic> _normalize(Map<String, dynamic> data, String docId) {
    final normalized = <String, dynamic>{
      for (final entry in data.entries)
        entry.key: entry.value is Timestamp
            ? (entry.value as Timestamp).toDate().toIso8601String()
            : entry.value,
    };
    return <String, dynamic>{
      ...normalized,
      'id': int.tryParse(docId) ?? data['id'],
    };
  }

  Map<String, dynamic> _normalizeDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) => _normalize(doc.data() ?? <String, dynamic>{}, doc.id);

  ShoppingList _listFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      ShoppingList.fromMap(_normalizeDoc(doc));

  ShoppingItem _itemFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      ShoppingItem.fromMap(_normalizeDoc(doc));

  @override
  Future<List<ShoppingList>> fetchLists() async {
    try {
      final userId = _requireUserId();
      final snapshot = await _lists.where('user_id', isEqualTo: userId).get();
      final lists = snapshot.docs.map(_listFromDoc).toList();
      lists.sort((a, b) {
        final byCreated =
            (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
              a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
            );
        return byCreated != 0 ? byCreated : b.id.compareTo(a.id);
      });
      return List<ShoppingList>.unmodifiable(lists);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<List<ShoppingItem>> fetchAllItems() async {
    try {
      final userId = _requireUserId();
      final snapshot = await _items.where('user_id', isEqualTo: userId).get();
      final items = snapshot.docs.map(_itemFromDoc).toList();
      items.sort((a, b) {
        final byPurchased = (a.isPurchased ? 1 : 0).compareTo(
          b.isPurchased ? 1 : 0,
        );
        return byPurchased != 0 ? byPurchased : a.id.compareTo(b.id);
      });
      return List<ShoppingItem>.unmodifiable(items);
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
      final nowIso = DateTime.now().toIso8601String();
      final docId = DateTime.now().microsecondsSinceEpoch.toString();
      final data = <String, dynamic>{
        'user_id': userId,
        'title': title.trim(),
        'category_id': categoryId,
        'account_id': accountId,
        'budget_id': budgetId,
        'created_at': nowIso,
        'updated_at': nowIso,
      };
      final doc = _lists.doc(docId);
      await doc.set(data);
      final snapshot = await doc.get();
      return _listFromDoc(snapshot);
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
      final doc = _lists.doc(id.toString());
      final snapshot = await doc.get();
      final data = snapshot.data();
      if (!snapshot.exists || data == null || data['user_id'] != userId) {
        throw const NotFoundFailure();
      }
      final updates = <String, dynamic>{
        'title': title.trim(),
        'category_id': categoryId,
        'account_id': accountId,
        'budget_id': budgetId,
        'updated_at': DateTime.now().toIso8601String(),
      };
      await doc.update(updates);
      return ShoppingList.fromMap(
        _normalize(<String, dynamic>{...data, ...updates}, doc.id),
      );
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteList(int id) async {
    try {
      final userId = _requireUserId();
      final doc = _lists.doc(id.toString());
      final snapshot = await doc.get();
      final data = snapshot.data();
      if (!snapshot.exists || data == null || data['user_id'] != userId) {
        return;
      }
      // Meniru cascade FK lama: item milik daftar ikut terhapus.
      final itemsSnapshot = await _items
          .where('shopping_list_id', isEqualTo: id)
          .get();
      final batch = _firestore.batch();
      for (final itemDoc in itemsSnapshot.docs) {
        batch.delete(itemDoc.reference);
      }
      batch.delete(doc);
      await batch.commit();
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
      final userId = _requireUserId();
      final nowIso = DateTime.now().toIso8601String();
      final docId = DateTime.now().microsecondsSinceEpoch.toString();
      final data = <String, dynamic>{
        'user_id': userId,
        'shopping_list_id': shoppingListId,
        'name': name.trim(),
        'estimated_price': estimatedPrice,
        'actual_price': null,
        'is_purchased': false,
        'purchased_at': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      };
      final doc = _items.doc(docId);
      await doc.set(data);
      final snapshot = await doc.get();
      return _itemFromDoc(snapshot);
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
      final userId = _requireUserId();
      final doc = _items.doc(id.toString());
      final snapshot = await doc.get();
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw const NotFoundFailure();
      }
      // Dokumen lama tanpa `user_id` tetap dapat diperbarui pemilik sesi
      // melalui daftarnya; bila `user_id` ada, wajib cocok.
      final ownerId = data['user_id']?.toString();
      if (ownerId != null && ownerId != userId) {
        throw const NotFoundFailure();
      }
      final updates = <String, dynamic>{
        'name': name.trim(),
        'estimated_price': estimatedPrice,
        'updated_at': DateTime.now().toIso8601String(),
      };
      await doc.update(updates);
      return ShoppingItem.fromMap(
        _normalize(<String, dynamic>{...data, ...updates}, doc.id),
      );
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteItem(int id) async {
    try {
      _requireUserId();
      await _items.doc(id.toString()).delete();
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
    try {
      final userId = _requireUserId();
      final now = DateTime.now();
      final nowIso = now.toIso8601String();
      final itemRef = _items.doc(itemId.toString());
      final purchasesRef = _firestore.collection('transactions');

      PurchaseItemResult? result;

      await _firestore.runTransaction((transaction) async {
        // --- Semua pembacaan dilakukan sebelum penulisan. ---
        final itemSnapshot = await transaction.get(itemRef);
        final itemData = itemSnapshot.data();
        if (!itemSnapshot.exists || itemData == null) {
          throw const NotFoundFailure('Item daftar belanja tidak ditemukan.');
        }
        final normalizedItem = _normalize(itemData, itemSnapshot.id);
        final currentItem = ShoppingItem.fromMap(normalizedItem);

        // Idempoten: item yang sudah dibeli tidak membuat transaksi ganda.
        if (currentItem.isPurchased || itemData['is_purchased'] == true) {
          result = PurchaseItemResult(
            alreadyPurchased: true,
            item: currentItem,
          );
          return;
        }

        final shoppingListId = (itemData['shopping_list_id'] as num?)?.toInt();
        if (shoppingListId == null) {
          throw const NotFoundFailure('Item daftar belanja tidak ditemukan.');
        }
        final listRef = _lists.doc(shoppingListId.toString());
        final listSnapshot = await transaction.get(listRef);
        final listData = listSnapshot.data();
        if (!listSnapshot.exists ||
            listData == null ||
            listData['user_id']?.toString() != userId) {
          throw const NotFoundFailure('Item daftar belanja tidak ditemukan.');
        }

        final estimatedPrice =
            (itemData['estimated_price'] as num?)?.toDouble() ?? 0.0;
        final price = actualPrice ?? estimatedPrice;
        if (price <= 0) {
          throw const ValidationFailure(
            'Harga aktual harus lebih besar dari 0.',
          );
        }

        final resolvedAccountId = overrideAccount
            ? accountId
            : (accountId ?? (listData['account_id'] as num?)?.toInt());
        final resolvedBudgetId = overrideBudget
            ? budgetId
            : (budgetId ?? (listData['budget_id'] as num?)?.toInt());

        if (resolvedBudgetId != null) {
          final budgetSnapshot = await transaction.get(
            _firestore.collection('budgets').doc(resolvedBudgetId.toString()),
          );
          final budgetData = budgetSnapshot.data();
          if (!budgetSnapshot.exists ||
              budgetData == null ||
              budgetData['user_id']?.toString() != userId) {
            throw const ValidationFailure(
              'Anggaran yang dipilih tidak ditemukan.',
            );
          }
        }

        DocumentReference<Map<String, dynamic>>? accountRef;
        double? newBalance;
        if (resolvedAccountId != null) {
          accountRef = _firestore
              .collection('accounts')
              .doc(resolvedAccountId.toString());
          final accountSnapshot = await transaction.get(accountRef);
          final accountData = accountSnapshot.data();
          final balance = (accountData?['balance'] as num?)?.toDouble();
          if (!accountSnapshot.exists ||
              accountData == null ||
              accountData['user_id']?.toString() != userId ||
              balance == null ||
              balance - price < 0) {
            throw const ValidationFailure(
              'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.',
            );
          }
          newBalance = balance - price;
        }

        // --- Penulisan atomik di dalam transaksi. ---
        final txDocId = now.microsecondsSinceEpoch.toString();
        final txRef = purchasesRef.doc(txDocId);
        final txData = <String, dynamic>{
          'user_id': userId,
          'category_id': (listData['category_id'] as num?)?.toInt() ?? 0,
          'account_id': resolvedAccountId,
          'budget_id': resolvedBudgetId,
          'type': TransactionType.expense.dbValue,
          'amount': price,
          'transaction_date': nowIso,
          'description': 'Belanja: ${currentItem.name}',
          'source': TransactionSource.shoppingList.dbValue,
          'reference_id': itemId.toString(),
          'created_at': nowIso,
          'updated_at': nowIso,
        };

        transaction.update(itemRef, <String, dynamic>{
          'actual_price': price,
          'is_purchased': true,
          'purchased_at': nowIso,
          'updated_at': nowIso,
        });

        if (accountRef != null && newBalance != null) {
          transaction.update(accountRef, <String, dynamic>{
            'balance': newBalance,
            'updated_at': nowIso,
          });
        }

        transaction.set(txRef, txData);

        final updatedItem = ShoppingItem.fromMap(<String, dynamic>{
          ...normalizedItem,
          'actual_price': price,
          'is_purchased': true,
          'purchased_at': nowIso,
        });
        final tx = LedgerTransaction.fromMap(_normalize(txData, txRef.id));

        result = PurchaseItemResult(
          alreadyPurchased: false,
          item: updatedItem,
          transaction: tx,
          accountBalance: newBalance,
        );
      });

      final completed = result;
      if (completed == null) {
        throw const UnexpectedFailure(
          'Terjadi kendala saat memproses permintaan.',
        );
      }
      return completed;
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
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<ShoppingList> updateList({
    required int id,
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<void> deleteList(int id) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<ShoppingItem> addItem({
    required int shoppingListId,
    required String name,
    required double estimatedPrice,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<ShoppingItem> updateItem({
    required int id,
    required String name,
    required double estimatedPrice,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<void> deleteItem(int id) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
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
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }
}
