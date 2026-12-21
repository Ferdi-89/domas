import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/accounts_repository.dart';
import '../domain/cash_account.dart';

/// Implementasi [AccountsRepository] menggunakan Cloud Firestore.
/// Transfer antar akun dijalankan sebagai satu transaksi Firestore agar
/// perubahan saldo kedua akun dan catatan transfer bersifat atomik.
class FirestoreAccountsRepository implements AccountsRepository {
  FirestoreAccountsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _accounts =>
      _firestore.collection('accounts');

  CollectionReference<Map<String, dynamic>> get _transfers =>
      _firestore.collection('account_transfers');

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

  @override
  Future<List<CashAccount>> fetchAccounts() async {
    try {
      final userId = _requireUserId();
      final snapshot = await _accounts
          .where('user_id', isEqualTo: userId)
          .get();

      final accounts = snapshot.docs
          .map<CashAccount>((doc) => CashAccount.fromMap(_mapFromDoc(doc)))
          .toList(growable: false);
      accounts.sort((a, b) {
        final byBalance = b.balance.compareTo(a.balance);
        return byBalance != 0 ? byBalance : a.id.compareTo(b.id);
      });
      return accounts;
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<CashAccount> createAccount({
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  }) async {
    try {
      final userId = _requireUserId();
      final nowIso = DateTime.now().toIso8601String();
      final id = _newNumericId();
      final data = <String, dynamic>{
        'user_id': userId,
        'name': name.trim(),
        'type': type.dbValue,
        'account_number': (accountNumber ?? '').trim().isEmpty
            ? null
            : accountNumber!.trim(),
        'balance': balance,
        'minimum_threshold': minimumThreshold,
        'is_active': isActive,
        'created_at': nowIso,
        'updated_at': nowIso,
      };

      await _accounts.doc(id).set(data);

      return CashAccount.fromMap(<String, dynamic>{
        ...data,
        'id': int.parse(id),
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<CashAccount> updateAccount({
    required int id,
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  }) async {
    try {
      final userId = _requireUserId();
      final docRef = _accounts.doc(id.toString());
      final snapshot = await docRef.get();
      final existing = snapshot.data();
      if (!snapshot.exists ||
          existing == null ||
          existing['user_id']?.toString() != userId) {
        throw const NotFoundFailure();
      }

      await docRef.update(<String, dynamic>{
        'name': name.trim(),
        'type': type.dbValue,
        'account_number': (accountNumber ?? '').trim().isEmpty
            ? null
            : accountNumber!.trim(),
        'balance': balance,
        'minimum_threshold': minimumThreshold,
        'is_active': isActive,
        'updated_at': DateTime.now().toIso8601String(),
      });

      final updated = await docRef.get();
      return CashAccount.fromMap(_mapFromDoc(updated));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteAccount(int id) async {
    try {
      final userId = _requireUserId();
      final docRef = _accounts.doc(id.toString());
      final snapshot = await docRef.get();
      final existing = snapshot.data();
      if (!snapshot.exists ||
          existing == null ||
          existing['user_id']?.toString() != userId) {
        return;
      }
      await docRef.delete();
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<List<AccountTransfer>> fetchTransfers({int limit = 25}) async {
    try {
      final userId = _requireUserId();
      final snapshot = await _transfers
          .where('user_id', isEqualTo: userId)
          .get();

      final transfers = snapshot.docs
          .map<AccountTransfer>(
            (doc) => AccountTransfer.fromMap(_mapFromDoc(doc)),
          )
          .toList(growable: false);
      transfers.sort((a, b) {
        final byDate = b.transferredAt.compareTo(a.transferredAt);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });
      return transfers.take(limit).toList(growable: false);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<AccountTransfer> transferBetweenAccounts({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? note,
  }) async {
    try {
      final userId = _requireUserId();
      if (amount <= 0) {
        throw const ValidationFailure(
          'Nominal transfer harus lebih dari Rp 0.',
        );
      }
      if (fromAccountId == toAccountId) {
        throw const ValidationFailure(
          'Akun asal dan akun tujuan tidak boleh sama.',
        );
      }

      final trimmedNote = (note ?? '').trim().isEmpty ? null : note!.trim();
      final now = DateTime.now();
      final nowIso = now.toIso8601String();
      final transferId = _newNumericId();
      final fromRef = _accounts.doc(fromAccountId.toString());
      final toRef = _accounts.doc(toAccountId.toString());
      final transferRef = _transfers.doc(transferId);
      final transferData = <String, dynamic>{
        'user_id': userId,
        'from_account_id': fromAccountId,
        'to_account_id': toAccountId,
        'amount': amount,
        'note': trimmedNote,
        'transferred_at': nowIso,
        'created_at': nowIso,
      };

      await _firestore.runTransaction((transaction) async {
        final fromSnapshot = await transaction.get(fromRef);
        final toSnapshot = await transaction.get(toRef);
        final fromData = fromSnapshot.data();
        final toData = toSnapshot.data();

        if (!fromSnapshot.exists ||
            fromData == null ||
            fromData['user_id']?.toString() != userId ||
            !toSnapshot.exists ||
            toData == null ||
            toData['user_id']?.toString() != userId) {
          throw const NotFoundFailure();
        }

        final fromBalance = _parseDouble(fromData['balance']);
        if (fromBalance - amount < 0) {
          throw const ValidationFailure('Saldo tidak mencukupi.');
        }
        final toBalance = _parseDouble(toData['balance']);

        transaction.update(fromRef, <String, dynamic>{
          'balance': fromBalance - amount,
          'updated_at': nowIso,
        });
        transaction.update(toRef, <String, dynamic>{
          'balance': toBalance + amount,
          'updated_at': nowIso,
        });
        transaction.set(transferRef, transferData);
      });

      return AccountTransfer.fromMap(<String, dynamic>{
        ...transferData,
        'id': int.parse(transferId),
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }
}

class UnconfiguredAccountsRepository implements AccountsRepository {
  const UnconfiguredAccountsRepository();

  @override
  Future<List<CashAccount>> fetchAccounts() async => const <CashAccount>[];

  @override
  Future<List<AccountTransfer>> fetchTransfers({int limit = 25}) async =>
      const <AccountTransfer>[];

  @override
  Future<CashAccount> createAccount({
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<CashAccount> updateAccount({
    required int id,
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<void> deleteAccount(int id) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<AccountTransfer> transferBetweenAccounts({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? note,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }
}
