import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/subscription.dart';
import '../domain/subscriptions_repository.dart';

/// Implementasi [SubscriptionsRepository] berbasis Supabase PostgREST + RPC atomik `pay_subscription`.
class SupabaseSubscriptionsRepository implements SubscriptionsRepository {
  SupabaseSubscriptionsRepository(this._client);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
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
      final rows = await _client
          .from('subscriptions')
          .select()
          .order('is_active', ascending: false)
          .order('next_due_date', ascending: true);

      return rows
          .map<Subscription>(
            (row) => Subscription.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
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
      final row = await _client
          .from('subscriptions')
          .insert(<String, dynamic>{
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
          })
          .select()
          .single();

      return Subscription.fromMap(Map<String, dynamic>.from(row));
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
      final row = await _client
          .from('subscriptions')
          .update(<String, dynamic>{
            'category_id': categoryId,
            'account_id': accountId,
            'service_name': serviceName.trim(),
            'amount': amount,
            'billing_cycle': billingCycle.dbValue,
            'due_day': dueDay.clamp(1, 31),
            'next_due_date': _formatDateOnly(nextDueDate),
            'reminder_days_before': reminderDaysBefore,
            'is_active': isActive,
          })
          .eq('id', id)
          .select()
          .single();

      return Subscription.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteSubscription(int id) async {
    try {
      await _client.from('subscriptions').delete().eq('id', id);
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
      final response = await _client.rpc(
        'pay_subscription',
        params: <String, dynamic>{
          'p_subscription_id': subscriptionId,
          'p_account_id': ?accountId,
          'p_paid_at': ?paidAt?.toUtc().toIso8601String(),
        },
      );

      if (response is Map) {
        final payload = Map<String, dynamic>.from(response);
        final subMap = payload['subscription'] is Map
            ? Map<String, dynamic>.from(payload['subscription'] as Map)
            : null;
        final txMap = payload['transaction'] is Map
            ? Map<String, dynamic>.from(payload['transaction'] as Map)
            : null;

        final sub = subMap != null
            ? Subscription.fromMap(subMap)
            : await _fetchSingle(subscriptionId);

        return PaySubscriptionResult(
          subscription: sub,
          transaction: txMap != null ? LedgerTransaction.fromMap(txMap) : null,
          accountBalance: (payload['account_balance'] as num?)?.toDouble(),
        );
      }

      return PaySubscriptionResult(
        subscription: await _fetchSingle(subscriptionId),
      );
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  Future<Subscription> _fetchSingle(int id) async {
    final row = await _client
        .from('subscriptions')
        .select()
        .eq('id', id)
        .single();
    return Subscription.fromMap(Map<String, dynamic>.from(row));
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
    throw StateError('Supabase belum dikonfigurasi.');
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
    throw StateError('Supabase belum dikonfigurasi.');
  }

  @override
  Future<void> deleteSubscription(int id) {
    throw StateError('Supabase belum dikonfigurasi.');
  }

  @override
  Future<PaySubscriptionResult> paySubscription({
    required int subscriptionId,
    int? accountId,
    DateTime? paidAt,
  }) {
    throw StateError('Supabase belum dikonfigurasi.');
  }
}
