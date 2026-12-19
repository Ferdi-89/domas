import '../../transactions/domain/ledger_transaction.dart';

/// Status ambang batas pemakaian anggaran (`UC-13`, `UC-14`).
enum BudgetStatus {
  safe('AMAN'),
  warning('WASPADA'),
  overbudget('OVERBUDGET');

  const BudgetStatus(this.label);

  final String label;
}

/// Entitas pagu anggaran bulanan (`public.budgets`).
class Budget {
  const Budget({
    required this.id,
    required this.userId,
    this.name = '',
    this.categoryId,
    required this.limitAmount,
    required this.month,
    required this.year,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String userId;
  final String name;
  final int? categoryId;
  final double limitAmount;
  final int month;
  final int year;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String displayName(Map<int, TransactionCategory> categoriesById) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (categoryId != null) {
      return categoriesById[categoryId!]?.name ?? 'Kategori #$categoryId';
    }
    return 'Anggaran #$id';
  }

  factory Budget.fromMap(Map<String, dynamic> map) {
    return Budget(
      id: (map['id'] as num).toInt(),
      userId: (map['user_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      categoryId: (map['category_id'] as num?)?.toInt(),
      limitAmount: _parseDouble(map['limit_amount']),
      month: (map['month'] as num).toInt(),
      year: (map['year'] as num).toInt(),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((map['updated_at'] ?? '').toString()),
    );
  }

  Budget copyWith({
    int? id,
    String? userId,
    String? name,
    int? categoryId,
    bool clearCategoryId = false,
    double? limitAmount,
    int? month,
    int? year,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Budget(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      limitAmount: limitAmount ?? this.limitAmount,
      month: month ?? this.month,
      year: year ?? this.year,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static double _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }
}

/// Hasil evaluasi pemakaian satu budget terhadap transaksi aktual.
class BudgetEvaluation {
  const BudgetEvaluation({
    required this.budget,
    required this.spentAmount,
    required this.ratio,
    required this.remainingAmount,
    required this.status,
    this.transactionCount = 0,
  });

  final Budget budget;
  final double spentAmount;
  final double ratio;
  final double remainingAmount;
  final BudgetStatus status;
  final int transactionCount;

  int get percentageRounded => (ratio * 100).round();

  double get overagePercentage =>
      ratio > 1.0 ? ((ratio - 1.0) * 100) : 0.0;
}

/// Ringkasan agregat seluruh budget pada periode aktif.
class BudgetsPeriodSummary {
  const BudgetsPeriodSummary({
    required this.totalLimit,
    required this.totalSpent,
    required this.evaluations,
  });

  final double totalLimit;
  final double totalSpent;
  final List<BudgetEvaluation> evaluations;

  double get totalRemaining => totalLimit - totalSpent;

  double get overallRatio => totalLimit > 0 ? totalSpent / totalLimit : 0.0;

  List<BudgetEvaluation> get alertEvaluations => evaluations
      .where((e) => e.status != BudgetStatus.safe)
      .toList(growable: false);

  List<BudgetEvaluation> get overbudgetEvaluations => evaluations
      .where((e) => e.status == BudgetStatus.overbudget)
      .toList(growable: false);
}

/// Pratinjau dampak pencatatan transaksi pengeluaran terhadap budget kategori.
class BudgetImpactPreview {
  const BudgetImpactPreview({
    required this.before,
    required this.after,
  });

  final BudgetEvaluation before;
  final BudgetEvaluation after;

  bool get triggersOverbudgetWarning =>
      after.status == BudgetStatus.overbudget &&
      after.spentAmount > before.spentAmount;

  bool get triggersApproachingWarning =>
      after.status == BudgetStatus.warning &&
      before.status == BudgetStatus.safe;
}
