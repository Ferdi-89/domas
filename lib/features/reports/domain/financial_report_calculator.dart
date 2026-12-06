import '../../../core/utils/formatters.dart';
import '../../accounts/domain/cash_account.dart';
import '../../transactions/domain/ledger_transaction.dart';

/// Bucket arus kas mingguan M1–M4 untuk Chart 01 (`05_langganan_laporan`).
class WeeklyCashflowBucket {
  const WeeklyCashflowBucket({
    required this.weekIndex,
    required this.label,
    required this.income,
    required this.expense,
  });

  final int weekIndex;
  final String label;
  final double income;
  final double expense;
}

/// Baris peringkat porsi pengeluaran per kategori untuk Chart 02 (`05_langganan_laporan`).
class CategoryBreakdownRow {
  const CategoryBreakdownRow({
    required this.rank,
    required this.categoryId,
    required this.categoryName,
    this.colorHex,
    required this.amount,
    required this.percentage,
    required this.previousAmount,
    this.deltaPercent,
  });

  final int rank;
  final int categoryId;
  final String categoryName;
  final String? colorHex;
  final double amount;
  final double percentage;
  final double previousAmount;

  /// Persentase perubahan vs periode sebelumnya (`null` jika periode lalu = 0 & kini > 0).
  final double? deltaPercent;

  int get percentageRounded => (percentage * 100).round();
}

/// Hasil kalkulasi lengkap Laporan Keuangan untuk rentang tanggal tertentu (`UC-35`).
class FinancialReportData {
  const FinancialReportData({
    required this.startDate,
    required this.endDate,
    required this.totalIncome,
    required this.totalExpense,
    required this.netSurplus,
    required this.savingsRatio,
    required this.averageWeeklyExpense,
    required this.weeklyBuckets,
    required this.categoryBreakdowns,
    required this.transactionsInRange,
  });

  final DateTime startDate;
  final DateTime endDate;
  final double totalIncome;
  final double totalExpense;
  final double netSurplus;
  final double savingsRatio;
  final double averageWeeklyExpense;
  final List<WeeklyCashflowBucket> weeklyBuckets;
  final List<CategoryBreakdownRow> categoryBreakdowns;
  final List<LedgerTransaction> transactionsInRange;
}

