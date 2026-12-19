import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/period_provider.dart';
import '../../auth/application/auth_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/financial_report_calculator.dart';

class MonthlyTrendPoint {
  const MonthlyTrendPoint({
    required this.year,
    required this.month,
    required this.income,
    required this.expense,
  });

  final int year;
  final int month;
  final double income;
  final double expense;
}

class ReportDateRange {
  const ReportDateRange({
    required this.startDate,
    required this.endDate,
  });

  final DateTime startDate;
  final DateTime endDate;

  factory ReportDateRange.forMonth(int year, int month) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return ReportDateRange(
      startDate: DateTime(year, month, 1),
      endDate: DateTime(year, month, lastDay),
    );
  }
}

class ReportDateRangeNotifier extends Notifier<ReportDateRange> {
  @override
  ReportDateRange build() {
    final period = ref.watch(ledgerPeriodProvider);
    return ReportDateRange.forMonth(period.year, period.month);
  }

  void setCustomRange(DateTime start, DateTime end) {
    final normStart = DateTime(start.year, start.month, start.day);
    final normEnd = DateTime(end.year, end.month, end.day);
    if (normEnd.isBefore(normStart)) {
      state = ReportDateRange(startDate: normEnd, endDate: normStart);
    } else {
      state = ReportDateRange(startDate: normStart, endDate: normEnd);
    }
  }

  void setMonth(int year, int month) {
    if (month >= 1 && month <= 12) {
      state = ReportDateRange.forMonth(year, month);
    }
  }

  void shiftMonth(int delta) {
    var year = state.startDate.year;
    var month = state.startDate.month + delta;
    while (month < 1) {
      year -= 1;
      month += 12;
    }
    while (month > 12) {
      year += 1;
      month -= 12;
    }
    state = ReportDateRange.forMonth(year, month);
  }
}

final reportDateRangeProvider =
    NotifierProvider<ReportDateRangeNotifier, ReportDateRange>(
  ReportDateRangeNotifier.new,
);

/// Memuat transaksi yang mencakup periode laporan beserta periode pembanding sebelumnya
/// agar grafik & perbandingan `VS BLN LALU` (`UC-35`) akurat meski melintasi batas bulan.
final reportTransactionsProvider =
    FutureProvider<List<LedgerTransaction>>((ref) async {
  final user = ref.watch(authControllerProvider.select((s) => s.user));
  if (user == null) return const <LedgerTransaction>[];

  final range = ref.watch(reportDateRangeProvider);
  // Ikut bereaksi ketika transaksi baru dicatat/diubah/dibayar.
  ref.watch(transactionsControllerProvider.select((s) => s.transactions));
  final repo = ref.read(transactionsRepositoryProvider);

  final prev = FinancialReportCalculator.previousPeriodRange(
    range.startDate,
    range.endDate,
  );

  final monthsToFetch = <({int year, int month})>[];
  var cursor = DateTime(prev.prevStart.year, prev.prevStart.month, 1);
  final endMonth = DateTime(range.endDate.year, range.endDate.month, 1);
  while (!cursor.isAfter(endMonth)) {
    monthsToFetch.add((year: cursor.year, month: cursor.month));
    cursor = cursor.month == 12
        ? DateTime(cursor.year + 1, 1, 1)
        : DateTime(cursor.year, cursor.month + 1, 1);
  }

  final buckets = await Future.wait(
    monthsToFetch.map(
      (m) => repo.fetchTransactions(year: m.year, month: m.month),
    ),
  );

  final seenIds = <int>{};
  final merged = <LedgerTransaction>[];
  for (final list in buckets) {
    for (final tx in list) {
      if (seenIds.add(tx.id)) {
        merged.add(tx);
      }
    }
  }
  return merged;
});

/// Memuat tren pemasukan & pengeluaran 6 bulan terakhir hingga bulan akhir [reportDateRangeProvider].
final sixMonthTrendProvider =
    FutureProvider<List<MonthlyTrendPoint>>((ref) async {
  final user = ref.watch(authControllerProvider.select((s) => s.user));
  if (user == null) return const <MonthlyTrendPoint>[];

  final range = ref.watch(reportDateRangeProvider);
  ref.watch(transactionsControllerProvider.select((s) => s.transactions));
  final repo = ref.read(transactionsRepositoryProvider);

  final months = <({int year, int month})>[];
  for (var i = 5; i >= 0; i--) {
    final dt = DateTime(range.endDate.year, range.endDate.month - i, 1);
    months.add((year: dt.year, month: dt.month));
  }

  final buckets = await Future.wait(
    months.map((m) => repo.fetchTransactions(year: m.year, month: m.month)),
  );

  final result = <MonthlyTrendPoint>[];
  for (var i = 0; i < months.length; i++) {
    final m = months[i];
    final txs = buckets[i];
    var inc = 0.0;
    var exp = 0.0;
    for (final tx in txs) {
      if (tx.transactionDate.year == m.year &&
          tx.transactionDate.month == m.month) {
        if (tx.type == TransactionType.income) {
          inc += tx.amount;
        } else {
          exp += tx.amount;
        }
      }
    }
    result.add(
      MonthlyTrendPoint(
        year: m.year,
        month: m.month,
        income: inc,
        expense: exp,
      ),
    );
  }
  return result;
});

/// Menghitung data analitik laporan keuangan (`UC-35`) real-time.
final financialReportDataProvider =
    Provider<AsyncValue<FinancialReportData>>((ref) {
  final range = ref.watch(reportDateRangeProvider);
  final categoriesById = ref.watch(
    transactionsControllerProvider.select((s) => s.categoriesById),
  );
  final txAsync = ref.watch(reportTransactionsProvider);

  return txAsync.whenData(
    (transactions) => FinancialReportCalculator.compute(
      transactions: transactions,
      categoriesById: categoriesById,
      startDate: range.startDate,
      endDate: range.endDate,
    ),
  );
});
