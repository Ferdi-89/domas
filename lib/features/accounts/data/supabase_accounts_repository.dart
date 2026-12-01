import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/accounts_repository.dart';
import '../domain/cash_account.dart';

/// Implementasi [AccountsRepository] menggunakan Supabase PostgREST + RPC atomik.
class SupabaseAccountsRepository implements AccountsRepository {
  SupabaseAccountsRepository(this._client);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  @override
  Future<List<CashAccount>> fetchAccounts() async {
    try {
      final rows = await _client
          .from('accounts')
          .select()
          .order('balance', ascending: false)
          .order('id', ascending: true);

      return rows
          .map<CashAccount>(
            (row) => CashAccount.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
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
      final row = await _client
          .from('accounts')
          .insert(<String, dynamic>{
            'user_id': userId,
            'name': name.trim(),
            'type': type.dbValue,
            'account_number':
                (accountNumber ?? '').trim().isEmpty ? null : accountNumber!.trim(),
            'balance': balance,
            'minimum_threshold': minimumThreshold,
            'is_active': isActive,
          })
          .select()
          .single();

      return CashAccount.fromMap(Map<String, dynamic>.from(row));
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
      final row = await _client
          .from('accounts')
          .update(<String, dynamic>{
            'name': name.trim(),
            'type': type.dbValue,
            'account_number':
                (accountNumber ?? '').trim().isEmpty ? null : accountNumber!.trim(),
            'balance': balance,
            'minimum_threshold': minimumThreshold,
            'is_active': isActive,
          })
          .eq('id', id)
          .eq('user_id', userId)
          .select()
          .single();

      return CashAccount.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteAccount(int id) async {
    try {
      final userId = _requireUserId();
      await _client
          .from('accounts')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<List<AccountTransfer>> fetchTransfers({int limit = 25}) async {
    try {
      final rows = await _client
          .from('account_transfers')
          .select()
          .order('transferred_at', ascending: false)
          .order('id', ascending: false)
          .limit(limit);

      return rows
          .map<AccountTransfer>(
            (row) => AccountTransfer.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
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
      final result = await _client.rpc(
        'transfer_between_accounts',
        params: <String, dynamic>{
          'p_from_account_id': fromAccountId,
          'p_to_account_id': toAccountId,
          'p_amount': amount,
          'p_note': (note ?? '').trim().isEmpty ? null : note!.trim(),
        },
      );

      final data = Map<String, dynamic>.from(result as Map);
      final transferMap = Map<String, dynamic>.from(data['transfer'] as Map);
      return AccountTransfer.fromMap(transferMap);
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
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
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
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<void> deleteAccount(int id) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<AccountTransfer> transferBetweenAccounts({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? note,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }
}
