import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/budget.dart';
import '../domain/budgets_repository.dart';

/// Implementasi [BudgetsRepository] berbasis Cloud Firestore (`budgets`).
class FirestoreBudgetsRepository implements BudgetsRepository {
  FirestoreBudgetsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _budgets =>
      _firestore.collection('budgets');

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

  Budget _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Budget.fromMap(
      _normalize(doc.data() ?? <String, dynamic>{}, doc.id),
    );
  }

  @override
  Future<List<Budget>> fetchBudgets({
    required int year,
    required int month,
  }) async {
    try {
      final userId = _requireUserId();
      final snapshot = await _budgets
          .where('user_id', isEqualTo: userId)
          .where('year', isEqualTo: year)
          .where('month', isEqualTo: month)
          .get();

      final budgets = snapshot.docs.map(_fromDoc).toList(growable: false);
      final sorted = List<Budget>.from(budgets)
        ..sort((a, b) => a.id.compareTo(b.id));
      return List<Budget>.unmodifiable(sorted);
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
      final nowIso = DateTime.now().toIso8601String();
      final docId = DateTime.now().microsecondsSinceEpoch.toString();
      final data = <String, dynamic>{
        'user_id': userId,
        'name': name.trim(),
        'category_id': categoryId,
        'limit_amount': limitAmount,
        'month': month,
        'year': year,
        'created_at': nowIso,
        'updated_at': nowIso,
      };
      final doc = _budgets.doc(docId);
      await doc.set(data);
      final snapshot = await doc.get();
      return _fromDoc(snapshot);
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
      final doc = _budgets.doc(id.toString());
      final snapshot = await doc.get();
      final data = snapshot.data();
      if (!snapshot.exists || data == null || data['user_id'] != userId) {
        throw const NotFoundFailure();
      }

      final updates = <String, dynamic>{
        'name': name.trim(),
        'category_id': categoryId,
        'limit_amount': limitAmount,
        'updated_at': DateTime.now().toIso8601String(),
      };
      await doc.update(updates);
      return Budget.fromMap(
        _normalize(<String, dynamic>{...data, ...updates}, doc.id),
      );
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteBudget(int id) async {
    try {
      final userId = _requireUserId();
      final doc = _budgets.doc(id.toString());
      final snapshot = await doc.get();
      final data = snapshot.data();
      if (!snapshot.exists || data == null || data['user_id'] != userId) {
        return;
      }
      await doc.delete();

      // Meniru `on delete set null` pada FK `budget_id` lama.
      final batch = _firestore.batch();
      var hasWrites = false;
      for (final collectionName in <String>['transactions', 'shopping_lists']) {
        final refs = await _firestore
            .collection(collectionName)
            .where('budget_id', isEqualTo: id)
            .get();
        for (final refDoc in refs.docs) {
          batch.update(refDoc.reference, <String, dynamic>{'budget_id': null});
          hasWrites = true;
        }
      }
      if (hasWrites) await batch.commit();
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
  }) async => const <Budget>[];

  @override
  Future<Budget> createBudget({
    required String name,
    int? categoryId,
    required double limitAmount,
    required int month,
    required int year,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<Budget> updateBudget({
    required int id,
    required String name,
    int? categoryId,
    required double limitAmount,
  }) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }

  @override
  Future<void> deleteBudget(int id) async {
    throw const AuthFailure('Konfigurasi Firebase belum aktif.');
  }
}
