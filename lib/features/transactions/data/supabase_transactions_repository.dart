import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/ledger_transaction.dart';
import '../domain/transactions_repository.dart';

/// Implementasi [TransactionsRepository] berbasis Supabase PostgREST + RPC atomik.
class SupabaseTransactionsRepository implements TransactionsRepository {
  SupabaseTransactionsRepository(this._client);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  static String _formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Future<List<TransactionCategory>> fetchCategories() async {
    try {
      final rows = await _client
          .from('categories')
          .select()
          .order('user_id', ascending: true, nullsFirst: true)
          .order('id', ascending: true);

      return rows
          .map<TransactionCategory>(
            (row) => TransactionCategory.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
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
      final row = await _client
          .from('categories')
          .insert(<String, dynamic>{
            'user_id': userId,
            'name': name.trim(),
            'type': type.dbValue,
            'icon': icon ?? 'receipt_long',
            'color': color ?? '#09090B',
          })
          .select()
          .single();

      return TransactionCategory.fromMap(Map<String, dynamic>.from(row));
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
      final row = await _client
          .from('categories')
          .update(<String, dynamic>{
            'name': name.trim(),
            'icon': ?icon,
            'color': ?color,
          })
          .eq('id', id)
          .eq('user_id', userId)
          .select()
          .single();

      return TransactionCategory.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteCustomCategory(int id) async {
    try {
      final userId = _requireUserId();
      await _client
          .from('categories')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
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
      final start = _formatDateOnly(DateTime(year, month, 1));
      final end = _formatDateOnly(DateTime(year, month + 1, 0));

      final rows = await _client
          .from('transactions')
          .select()
          .gte('transaction_date', start)
          .lte('transaction_date', end)
          .order('transaction_date', ascending: false)
          .order('id', ascending: false);

      return rows
          .map<LedgerTransaction>(
            (row) => LedgerTransaction.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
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
    TransactionSource source = TransactionSource.manual,
    String? referenceId,
  }) async {
    final effectiveBudgetId = type == TransactionType.expense ? budgetId : null;
    final trimmedDesc =
        (description ?? '').trim().isEmpty ? null : description!.trim();
    final baseParams = <String, dynamic>{
      'p_category_id': categoryId,
      'p_type': type.dbValue,
      'p_amount': amount,
      'p_transaction_date': _formatDateOnly(transactionDate),
      'p_description': trimmedDesc,
      'p_account_id': accountId,
      'p_source': source.dbValue,
      'p_reference_id': referenceId,
    };

    try {
      final result = await _client.rpc(
        'record_transaction_with_account',
        params: <String, dynamic>{
          ...baseParams,
          'p_budget_id': effectiveBudgetId,
        },
      );

      final data = Map<String, dynamic>.from(result as Map);
      final txMap = Map<String, dynamic>.from(data['transaction'] as Map);
      return LedgerTransaction.fromMap(txMap);
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202') {
        try {
          final fallbackResult = await _client.rpc(
            'record_transaction_with_account',
            params: baseParams,
          );
          final data = Map<String, dynamic>.from(fallbackResult as Map);
          final txMap = Map<String, dynamic>.from(data['transaction'] as Map);
          var tx = LedgerTransaction.fromMap(txMap);
          if (effectiveBudgetId != null) {
            final userId = _requireUserId();
            final updatedRow = await _client
                .from('transactions')
                .update(<String, dynamic>{'budget_id': effectiveBudgetId})
                .eq('id', tx.id)
                .eq('user_id', userId)
                .select()
                .single();
            tx = LedgerTransaction.fromMap(
              Map<String, dynamic>.from(updatedRow),
            );
          }
          return tx;
        } catch (fallbackError) {
          throw FailureMapper.fromException(fallbackError);
        }
      }
      throw FailureMapper.fromException(error);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<bool> transactionExistsWithReference({
    required TransactionSource source,
    required String referenceId,
  }) async {
    try {
      // RLS membatasi hasil ke transaksi milik pengguna saat ini.
      final rows = await _client
          .from('transactions')
          .select('id')
          .eq('source', source.dbValue)
          .eq('reference_id', referenceId)
          .limit(1);
      return rows.isNotEmpty;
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
    final effectiveBudgetId = type == TransactionType.expense ? budgetId : null;
    final trimmedDesc =
        (description ?? '').trim().isEmpty ? null : description!.trim();
    final baseParams = <String, dynamic>{
      'p_transaction_id': transactionId,
      'p_category_id': categoryId,
      'p_type': type.dbValue,
      'p_amount': amount,
      'p_transaction_date': _formatDateOnly(transactionDate),
      'p_description': trimmedDesc,
      'p_account_id': accountId,
    };

    try {
      final result = await _client.rpc(
        'update_transaction_with_account',
        params: <String, dynamic>{
          ...baseParams,
          'p_budget_id': effectiveBudgetId,
        },
      );

      final data = Map<String, dynamic>.from(result as Map);
      final txMap = Map<String, dynamic>.from(data['transaction'] as Map);
      return LedgerTransaction.fromMap(txMap);
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202') {
        try {
          final fallbackResult = await _client.rpc(
            'update_transaction_with_account',
            params: baseParams,
          );
          final data = Map<String, dynamic>.from(fallbackResult as Map);
          final txMap = Map<String, dynamic>.from(data['transaction'] as Map);
          var tx = LedgerTransaction.fromMap(txMap);
          try {
            final userId = _requireUserId();
            final updatedRow = await _client
                .from('transactions')
                .update(<String, dynamic>{'budget_id': effectiveBudgetId})
                .eq('id', tx.id)
                .eq('user_id', userId)
                .select()
                .single();
            tx = LedgerTransaction.fromMap(
              Map<String, dynamic>.from(updatedRow),
            );
          } on PostgrestException catch (colError) {
            if (effectiveBudgetId != null ||
                (colError.code != '42703' && colError.code != 'PGRST204')) {
              rethrow;
            }
          }
          return tx;
        } catch (fallbackError) {
          throw FailureMapper.fromException(fallbackError);
        }
      }
      throw FailureMapper.fromException(error);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteTransaction(int transactionId) async {
    try {
      await _client.rpc(
        'delete_transaction_with_account',
        params: <String, dynamic>{'p_transaction_id': transactionId},
      );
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
  }) async =>
      const <LedgerTransaction>[];

  @override
  Future<TransactionCategory> createCustomCategory({
    required String name,
    required TransactionType type,
    String? icon,
    String? color,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<TransactionCategory> updateCustomCategory({
    required int id,
    required String name,
    String? icon,
    String? color,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<void> deleteCustomCategory(int id) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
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
    TransactionSource source = TransactionSource.manual,
    String? referenceId,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<bool> transactionExistsWithReference({
    required TransactionSource source,
    required String referenceId,
  }) async =>
      false;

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
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<void> deleteTransaction(int transactionId) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }
}
