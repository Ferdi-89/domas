import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/ledger_transaction.dart';
import '../domain/transactions_repository.dart';

/// Implementasi [TransactionsRepository] berbasis Cloud Firestore.
/// Pencatatan, perubahan, dan penghapusan transaksi yang memengaruhi saldo
/// akun kas dijalankan dalam satu transaksi Firestore agar bersifat atomik,
/// mengikuti logika saldo pada RPC lama (`record_transaction_with_account`,
/// `update_transaction_with_account`, `delete_transaction_with_account`).
class FirestoreTransactionsRepository implements TransactionsRepository {
  FirestoreTransactionsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _categories =>
      _firestore.collection('categories');

  CollectionReference<Map<String, dynamic>> get _transactions =>
      _firestore.collection('transactions');

  CollectionReference<Map<String, dynamic>> get _accounts =>
      _firestore.collection('accounts');

  CollectionReference<Map<String, dynamic>> get _budgets =>
      _firestore.collection('budgets');

  String _requireUserId() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  String _newNumericId([int offset = 0]) {
    return (DateTime.now().microsecondsSinceEpoch + offset).toString();
  }

  Map<String, dynamic> _normalizeMap(Map<String, dynamic> data) {
    return data.map(
      (key, value) => MapEntry(
        key,
        value is Timestamp ? value.toDate().toIso8601String() : value,
      ),
    );
  }

