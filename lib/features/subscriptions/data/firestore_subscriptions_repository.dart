import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/subscription.dart';
import '../domain/subscriptions_repository.dart';

/// Implementasi [SubscriptionsRepository] berbasis Cloud Firestore.
/// Pembayaran langganan (`paySubscription`) dijalankan dalam satu transaksi
/// Firestore, mengikuti logika RPC atomik lama.
class FirestoreSubscriptionsRepository implements SubscriptionsRepository {
  FirestoreSubscriptionsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _subscriptions =>
      _firestore.collection('subscriptions');

  CollectionReference<Map<String, dynamic>> get _transactions =>
      _firestore.collection('transactions');

  CollectionReference<Map<String, dynamic>> get _accounts =>
      _firestore.collection('accounts');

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

  bool _isOwnedBy(Map<String, dynamic>? data, String userId) {
    return data != null && data['user_id']?.toString() == userId;
  }

  String _formatDateOnly(DateTime d) {
    final normalized = SubscriptionStatusEvaluator.dateOnly(d);
    final m = normalized.month.toString().padLeft(2, '0');
    final day = normalized.day.toString().padLeft(2, '0');
    return '${normalized.year}-$m-$day';
  }

  @override
  Future<List<Subscription>> fetchSubscriptions() async {
    try {
      final userId = _requireUserId();
      final snapshot = await _subscriptions
          .where('user_id', isEqualTo: userId)
          .get();

      final subscriptions = snapshot.docs
          .map<Subscription>((doc) => Subscription.fromMap(_mapFromDoc(doc)))
          .toList(growable: false);
      // Mengikuti urutan lama: aktif lebih dulu, lalu jatuh tempo terdekat.
      subscriptions.sort((a, b) {
        if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
        final byDueDate = a.nextDueDate.compareTo(b.nextDueDate);
        return byDueDate != 0 ? byDueDate : a.id.compareTo(b.id);
      });
      return subscriptions;
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<Subscription> createSubscription({
    required String serviceName,
    required int categoryId,
    int? accountId,
    required double amount,
    required BillingCycle billingCycle,
    required int dueDay,
    required DateTime nextDueDate,
    int reminderDaysBefore = 3,
    bool isActive = true,
  }) async {
    try {
      final userId = _requireUserId();
      final nowIso = DateTime.now().toIso8601String();
      final id = _newNumericId();
      final data = <String, dynamic>{
        'user_id': userId,
        'category_id': categoryId,
        'account_id': accountId,
        'service_name': serviceName.trim(),
        'amount': amount,
        'billing_cycle': billingCycle.dbValue,
        'due_day': dueDay.clamp(1, 31),
        'next_due_date': _formatDateOnly(nextDueDate),
        'reminder_days_before': reminderDaysBefore,
        'is_active': isActive,
        'last_paid_at': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      };

      await _subscriptions.doc(id).set(data);

      return Subscription.fromMap(<String, dynamic>{
        ...data,
        'id': int.parse(id),
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<Subscription> updateSubscription({
    required int id,
    required String serviceName,
    required int categoryId,
    int? accountId,
    required double amount,
    required BillingCycle billingCycle,
    required int dueDay,
    required DateTime nextDueDate,
    int reminderDaysBefore = 3,
    bool isActive = true,
  }) async {
    try {
      final userId = _requireUserId();
      final docRef = _subscriptions.doc(id.toString());
      final snapshot = await docRef.get();
      if (!snapshot.exists || !_isOwnedBy(snapshot.data(), userId)) {
        throw const NotFoundFailure();
      }

      await docRef.update(<String, dynamic>{
        'category_id': categoryId,
        'account_id': accountId,
        'service_name': serviceName.trim(),
        'amount': amount,
        'billing_cycle': billingCycle.dbValue,
        'due_day': dueDay.clamp(1, 31),
        'next_due_date': _formatDateOnly(nextDueDate),
        'reminder_days_before': reminderDaysBefore,
        'is_active': isActive,
        'updated_at': DateTime.now().toIso8601String(),
      });

      final updated = await docRef.get();
      return Subscription.fromMap(_mapFromDoc(updated));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteSubscription(int id) async {
    try {
      final userId = _requireUserId();
      final docRef = _subscriptions.doc(id.toString());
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
  Future<PaySubscriptionResult> paySubscription({
    required int subscriptionId,
    int? accountId,
    DateTime? paidAt,
  }) async {
    try {
      final userId = _requireUserId();
      final subscriptionRef = _subscriptions.doc(subscriptionId.toString());
      final paymentTime = paidAt ?? DateTime.now();
      final paymentTimeIso = paymentTime.toUtc().toIso8601String();
      final nowIso = DateTime.now().toIso8601String();
      final transactionId = _newNumericId();
      final transactionRef = _transactions.doc(transactionId);

      PaySubscriptionResult? result;

      await _firestore.runTransaction((transaction) async {
        final subscriptionSnapshot = await transaction.get(subscriptionRef);
        final subscriptionData = subscriptionSnapshot.data();
        if (!subscriptionSnapshot.exists ||
            !_isOwnedBy(subscriptionData, userId)) {
          throw const NotFoundFailure();
        }
        final normalizedSub = _normalizeMap(subscriptionData!);
        final subscription = Subscription.fromMap(<String, dynamic>{
          ...normalizedSub,
          'id': int.tryParse(subscriptionSnapshot.id) ?? subscriptionId,
        });

        final effectiveAccountId = accountId ?? subscription.accountId;
        DocumentReference<Map<String, dynamic>>? accountRef;
        double? accountBalance;
        if (effectiveAccountId != null) {
          accountRef = _accounts.doc(effectiveAccountId.toString());
          final accountSnapshot = await transaction.get(accountRef);
          final accountData = accountSnapshot.data();
          if (!accountSnapshot.exists || !_isOwnedBy(accountData, userId)) {
            throw const NotFoundFailure();
          }
          accountBalance =
              _parseDouble(accountData!['balance']) - subscription.amount;
          if (accountBalance < 0) {
            throw const ValidationFailure('Saldo akun tidak mencukupi.');
          }
        }

        final nextDueDate = SubscriptionStatusEvaluator.advanceNextDueDate(
          currentDueDate: subscription.nextDueDate,
          cycle: subscription.billingCycle,
          dueDay: subscription.dueDay,
        );

        final updatedData = <String, dynamic>{
          ...normalizedSub,
          'next_due_date': _formatDateOnly(nextDueDate),
          'last_paid_at': paymentTimeIso,
          'updated_at': nowIso,
        };
        transaction.update(subscriptionRef, <String, dynamic>{
          'next_due_date': updatedData['next_due_date'],
          'last_paid_at': paymentTimeIso,
          'updated_at': nowIso,
        });

        final transactionData = <String, dynamic>{
          'user_id': userId,
          'category_id': subscription.categoryId,
          'account_id': effectiveAccountId,
          'budget_id': null,
          'type': TransactionType.expense.dbValue,
          'amount': subscription.amount,
          'transaction_date': _formatDateOnly(paymentTime),
          'description': 'Langganan: ${subscription.serviceName}',
          'source': TransactionSource.subscription.dbValue,
          'reference_id': subscriptionId.toString(),
          'created_at': paymentTimeIso,
          'updated_at': paymentTimeIso,
        };
        transaction.set(transactionRef, transactionData);

        if (accountRef != null && accountBalance != null) {
          transaction.update(accountRef, <String, dynamic>{
            'balance': accountBalance,
            'updated_at': nowIso,
          });
        }

        result = PaySubscriptionResult(
          subscription: Subscription.fromMap(<String, dynamic>{
            ...updatedData,
            'id': subscription.id,
          }),
          transaction: LedgerTransaction.fromMap(<String, dynamic>{
            ...transactionData,
            'id': int.parse(transactionId),
          }),
          accountBalance: accountBalance,
        );
      });

      return result!;
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }
}

class UnconfiguredSubscriptionsRepository implements SubscriptionsRepository {
  const UnconfiguredSubscriptionsRepository();

  @override
  Future<List<Subscription>> fetchSubscriptions() async =>
      const <Subscription>[];

  @override
  Future<Subscription> createSubscription({
    required String serviceName,
    required int categoryId,
    int? accountId,
    required double amount,
    required BillingCycle billingCycle,
    required int dueDay,
    required DateTime nextDueDate,
    int reminderDaysBefore = 3,
    bool isActive = true,
  }) {
    throw StateError('Firebase belum dikonfigurasi.');
  }

  @override
  Future<Subscription> updateSubscription({
    required int id,
    required String serviceName,
    required int categoryId,
    int? accountId,
    required double amount,
    required BillingCycle billingCycle,
    required int dueDay,
    required DateTime nextDueDate,
    int reminderDaysBefore = 3,
    bool isActive = true,
  }) {
    throw StateError('Firebase belum dikonfigurasi.');
  }

  @override
  Future<void> deleteSubscription(int id) {
    throw StateError('Firebase belum dikonfigurasi.');
  }

  @override
  Future<PaySubscriptionResult> paySubscription({
    required int subscriptionId,
    int? accountId,
    DateTime? paidAt,
  }) {
    throw StateError('Firebase belum dikonfigurasi.');
  }
}
