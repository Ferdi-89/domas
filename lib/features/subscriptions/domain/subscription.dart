import 'dart:math' as math;

import '../../transactions/domain/ledger_transaction.dart';

/// Siklus penagihan langganan berkala (`public.subscriptions.billing_cycle`).
enum BillingCycle {
  monthly('monthly', 'Bulanan'),
  weekly('weekly', 'Mingguan'),
  yearly('yearly', 'Tahunan');

  const BillingCycle(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static BillingCycle fromDb(String? value) {
    return BillingCycle.values.firstWhere(
      (c) => c.dbValue == value,
      orElse: () => BillingCycle.monthly,
    );
  }
}

/// Entitas langganan & tagihan berkala (`public.subscriptions`).
class Subscription {
  const Subscription({
    required this.id,
    required this.userId,
    required this.categoryId,
    this.accountId,
    required this.serviceName,
    required this.amount,
    this.billingCycle = BillingCycle.monthly,
    required this.dueDay,
    required this.nextDueDate,
    this.reminderDaysBefore = 3,
    this.isActive = true,
    this.lastPaidAt,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String userId;
  final int categoryId;
  final int? accountId;
  final String serviceName;
  final double amount;
  final BillingCycle billingCycle;
  final int dueDay;
  final DateTime nextDueDate;
  final int reminderDaysBefore;
  final bool isActive;
  final DateTime? lastPaidAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Estimasi beban bulanan agar siklus mingguan/tahunan dapat diagregasi setara.
  double get monthlyEquivalentAmount {
    return switch (billingCycle) {
      BillingCycle.monthly => amount,
      BillingCycle.weekly => amount * 4,
      BillingCycle.yearly => amount / 12,
    };
  }

  factory Subscription.fromMap(Map<String, dynamic> map) {
    return Subscription(
      id: (map['id'] as num).toInt(),
      userId: (map['user_id'] ?? '').toString(),
      categoryId: (map['category_id'] as num).toInt(),
      accountId: (map['account_id'] as num?)?.toInt(),
      serviceName: (map['service_name'] ?? '').toString(),
      amount: _parseDouble(map['amount']),
      billingCycle: BillingCycle.fromDb(map['billing_cycle'] as String?),
      dueDay: (map['due_day'] as num?)?.toInt() ?? 1,
      nextDueDate: DateTime.tryParse(
            (map['next_due_date'] ?? '').toString(),
          ) ??
          DateTime.now(),
      reminderDaysBefore:
          (map['reminder_days_before'] as num?)?.toInt() ?? 3,
      isActive: map['is_active'] as bool? ?? true,
      lastPaidAt: DateTime.tryParse((map['last_paid_at'] ?? '').toString()),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((map['updated_at'] ?? '').toString()),
    );
  }

  Subscription copyWith({
    int? id,
    String? userId,
    int? categoryId,
    int? accountId,
    bool clearAccountId = false,
    String? serviceName,
    double? amount,
    BillingCycle? billingCycle,
    int? dueDay,
    DateTime? nextDueDate,
    int? reminderDaysBefore,
    bool? isActive,
    DateTime? lastPaidAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Subscription(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      categoryId: categoryId ?? this.categoryId,
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      serviceName: serviceName ?? this.serviceName,
      amount: amount ?? this.amount,
      billingCycle: billingCycle ?? this.billingCycle,
      dueDay: dueDay ?? this.dueDay,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
      isActive: isActive ?? this.isActive,
      lastPaidAt: lastPaidAt ?? this.lastPaidAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Hasil RPC atomik `pay_subscription`.
class PaySubscriptionResult {
  const PaySubscriptionResult({
    required this.subscription,
    this.transaction,
    this.accountBalance,
  });

  final Subscription subscription;
  final LedgerTransaction? transaction;
  final double? accountBalance;
}

enum SubscriptionAlertLevel { normal, dueSoon, overdue, inactive }

class EvaluatedSubscription {
  const EvaluatedSubscription({
    required this.subscription,
    required this.daysUntilDue,
    required this.alertLevel,
    required this.paidThisMonth,
  });

  final Subscription subscription;
  final int daysUntilDue;
  final SubscriptionAlertLevel alertLevel;
  final bool paidThisMonth;

  bool get needsAttention =>
      alertLevel == SubscriptionAlertLevel.dueSoon ||
      alertLevel == SubscriptionAlertLevel.overdue;
}

class SubscriptionsSummary {
  const SubscriptionsSummary({
    required this.activeCount,
    required this.monthlyNormalizedTotal,
    required this.paidThisMonthCount,
    required this.paidThisMonthTotal,
    required this.alertEvaluations,
  });

  final int activeCount;
  final double monthlyNormalizedTotal;
  final int paidThisMonthCount;
  final double paidThisMonthTotal;
  final List<EvaluatedSubscription> alertEvaluations;

  int get dueAlertCount => alertEvaluations.length;
}

/// Evaluator domain murni untuk jatuh tempo H-3 (`UC-28` - `UC-34`)
/// dan kalkulasi tanggal siklus berikutnya (`next_due_date`) secara akurat.
class SubscriptionStatusEvaluator {
  const SubscriptionStatusEvaluator._();

  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static int daysUntilDue(Subscription sub, {DateTime? today}) {
    final ref = dateOnly(today ?? DateTime.now());
    final due = dateOnly(sub.nextDueDate);
    return due.difference(ref).inDays;
  }

  /// Sesuai aturan SQL: `CURRENT_DATE >= next_due_date - reminder_days_before`.
  static bool isDueSoonOrOverdue(Subscription sub, {DateTime? today}) {
    if (!sub.isActive) return false;
    return daysUntilDue(sub, today: today) <= sub.reminderDaysBefore;
  }

  static bool isPaidInMonth(Subscription sub, {DateTime? today}) {
    final paidAt = sub.lastPaidAt;
    if (paidAt == null) return false;
    final ref = today ?? DateTime.now();
    return paidAt.year == ref.year && paidAt.month == ref.month;
  }

  static EvaluatedSubscription evaluate(Subscription sub, {DateTime? today}) {
    final ref = dateOnly(today ?? DateTime.now());
    final days = daysUntilDue(sub, today: ref);
    final paidThisMonth = isPaidInMonth(sub, today: ref);

    final SubscriptionAlertLevel level;
    if (!sub.isActive) {
      level = SubscriptionAlertLevel.inactive;
    } else if (days < 0) {
      level = SubscriptionAlertLevel.overdue;
    } else if (days <= sub.reminderDaysBefore) {
      level = SubscriptionAlertLevel.dueSoon;
    } else {
      level = SubscriptionAlertLevel.normal;
    }

    return EvaluatedSubscription(
      subscription: sub,
      daysUntilDue: days,
      alertLevel: level,
      paidThisMonth: paidThisMonth,
    );
  }

  /// Menghitung `next_due_date` siklus berikutnya secara presisi,
  /// termasuk tanggal 29/30/31 dan tahun kabisat (`dueDay` dipertahankan).
  static DateTime advanceNextDueDate({
    required DateTime currentDueDate,
    required BillingCycle cycle,
    required int dueDay,
  }) {
    final normalized = dateOnly(currentDueDate);
    final safeDueDay = dueDay.clamp(1, 31);

    switch (cycle) {
      case BillingCycle.weekly:
        return normalized.add(const Duration(days: 7));
      case BillingCycle.monthly:
        var nextYear = normalized.year;
        var nextMonth = normalized.month + 1;
        if (nextMonth > 12) {
          nextYear += 1;
          nextMonth = 1;
        }
        final maxDay = daysInMonth(nextYear, nextMonth);
        return DateTime(nextYear, nextMonth, math.min(safeDueDay, maxDay));
      case BillingCycle.yearly:
        final nextYear = normalized.year + 1;
        final maxDay = daysInMonth(nextYear, normalized.month);
        return DateTime(
          nextYear,
          normalized.month,
          math.min(safeDueDay, maxDay),
        );
    }
  }

  static SubscriptionsSummary summarize(
    List<Subscription> subscriptions, {
    DateTime? today,
  }) {
    final ref = dateOnly(today ?? DateTime.now());
    final evaluations = subscriptions
        .map((s) => evaluate(s, today: ref))
        .toList(growable: false);

    final activeSubs = subscriptions.where((s) => s.isActive);
    final activeCount = activeSubs.length;
    final monthlyNormalizedTotal = activeSubs.fold<double>(
      0.0,
      (sum, s) => sum + s.monthlyEquivalentAmount,
    );

    final paidThisMonthItems = evaluations
        .where((e) => e.paidThisMonth)
        .toList(growable: false);
    final paidThisMonthTotal = paidThisMonthItems.fold<double>(
      0.0,
      (sum, e) => sum + e.subscription.amount,
    );

    final alerts = evaluations
        .where((e) => e.needsAttention)
        .toList(growable: false)
      ..sort((a, b) => a.daysUntilDue.compareTo(b.daysUntilDue));

    return SubscriptionsSummary(
      activeCount: activeCount,
      monthlyNormalizedTotal: monthlyNormalizedTotal,
      paidThisMonthCount: paidThisMonthItems.length,
      paidThisMonthTotal: paidThisMonthTotal,
      alertEvaluations: alerts,
    );
  }
}

double _parseDouble(Object? value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}
