import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Periode bulan & tahun aktif yang dipilih pada topbar shell.
class LedgerPeriod {
  const LedgerPeriod({required this.year, required this.month});

  final int year;
  final int month;

  LedgerPeriod previousMonth() {
    if (month == 1) return LedgerPeriod(year: year - 1, month: 12);
    return LedgerPeriod(year: year, month: month - 1);
  }

  LedgerPeriod nextMonth() {
    if (month == 12) return LedgerPeriod(year: year + 1, month: 1);
    return LedgerPeriod(year: year, month: month + 1);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LedgerPeriod && year == other.year && month == other.month;

  @override
  int get hashCode => Object.hash(year, month);
}

class LedgerPeriodNotifier extends Notifier<LedgerPeriod> {
  @override
  LedgerPeriod build() {
    final now = DateTime.now();
    return LedgerPeriod(year: now.year, month: now.month);
  }

  void goToPreviousMonth() => state = state.previousMonth();

  void goToNextMonth() => state = state.nextMonth();

  void setPeriod(int year, int month) {
    if (month >= 1 && month <= 12) {
      state = LedgerPeriod(year: year, month: month);
    }
  }
}

final ledgerPeriodProvider =
    NotifierProvider<LedgerPeriodNotifier, LedgerPeriod>(
  LedgerPeriodNotifier.new,
);