/// Pure Domain Calculator untuk Laporan Keuangan Bulanan/Rentang & Ekspor CSV (`UC-35`).
class FinancialReportCalculator {
  const FinancialReportCalculator._();

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static ({DateTime prevStart, DateTime prevEnd}) previousPeriodRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate);
    final lastDayOfStartMonth = DateTime(start.year, start.month + 1, 0).day;

    if (start.day == 1 &&
        start.year == end.year &&
        start.month == end.month &&
        end.day == lastDayOfStartMonth) {
      var prevYear = start.year;
      var prevMonth = start.month - 1;
      if (prevMonth < 1) {
        prevYear -= 1;
        prevMonth = 12;
      }
      final prevLastDay = DateTime(prevYear, prevMonth + 1, 0).day;
      return (
        prevStart: DateTime(prevYear, prevMonth, 1),
        prevEnd: DateTime(prevYear, prevMonth, prevLastDay),
      );
    }

    final spanDays = end.difference(start).inDays + 1;
    final prevEnd = start.subtract(const Duration(days: 1));
    final prevStart = prevEnd.subtract(Duration(days: spanDays - 1));
    return (prevStart: prevStart, prevEnd: prevEnd);
  }

  static FinancialReportData compute({
    required List<LedgerTransaction> transactions,
    required Map<int, TransactionCategory> categoriesById,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate);
    final prev = previousPeriodRange(start, end);

    final inRange = <LedgerTransaction>[];
    final prevExpenseByCat = <int, double>{};

    for (final tx in transactions) {
      final d = _dateOnly(tx.transactionDate);
      if (!d.isBefore(start) && !d.isAfter(end)) {
        inRange.add(tx);
      } else if (tx.type == TransactionType.expense &&
          !d.isBefore(prev.prevStart) &&
          !d.isAfter(prev.prevEnd)) {
        prevExpenseByCat[tx.categoryId] =
            (prevExpenseByCat[tx.categoryId] ?? 0) + tx.amount;
      }
    }

    var totalIncome = 0.0;
    var totalExpense = 0.0;
    final weekIncome = List<double>.filled(4, 0.0);
    final weekExpense = List<double>.filled(4, 0.0);
    final expenseByCat = <int, double>{};

    final totalDays = end.difference(start).inDays + 1;
    final isSingleMonthRange =
        start.year == end.year && start.month == end.month && start.day == 1;

    for (final tx in inRange) {
      final d = _dateOnly(tx.transactionDate);
      final int bucketIndex;
      if (isSingleMonthRange) {
        if (d.day <= 7) {
          bucketIndex = 0;
        } else if (d.day <= 14) {
          bucketIndex = 1;
        } else if (d.day <= 21) {
          bucketIndex = 2;
        } else {
          bucketIndex = 3;
        }
      } else {
        final offset = d.difference(start).inDays;
        bucketIndex = ((offset * 4) ~/ (totalDays > 0 ? totalDays : 1))
            .clamp(0, 3);
      }

      if (tx.type == TransactionType.income) {
        totalIncome += tx.amount;
        weekIncome[bucketIndex] += tx.amount;
      } else {
        totalExpense += tx.amount;
        weekExpense[bucketIndex] += tx.amount;
        expenseByCat[tx.categoryId] =
            (expenseByCat[tx.categoryId] ?? 0) + tx.amount;
      }
    }

    final netSurplus = totalIncome - totalExpense;
    final savingsRatio = totalIncome > 0
        ? (netSurplus / totalIncome).clamp(-9.99, 1.0)
        : 0.0;
    final averageWeeklyExpense = totalExpense / 4.0;

    final weeklyBuckets = List<WeeklyCashflowBucket>.generate(
      4,
      (i) => WeeklyCashflowBucket(
        weekIndex: i + 1,
        label: 'M${i + 1}',
        income: weekIncome[i],
        expense: weekExpense[i],
      ),
      growable: false,
    );

    final sortedCats = expenseByCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final categoryBreakdowns = <CategoryBreakdownRow>[];
    for (var i = 0; i < sortedCats.length; i++) {
      final entry = sortedCats[i];
      final cat = categoriesById[entry.key];
      final prevAmount = prevExpenseByCat[entry.key] ?? 0.0;
      final double? deltaPct;
      if (prevAmount > 0) {
        deltaPct = ((entry.value - prevAmount) / prevAmount) * 100.0;
      } else {
        deltaPct = null;
      }

      categoryBreakdowns.add(
        CategoryBreakdownRow(
          rank: i + 1,
          categoryId: entry.key,
          categoryName: cat?.name ?? 'Kategori #${entry.key}',
          colorHex: cat?.color,
          amount: entry.value,
          percentage: totalExpense > 0 ? (entry.value / totalExpense) : 0.0,
          previousAmount: prevAmount,
          deltaPercent: deltaPct,
        ),
      );
    }

    return FinancialReportData(
      startDate: start,
      endDate: end,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      netSurplus: netSurplus,
      savingsRatio: savingsRatio,
      averageWeeklyExpense: averageWeeklyExpense,
      weeklyBuckets: weeklyBuckets,
      categoryBreakdowns: categoryBreakdowns,
      transactionsInRange: List<LedgerTransaction>.unmodifiable(inRange),
    );
  }

  /// Menghasilkan isi berkas CSV ringkasan laporan + daftar transaksi dalam rentang.
  static String generateCsv({
    required FinancialReportData report,
    required Map<int, TransactionCategory> categoriesById,
    required Map<int, CashAccount> accountsById,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('LAPORAN KEUANGAN INISIATOR');
    buffer.writeln(
      'Periode,${_escapeCsv('${DateFormatter.formatShort(report.startDate)} - ${DateFormatter.formatShort(report.endDate)}')}',
    );
    buffer.writeln('Total Pemasukan,${report.totalIncome.round()}');
    buffer.writeln('Total Pengeluaran,${report.totalExpense.round()}');
    buffer.writeln('Surplus Bersih,${report.netSurplus.round()}');
    buffer.writeln(
      'Rasio Tabungan (%),${(report.savingsRatio * 100).toStringAsFixed(1)}',
    );
    buffer.writeln();

    buffer.writeln('RINGKASAN PER KATEGORI PENGELUARAN');
    buffer.writeln('Peringkat,Kategori,Porsi (%),Nominal,Periode Sebelumnya');
    for (final row in report.categoryBreakdowns) {
      buffer.writeln(
        '#${row.rank},${_escapeCsv(row.categoryName)},${(row.percentage * 100).toStringAsFixed(1)},${row.amount.round()},${row.previousAmount.round()}',
      );
    }
    buffer.writeln();

    buffer.writeln('DAFTAR TRANSAKSI PERIODE');
    buffer.writeln('Tanggal,Tipe,Kategori,Akun Kas,Sumber,Nominal,Catatan');
    for (final tx in report.transactionsInRange) {
      final dateStr =
          '${tx.transactionDate.year}-${tx.transactionDate.month.toString().padLeft(2, '0')}-${tx.transactionDate.day.toString().padLeft(2, '0')}';
      final catName = categoriesById[tx.categoryId]?.name ?? 'Kategori #${tx.categoryId}';
      final accName = tx.accountId != null
          ? (accountsById[tx.accountId!]?.name ?? '-')
          : '-';
      buffer.writeln(
        [
          dateStr,
          tx.type.label,
          _escapeCsv(catName),
          _escapeCsv(accName),
          tx.source.badgeLabel,
          tx.amount.round().toString(),
          _escapeCsv(tx.description ?? ''),
        ].join(','),
      );
    }

    return buffer.toString();
  }

  static String _escapeCsv(String value) {
    final sanitized = value.replaceAll('\r', ' ').replaceAll('\n', ' ');
    if (sanitized.contains(',') || sanitized.contains('"')) {
      return '"${sanitized.replaceAll('"', '""')}"';
    }
    return sanitized;
  }
}
