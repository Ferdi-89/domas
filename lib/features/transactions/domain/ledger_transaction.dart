import '../../accounts/domain/cash_account.dart';

/// Tipe mutasi kas (`income` / `expense`).
enum TransactionType {
  expense('expense', 'Pengeluaran', 'PENGELUARAN'),
  income('income', 'Pemasukan', 'PEMASUKAN');

  const TransactionType(this.dbValue, this.label, this.upperLabel);

  final String dbValue;
  final String label;
  final String upperLabel;

  static TransactionType fromDb(String raw) {
    return raw == 'income' ? TransactionType.income : TransactionType.expense;
  }
}

/// Sumber pencatatan transaksi sesuai field `source` pada koleksi Firestore `transactions`.
enum TransactionSource {
  manual('manual', 'MANUAL'),
  shoppingList('shopping_list', 'BELANJA'),
  splitBill('split_bill', 'SPLIT BILL'),
  subscription('subscription', 'LANGGANAN');

  const TransactionSource(this.dbValue, this.badgeLabel);

  final String dbValue;
  final String badgeLabel;

  static TransactionSource fromDb(String raw) {
    return TransactionSource.values.firstWhere(
      (value) => value.dbValue == raw,
      orElse: () => TransactionSource.manual,
    );
  }
}

/// Entitas kategori transaksi (dokumen koleksi Firestore `categories`).
/// Jika `userId == null`, kategori adalah bawaan sistem dan tidak boleh diubah/dihapus.
class TransactionCategory {
  const TransactionCategory({
    required this.id,
    this.userId,
    required this.name,
    required this.type,
    this.icon,
    this.color,
    this.createdAt,
  });

  final int id;
  final String? userId;
  final String name;
  final TransactionType type;
  final String? icon;
  final String? color;
  final DateTime? createdAt;

  bool get isSystem => userId == null;

  factory TransactionCategory.fromMap(Map<String, dynamic> map) {
    return TransactionCategory(
      id: (map['id'] as num).toInt(),
      userId: map['user_id']?.toString(),
      name: (map['name'] ?? '').toString(),
      type: TransactionType.fromDb((map['type'] ?? 'expense').toString()),
      icon: map['icon']?.toString(),
      color: map['color']?.toString(),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
    );
  }
}

/// Entitas transaksi kas (dokumen koleksi Firestore `transactions`).
class LedgerTransaction {
  const LedgerTransaction({
    required this.id,
    required this.userId,
    required this.categoryId,
    this.accountId,
    this.budgetId,
    required this.type,
    required this.amount,
    required this.transactionDate,
    this.description,
    this.source = TransactionSource.manual,
    this.referenceId,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String userId;
  final int categoryId;
  final int? accountId;
  final int? budgetId;
  final TransactionType type;
  final double amount;
  final DateTime transactionDate;
  final String? description;
  final TransactionSource source;
  final String? referenceId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory LedgerTransaction.fromMap(Map<String, dynamic> map) {
    return LedgerTransaction(
      id: (map['id'] as num).toInt(),
      userId: (map['user_id'] ?? '').toString(),
      categoryId: (map['category_id'] as num).toInt(),
      accountId: (map['account_id'] as num?)?.toInt(),
      budgetId: (map['budget_id'] as num?)?.toInt(),
      type: TransactionType.fromDb((map['type'] ?? 'expense').toString()),
      amount: _parseDouble(map['amount']),
      transactionDate:
          DateTime.tryParse((map['transaction_date'] ?? '').toString()) ??
              DateTime.now(),
      description: map['description']?.toString(),
      source: TransactionSource.fromDb((map['source'] ?? 'manual').toString()),
      referenceId: map['reference_id']?.toString(),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((map['updated_at'] ?? '').toString()),
    );
  }

  LedgerTransaction copyWith({
    int? id,
    String? userId,
    int? categoryId,
    int? accountId,
    bool clearAccountId = false,
    int? budgetId,
    bool clearBudgetId = false,
    TransactionType? type,
    double? amount,
    DateTime? transactionDate,
    String? description,
    TransactionSource? source,
    String? referenceId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LedgerTransaction(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      categoryId: categoryId ?? this.categoryId,
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      budgetId: clearBudgetId ? null : (budgetId ?? this.budgetId),
      type: type ?? this.type,
      amount: amount ?? this.amount,
      transactionDate: transactionDate ?? this.transactionDate,
      description: description ?? this.description,
      source: source ?? this.source,
      referenceId: referenceId ?? this.referenceId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static double _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }
}

/// Ringkasan total pemasukan, pengeluaran, dan arus kas bersih.
class TransactionSummary {
  const TransactionSummary({
    required this.totalIncome,
    required this.totalExpense,
    required this.count,
  });

  final double totalIncome;
  final double totalExpense;
  final int count;

  double get netCashflow => totalIncome - totalExpense;
}

/// Kalkulator dan validator domain murni untuk transaksi kas (`UC-04` - `UC-08`).
class TransactionCalculator {
  const TransactionCalculator._();

  static TransactionSummary summarize(List<LedgerTransaction> transactions) {
    double income = 0;
    double expense = 0;

    for (final tx in transactions) {
      if (tx.type == TransactionType.income) {
        income += tx.amount;
      } else {
        expense += tx.amount;
      }
    }

    return TransactionSummary(
      totalIncome: income,
      totalExpense: expense,
      count: transactions.length,
    );
  }

  static List<LedgerTransaction> filter({
    required List<LedgerTransaction> transactions,
    TransactionType? type,
    int? categoryId,
    int? accountId,
    int? budgetId,
    String searchQuery = '',
    Map<int, TransactionCategory> categoriesById = const {},
    Map<int, CashAccount> accountsById = const {},
  }) {
    final query = searchQuery.trim().toLowerCase();

    return transactions.where((tx) {
      if (type != null && tx.type != type) return false;
      if (categoryId != null && tx.categoryId != categoryId) return false;
      if (accountId != null && tx.accountId != accountId) return false;
      if (budgetId != null && tx.budgetId != budgetId) return false;

      if (query.isNotEmpty) {
        final desc = (tx.description ?? '').toLowerCase();
        final catName = (categoriesById[tx.categoryId]?.name ?? '').toLowerCase();
        final accName = tx.accountId != null
            ? (accountsById[tx.accountId!]?.name ?? '').toLowerCase()
            : '';
        if (!desc.contains(query) &&
            !catName.contains(query) &&
            !accName.contains(query)) {
          return false;
        }
      }

      return true;
    }).toList(growable: false);
  }

  /// Validasi input transaksi sebelum dikirim ke Firestore.
  static String? validateTransactionInput({
    required TransactionType type,
    required double amount,
    required TransactionCategory? category,
    CashAccount? account,
  }) {
    if (amount <= 0) {
      return 'Nominal transaksi harus lebih besar dari Rp 0.';
    }
    if (category == null) {
      return 'Pilih kategori transaksi terlebih dahulu.';
    }
    if (category.type != type) {
      return 'Tipe kategori "${category.name}" tidak sesuai dengan ${type.label}.';
    }
    if (account != null) {
      if (!account.isActive) {
        return 'Akun "${account.name}" sedang nonaktif.';
      }
      if (type == TransactionType.expense && account.balance < amount) {
        return 'Saldo pada ${account.name} tidak mencukupi untuk pengeluaran ini.';
      }
    }
    return null;
  }
}
