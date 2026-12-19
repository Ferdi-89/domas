import 'package:intl/intl.dart';

/// Formatter mata uang Rupiah (IDR) bergaya akuntansi/struk dengan pemisah ribuan titik.
class CurrencyFormatter {
  const CurrencyFormatter._();

  static final NumberFormat _idrInteger = NumberFormat('#,##0', 'id_ID');
  static final NumberFormat _idrDecimal = NumberFormat('#,##0.00', 'id_ID');

  /// Memformat [amount] menjadi string IDR, misalnya `Rp 2.450.000`.
  ///
  /// Jika [showSign] bernilai `true`, nilai positif diawali `+Rp ` dan
  /// nilai negatif diawali `-Rp `. Jika [showSign] `false`, nilai negatif
  /// tetap diawali `-Rp ` dan nilai positif `Rp `.
  static String formatIdr(
    num amount, {
    bool showSign = false,
    bool withDecimals = false,
  }) {
    final isNegative = amount < 0;
    final absValue = amount.abs();
    final formattedNumber = withDecimals
        ? _idrDecimal.format(absValue)
        : _idrInteger.format(absValue.round());

    if (isNegative) {
      return '-Rp $formattedNumber';
    }
    if (showSign && amount > 0) {
      return '+Rp $formattedNumber';
    }
    return 'Rp $formattedNumber';
  }

  /// Memformat nominal ringkas untuk sumbu grafik (mis. `Rp 1,5 jt`, `Rp 500 rb`).
  static String formatCompactIdr(num amount) {
    final isNegative = amount < 0;
    final absValue = amount.abs();
    final prefix = isNegative ? '-Rp ' : 'Rp ';

    if (absValue >= 1000000000) {
      return '$prefix${_trimTrailingZero(absValue / 1000000000)} M';
    }
    if (absValue >= 1000000) {
      return '$prefix${_trimTrailingZero(absValue / 1000000)} jt';
    }
    if (absValue >= 1000) {
      return '$prefix${_trimTrailingZero(absValue / 1000)} rb';
    }
    return '$prefix${absValue.round()}';
  }

  static String _trimTrailingZero(double value) {
    final fixed = value.toStringAsFixed(1).replaceAll('.', ',');
    return fixed.endsWith(',0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }
}

/// Formatter tanggal lokal Indonesia (`id_ID`) untuk buku kas & struk digital.
class DateFormatter {
  const DateFormatter._();

  static const List<String> _shortMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _fullMonthsUpper = <String>[
    'JANUARI',
    'FEBRUARI',
    'MARET',
    'APRIL',
    'MEI',
    'JUNI',
    'JULI',
    'AGUSTUS',
    'SEPTEMBER',
    'OKTOBER',
    'NOVEMBER',
    'DESEMBER',
  ];

  /// Menghasilkan format ringkas seperti `16 Nov 2026`.
  static String formatShort(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = _shortMonths[date.month - 1];
    return '$day $month ${date.year}';
  }

  /// Menghasilkan format bulan-tahun kapital untuk header periode, mis. `NOVEMBER 2026`.
  static String formatMonthYearUpper(int year, int month) {
    assert(month >= 1 && month <= 12);
    return '${_fullMonthsUpper[month - 1]} $year';
  }

  /// Menghasilkan format bulan-tahun singkat, mis. `Des 2026`.
  static String formatMonthYearShort(int year, int month) {
    assert(month >= 1 && month <= 12);
    return '${_shortMonths[month - 1]} $year';
  }

  /// Menghasilkan format tanggal & jam WIB untuk detail transaksi/struk,
  /// mis. `16 Nov 2026 • 13:45 WIB`.
  static String formatDateTimeWib(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${formatShort(date)} • $hour:$minute WIB';
  }

  /// Menghasilkan label rentang tanggal bulanan, mis. `01 NOV 2026 - 30 NOV 2026`.
  static String formatMonthRangeUpper(int year, int month) {
    assert(month >= 1 && month <= 12);
    final lastDay = DateTime(year, month + 1, 0).day;
    final monthShortUpper = _shortMonths[month - 1].toUpperCase();
    final endDay = lastDay.toString().padLeft(2, '0');
    return '01 $monthShortUpper $year - $endDay $monthShortUpper $year';
  }

  /// Menghitung sisa hari dari [referenceDate] ke [dueDate] (berbasis tanggal kalender).
  static int daysRemaining(DateTime dueDate, {DateTime? from}) {
    final base = from ?? DateTime.now();
    final start = DateTime(base.year, base.month, base.day);
    final target = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return target.difference(start).inDays;
  }
}
