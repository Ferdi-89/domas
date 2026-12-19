import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/budget.dart';
import '../domain/budgets_repository.dart';

/// Implementasi [BudgetsRepository] berbasis Supabase PostgREST (`public.budgets`).
class SupabaseBudgetsRepository implements BudgetsRepository {
  SupabaseBudgetsRepository(this._client);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  @override
  Future<List<Budget>> fetchBudgets({
    required int year,
    required int month,
  }) async {
    try {
      final rows = await _client
          .from('budgets')
          .select()
          .eq('year', year)
          .eq('month', month)
          .order('id', ascending: true);

      return rows
          .map<Budget>((row) => Budget.fromMap(Map<String, dynamic>.from(row)))
          .toList(growable: false);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<Budget> createBudget({
    required String name,
    int? categoryId,
    required double limitAmount,
    required int month,
    required int year,
  }) async {
    try {
      final userId = _requireUserId();
      final row = await _client
          .from('budgets')
          .insert(<String, dynamic>{
            'user_id': userId,
            'name': name.trim(),
            'category_id': categoryId,
            'limit_amount': limitAmount,
            'month': month,
            'year': year,
          })
          .select()
          .single();

      return Budget.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<Budget> updateBudget({
    required int id,
    required String name,
    int? categoryId,
    required double limitAmount,
  }) async {
    try {
      final userId = _requireUserId();
      final row = await _client
          .from('budgets')
          .update(<String, dynamic>{
            'name': name.trim(),
            'category_id': categoryId,
            'limit_amount': limitAmount,
          })
          .eq('id', id)
          .eq('user_id', userId)
          .select()
          .single();

      return Budget.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteBudget(int id) async {
    try {
      final userId = _requireUserId();
      await _client
          .from('budgets')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }
}

class UnconfiguredBudgetsRepository implements BudgetsRepository {
  const UnconfiguredBudgetsRepository();

  @override
  Future<List<Budget>> fetchBudgets({
    required int year,
    required int month,
  }) async =>
      const <Budget>[];

  @override
  Future<Budget> createBudget({
    required String name,
    int? categoryId,
    required double limitAmount,
    required int month,
    required int year,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<Budget> updateBudget({
    required int id,
    required String name,
    int? categoryId,
    required double limitAmount,
  }) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }

  @override
  Future<void> deleteBudget(int id) async {
    throw const AuthFailure('Konfigurasi Supabase belum aktif.');
  }
}
