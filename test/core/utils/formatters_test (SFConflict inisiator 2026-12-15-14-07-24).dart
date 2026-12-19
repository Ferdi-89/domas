import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/core/utils/formatters.dart';

void main() {
  group('CurrencyFormatter', () {
    test('formats IDR integer amounts accurately', () {
      expect(CurrencyFormatter.formatIdr(0), 'Rp 0');
      expect(CurrencyFormatter.formatIdr(2450000), 'Rp 2.450.000');
      expect(CurrencyFormatter.formatIdr(-750000), '-Rp 750.000');
    });

    test('supports showSign for positive and negative amounts', () {
      expect(
        CurrencyFormatter.formatIdr(3200000, showSign: true),
        '+Rp 3.200.000',
      );
      expect(
        CurrencyFormatter.formatIdr(-25000, showSign: true),
        '-Rp 25.000',
      );
      expect(CurrencyFormatter.formatIdr(0, showSign: true), 'Rp 0');
    });

    test('supports decimal formatting when requested', () {
      expect(
        CurrencyFormatter.formatIdr(185000.5, withDecimals: true),
        'Rp 185.000,50',
      );
    });

    test('formats compact IDR values for chart axes', () {
      expect(CurrencyFormatter.formatCompactIdr(1500000), 'Rp 1,5 jt');
      expect(CurrencyFormatter.formatCompactIdr(1000000), 'Rp 1 jt');
      expect(CurrencyFormatter.formatCompactIdr(500000), 'Rp 500 rb');
      expect(CurrencyFormatter.formatCompactIdr(-250000), '-Rp 250 rb');
      expect(CurrencyFormatter.formatCompactIdr(950), 'Rp 950');
    });
  });

  group('DateFormatter', () {
    test('formats short Indonesian date', () {
      expect(DateFormatter.formatShort(DateTime(2026, 11, 16)), '16 Nov 2026');
      expect(DateFormatter.formatShort(DateTime(2026, 5, 4)), '04 Mei 2026');
      expect(DateFormatter.formatShort(DateTime(2026, 12, 1)), '01 Des 2026');
    });

    test('formats uppercase month-year and range', () {
      expect(DateFormatter.formatMonthYearUpper(2026, 11), 'NOVEMBER 2026');
      expect(
        DateFormatter.formatMonthRangeUpper(2026, 11),
        '01 NOV 2026 - 30 NOV 2026',
      );
      expect(
        DateFormatter.formatMonthRangeUpper(2024, 2),
        '01 FEB 2024 - 29 FEB 2024',
      );
    });

    test('formats date-time in WIB', () {
      expect(
        DateFormatter.formatDateTimeWib(DateTime(2026, 11, 16, 13, 45)),
        '16 Nov 2026 • 13:45 WIB',
      );
    });

    test('calculates remaining calendar days accurately', () {
      final from = DateTime(2026, 11, 16, 22, 30);
      final due = DateTime(2026, 11, 19, 8, 0);
      expect(DateFormatter.daysRemaining(due, from: from), 3);
    });
  });
}