  Map<String, dynamic> _mapFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = _normalizeMap(doc.data() ?? <String, dynamic>{});
    final rawId = data['id'];
    return <String, dynamic>{
      ...data,
      'id':
          int.tryParse(doc.id) ??
          (rawId is num
              ? rawId.toInt()
              : int.tryParse(rawId?.toString() ?? '') ?? 0),
    };
  }

  double _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }

  static String _formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  bool _isOwnedBy(Map<String, dynamic>? data, String userId) {
    return data != null && data['user_id']?.toString() == userId;
  }

  void _validateCategory(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    TransactionType type,
    String userId,
  ) {
    final data = snapshot.data();
    final categoryUserId = data?['user_id']?.toString();
    if (!snapshot.exists ||
        data == null ||
        data['type']?.toString() != type.dbValue ||
        (categoryUserId != null && categoryUserId != userId)) {
      throw const ValidationFailure(
        'Kategori tidak valid atau tidak sesuai tipe transaksi.',
      );
    }
  }

  void _validateBudget(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    String userId,
  ) {
    if (!snapshot.exists || !_isOwnedBy(snapshot.data(), userId)) {
      throw const ValidationFailure('Anggaran yang dipilih tidak ditemukan.');
    }
  }

  @override
  Future<List<TransactionCategory>> fetchCategories() async {
    try {
      final userId = _requireUserId();
      // Firestore tidak mendukung kueri `user_id == null`, sehingga kategori
      // sistem (user_id null/tidak ada) dan kategori milik pengguna saat ini
      // diambil sekaligus lalu disaring di Dart.
      final snapshot = await _categories.get();

      final categories = snapshot.docs
          .where((doc) {
            final categoryUserId = doc.data()['user_id']?.toString();
            return categoryUserId == null || categoryUserId == userId;
          })
          .map<TransactionCategory>(
            (doc) => TransactionCategory.fromMap(_mapFromDoc(doc)),
          )
          .toList(growable: false);
      categories.sort((a, b) {
        if (a.userId == null && b.userId != null) return -1;
        if (a.userId != null && b.userId == null) return 1;
        if (a.userId != null && b.userId != null) {
          final byUser = a.userId!.compareTo(b.userId!);
          if (byUser != 0) return byUser;
        }
        return a.id.compareTo(b.id);
      });
      return categories;
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<TransactionCategory> createCustomCategory({
    required String name,
    required TransactionType type,
    String? icon,
    String? color,
  }) async {
    try {
      final userId = _requireUserId();
      final id = _newNumericId();
      final data = <String, dynamic>{
        'user_id': userId,
        'name': name.trim(),
        'type': type.dbValue,
        'icon': icon ?? 'receipt_long',
        'color': color ?? '#09090B',
        'created_at': DateTime.now().toIso8601String(),
      };

      await _categories.doc(id).set(data);

      return TransactionCategory.fromMap(<String, dynamic>{
        ...data,
        'id': int.parse(id),
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<TransactionCategory> updateCustomCategory({
    required int id,
    required String name,
    String? icon,
    String? color,
  }) async {
    try {
      final userId = _requireUserId();
      final docRef = _categories.doc(id.toString());
      final snapshot = await docRef.get();
      if (!snapshot.exists || !_isOwnedBy(snapshot.data(), userId)) {
        throw const NotFoundFailure();
      }

      await docRef.update(<String, dynamic>{
        'name': name.trim(),
        'icon': ?icon,
        'color': ?color,
      });

      final updated = await docRef.get();
      return TransactionCategory.fromMap(_mapFromDoc(updated));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteCustomCategory(int id) async {
    try {
      final userId = _requireUserId();
      final docRef = _categories.doc(id.toString());
      final snapshot = await docRef.get();
      if (!snapshot.exists || !_isOwnedBy(snapshot.data(), userId)) {
        return;
      }
      await docRef.delete();
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<List<LedgerTransaction>> fetchTransactions({
    required int year,
    required int month,
  }) async {
    try {
      final userId = _requireUserId();
      final snapshot = await _transactions
          .where('user_id', isEqualTo: userId)
          .get();

      final transactions = snapshot.docs
          .map<LedgerTransaction>(
            (doc) => LedgerTransaction.fromMap(_mapFromDoc(doc)),
          )
          .where(
            (tx) =>
                tx.transactionDate.year == year &&
                tx.transactionDate.month == month,
          )
          .toList(growable: false);
      transactions.sort((a, b) {
        final byDate = b.transactionDate.compareTo(a.transactionDate);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });
      return transactions;
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<LedgerTransaction> recordTransaction({
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  }) async {
    try {
      final userId = _requireUserId();
      if (amount <= 0) {
        throw const ValidationFailure('Nominal transaksi harus lebih dari 0.');
      }

      final effectiveBudgetId = type == TransactionType.expense
          ? budgetId
          : null;
      final trimmedDesc = (description ?? '').trim().isEmpty
          ? null
          : description!.trim();
      final nowIso = DateTime.now().toIso8601String();
      final transactionId = _newNumericId();
      final transactionRef = _transactions.doc(transactionId);
      final categoryRef = _categories.doc(categoryId.toString());
      final accountRef = accountId == null
          ? null
          : _accounts.doc(accountId.toString());
      final budgetRef = effectiveBudgetId == null
          ? null
          : _budgets.doc(effectiveBudgetId.toString());
      final transactionData = <String, dynamic>{
        'user_id': userId,
        'category_id': categoryId,
        'account_id': accountId,
        'budget_id': effectiveBudgetId,
        'type': type.dbValue,
        'amount': amount,
        'transaction_date': _formatDateOnly(transactionDate),
        'description': trimmedDesc,
        'source': 'manual',
        'reference_id': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      };

      await _firestore.runTransaction((transaction) async {
        final categorySnapshot = await transaction.get(categoryRef);
        _validateCategory(categorySnapshot, type, userId);

        if (budgetRef != null) {
          final budgetSnapshot = await transaction.get(budgetRef);
          _validateBudget(budgetSnapshot, userId);
        }

        if (accountRef != null) {
          final accountSnapshot = await transaction.get(accountRef);
          final accountData = accountSnapshot.data();
          final delta = type == TransactionType.income ? amount : -amount;
          if (!accountSnapshot.exists || !_isOwnedBy(accountData, userId)) {
            throw const ValidationFailure(
              'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.',
            );
          }
          final newBalance = _parseDouble(accountData!['balance']) + delta;
          if (newBalance < 0) {
            throw const ValidationFailure(
              'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.',
            );
          }
          transaction.update(accountRef, <String, dynamic>{
            'balance': newBalance,
            'updated_at': nowIso,
          });
        }

        transaction.set(transactionRef, transactionData);
      });

      return LedgerTransaction.fromMap(<String, dynamic>{
        ...transactionData,
        'id': int.parse(transactionId),
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<LedgerTransaction> updateTransaction({
    required int transactionId,
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  }) async {
    try {
      final userId = _requireUserId();
      if (amount <= 0) {
        throw const ValidationFailure('Nominal transaksi harus lebih dari 0.');
      }

      final effectiveBudgetId = type == TransactionType.expense
          ? budgetId
          : null;
      final trimmedDesc = (description ?? '').trim().isEmpty
          ? null
          : description!.trim();
      final nowIso = DateTime.now().toIso8601String();
      final transactionRef = _transactions.doc(transactionId.toString());
      final categoryRef = _categories.doc(categoryId.toString());
      final budgetRef = effectiveBudgetId == null
          ? null
          : _budgets.doc(effectiveBudgetId.toString());

      Map<String, dynamic>? updatedData;

      await _firestore.runTransaction((transaction) async {
        final oldSnapshot = await transaction.get(transactionRef);
        final oldData = oldSnapshot.data();
        if (!oldSnapshot.exists || !_isOwnedBy(oldData, userId)) {
          throw const NotFoundFailure();
        }
        final oldNormalized = _normalizeMap(oldData!);
        final oldType = TransactionType.fromDb(
          (oldNormalized['type'] ?? 'expense').toString(),
        );
        final oldAmount = _parseDouble(oldNormalized['amount']);
        final oldAccountId = (oldNormalized['account_id'] as num?)?.toInt();

        final categorySnapshot = await transaction.get(categoryRef);
        _validateCategory(categorySnapshot, type, userId);

        if (budgetRef != null) {
          final budgetSnapshot = await transaction.get(budgetRef);
          _validateBudget(budgetSnapshot, userId);
        }

        DocumentReference<Map<String, dynamic>>? oldAccountRef;
        Map<String, dynamic>? oldAccountData;
        if (oldAccountId != null) {
          oldAccountRef = _accounts.doc(oldAccountId.toString());
          final oldAccountSnapshot = await transaction.get(oldAccountRef);
          if (oldAccountSnapshot.exists) {
            oldAccountData = oldAccountSnapshot.data();
            if (!_isOwnedBy(oldAccountData, userId)) {
              oldAccountData = null;
            }
          }
        }

        DocumentReference<Map<String, dynamic>>? newAccountRef;
        Map<String, dynamic>? newAccountData;
        if (accountId != null) {
          newAccountRef = _accounts.doc(accountId.toString());
          if (newAccountRef.path == oldAccountRef?.path) {
            newAccountData = oldAccountData;
          } else {
            final newAccountSnapshot = await transaction.get(newAccountRef);
            if (newAccountSnapshot.exists) {
              newAccountData = newAccountSnapshot.data();
            }
          }
        }

        // Balik efek transaksi lama pada akun asal (tanpa cek saldo), lalu
        // terapkan efek transaksi baru dengan syarat saldo tidak negatif.
        final oldReverse = oldType == TransactionType.income
            ? -oldAmount
            : oldAmount;
        final newApply = type == TransactionType.income ? amount : -amount;

        if (accountId != null &&
            (newAccountRef == null ||
                newAccountData == null ||
                !_isOwnedBy(newAccountData, userId))) {
          throw const ValidationFailure(
            'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.',
          );
        }

        final oldAccountUsable =
            oldAccountRef != null && oldAccountData != null;
        final sameAccount =
            oldAccountRef != null &&
            newAccountRef != null &&
            oldAccountRef.path == newAccountRef.path;

        if (oldAccountUsable && sameAccount) {
          final combined =
              _parseDouble(oldAccountData['balance']) + oldReverse + newApply;
          if (combined < 0) {
            throw const ValidationFailure(
              'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.',
            );
          }
          transaction.update(oldAccountRef, <String, dynamic>{
            'balance': combined,
            'updated_at': nowIso,
          });
        } else {
          if (oldAccountUsable) {
            transaction.update(oldAccountRef, <String, dynamic>{
              'balance': _parseDouble(oldAccountData['balance']) + oldReverse,
              'updated_at': nowIso,
            });
          }
          if (newAccountRef != null) {
            final newBalance =
                _parseDouble(newAccountData!['balance']) + newApply;
            if (newBalance < 0) {
              throw const ValidationFailure(
                'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.',
              );
            }
            transaction.update(newAccountRef, <String, dynamic>{
              'balance': newBalance,
              'updated_at': nowIso,
            });
          }
        }

        final newData = <String, dynamic>{
          ...oldNormalized,
          'category_id': categoryId,
          'account_id': accountId,
          'budget_id': effectiveBudgetId,
          'type': type.dbValue,
          'amount': amount,
          'transaction_date': _formatDateOnly(transactionDate),
          'description': trimmedDesc,
          'updated_at': nowIso,
        };
        transaction.update(transactionRef, newData);
        updatedData = newData;
      });

      return LedgerTransaction.fromMap(<String, dynamic>{
        ...updatedData!,
        'id': transactionId,
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteTransaction(int transactionId) async {
    try {
      final userId = _requireUserId();
      final nowIso = DateTime.now().toIso8601String();
      final transactionRef = _transactions.doc(transactionId.toString());

      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(transactionRef);
        final data = snapshot.data();
        if (!snapshot.exists || !_isOwnedBy(data, userId)) {
          throw const NotFoundFailure();
        }
        final normalized = _normalizeMap(data!);
        final type = TransactionType.fromDb(
          (normalized['type'] ?? 'expense').toString(),
        );
        final amount = _parseDouble(normalized['amount']);
        final accountId = (normalized['account_id'] as num?)?.toInt();

        if (accountId != null) {
          final accountRef = _accounts.doc(accountId.toString());
          final accountSnapshot = await transaction.get(accountRef);
          final accountData = accountSnapshot.data();
          if (!accountSnapshot.exists || !_isOwnedBy(accountData, userId)) {
            throw const NotFoundFailure();
          }
          final reverse = type == TransactionType.income ? -amount : amount;
          final newBalance = _parseDouble(accountData!['balance']) + reverse;
          if (newBalance < 0) {
            throw const ValidationFailure('Saldo akun tidak mencukupi.');
          }
          transaction.update(accountRef, <String, dynamic>{
            'balance': newBalance,
            'updated_at': nowIso,
          });
        }

        transaction.delete(transactionRef);
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }
}

class UnconfiguredTransactionsRepository implements TransactionsRepository {
  const UnconfiguredTransactionsRepository();

  @override
  Future<List<TransactionCategory>> fetchCategories() async =>
      const <TransactionCategory>[];

  @override
  Future<List<LedgerTransaction>> fetchTransactions({
    required int year,
    required int month,
  }) async => const <LedgerTransaction>[];

  @override
  Future<TransactionCategory> createCustomCategory({
    required String name,
    required TransactionType type,
    String? icon,
    String? color,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<TransactionCategory> updateCustomCategory({
    required int id,
    required String name,
    String? icon,
    String? color,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<void> deleteCustomCategory(int id) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<LedgerTransaction> recordTransaction({
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<LedgerTransaction> updateTransaction({
    required int transactionId,
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<void> deleteTransaction(int transactionId) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }
}
