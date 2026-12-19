import 'ledger_transaction.dart';

/// Kontrak repositori untuk Kategori dan Transaksi Kas (`UC-04` - `UC-08`).
abstract interface class TransactionsRepository {
  Future<List<TransactionCategory>> fetchCategories();

  Future<TransactionCategory> createCustomCategory({
    required String name,
    required TransactionType type,
    String? icon,
    String? color,
  });

  Future<TransactionCategory> updateCustomCategory({
    required int id,
    required String name,
    String? icon,
    String? color,
  });

  Future<void> deleteCustomCategory(int id);

  Future<List<LedgerTransaction>> fetchTransactions({
    required int year,
    required int month,
  });

  Future<LedgerTransaction> recordTransaction({
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  });

  Future<LedgerTransaction> updateTransaction({
    required int transactionId,
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  });

  Future<void> deleteTransaction(int transactionId);
}
