import 'dart:math' as math;

import '../../../core/utils/formatters.dart';

/// Input peserta untuk kalkulasi pembagian struk.
class CalculationMemberInput {
  const CalculationMemberInput({
    required this.key,
    required this.name,
    this.phoneNumber,
    this.isOwner = false,
  });

  final String key;
  final String name;
  final String? phoneNumber;
  final bool isOwner;
}

/// Input item struk dengan alokasi 1 peserta pemesan (`assignedMemberKey`).
class CalculationItemInput {
  const CalculationItemInput({
    required this.key,
    required this.name,
    required this.unitPrice,
    this.quantity = 1,
    this.assignedMemberKey,
    this.memberWeights = const <String, double>{},
  });

  final String key;
  final String name;
  final double unitPrice;
  final int quantity;

  /// Key peserta pemilik pesanan item ini (1 item = 1 peserta, bayar sendiri-sendiri).
  final String? assignedMemberKey;

  /// Peta `memberKey -> bobot` opsional untuk kompatibilitas: hanya boleh berisi
  /// tepat 1 peserta valid bila [assignedMemberKey] tidak diisi.
  final Map<String, double> memberWeights;

  double get lineTotal => unitPrice * quantity;
}

/// Rincian kalkulasi per peserta setelah item, proporsi pajak/diskon, dan pembulatan.
class MemberShareBreakdown {
  const MemberShareBreakdown({
    required this.memberKey,
    required this.itemSubtotal,
    required this.taxShare,
    required this.discountShare,
    required this.roundingAdjustment,
    required this.amountOwed,
  });

  final String memberKey;
  final double itemSubtotal;
  final double taxShare;
  final double discountShare;
  final double roundingAdjustment;
  final double amountOwed;
}

/// Hasil kalkulasi lengkap yang dijamin 100% rekonsiliasi (`sum(amountOwed) == totalAmount`).
class BillCalculationResult {
  const BillCalculationResult({
    required this.itemsSubtotal,
    required this.taxAmount,
    required this.discountAmount,
    required this.totalAmount,
    required this.memberShares,
    required this.normalizedItemRatios,
  });

  final double itemsSubtotal;
  final double taxAmount;
  final double discountAmount;
  final double totalAmount;
  final Map<String, MemberShareBreakdown> memberShares;

  /// `itemKey -> {memberKey -> splitRatio}` (jumlah per item = `1.0`).
  final Map<String, Map<String, double>> normalizedItemRatios;
}

/// Pure Domain Service untuk menghitung tagihan Split Bill bayar sendiri-sendiri
/// (1 item = 1 pemesan), proporsi pajak & diskon, dan alokasi selisih pembulatan ke pemilik tagihan (`UC-21`, `UC-22`).
class BillCalculationService {
  const BillCalculationService._();

  static BillCalculationResult calculate({
    required List<CalculationMemberInput> members,
    required List<CalculationItemInput> items,
    double taxAmount = 0,
    double discountAmount = 0,
  }) {
    if (members.isEmpty) {
      throw ArgumentError.value(
        members,
        'members',
        'Minimal harus ada satu peserta split bill.',
      );
    }
    if (taxAmount < 0) {
      throw ArgumentError.value(
        taxAmount,
        'taxAmount',
        'Pajak tidak boleh bernilai negatif.',
      );
    }
    if (discountAmount < 0) {
      throw ArgumentError.value(
        discountAmount,
        'discountAmount',
        'Diskon tidak boleh bernilai negatif.',
      );
    }

    final memberKeys = members.map((m) => m.key).toList(growable: false);
    if (memberKeys.toSet().length != memberKeys.length) {
      throw ArgumentError('Key peserta harus unik.');
    }

    final ownerKey = members
        .firstWhere(
          (m) => m.isOwner,
          orElse: () => members.first,
        )
        .key;

    final hasFractionalInput = _hasSubRupiahDecimals(taxAmount) ||
        _hasSubRupiahDecimals(discountAmount) ||
        items.any((item) => _hasSubRupiahDecimals(item.unitPrice));
    final scaleFactor = hasFractionalInput ? 100.0 : 1.0;

    var rawItemsSubtotal = 0.0;
    final rawMemberItemSubtotals = <String, double>{
      for (final key in memberKeys) key: 0.0,
    };
    final normalizedItemRatios = <String, Map<String, double>>{};

    for (final item in items) {
      if (item.unitPrice < 0) {
        throw ArgumentError.value(
          item.unitPrice,
          'unitPrice',
          'Harga item "${item.name}" tidak boleh negatif.',
        );
      }
      if (item.quantity <= 0) {
        throw ArgumentError.value(
          item.quantity,
          'quantity',
          'Jumlah item "${item.name}" harus lebih besar dari 0.',
        );
      }

      final lineTotal = item.lineTotal;
      rawItemsSubtotal += lineTotal;

      final assigneeKey = _resolveSingleAssigneeKey(
        item,
        allMemberKeys: memberKeys,
      );
      normalizedItemRatios[item.key] = <String, double>{assigneeKey: 1.0};
      rawMemberItemSubtotals[assigneeKey] =
          (rawMemberItemSubtotals[assigneeKey] ?? 0.0) + lineTotal;
    }

    final itemsSubtotal = _roundByScale(rawItemsSubtotal, scaleFactor);
    final roundedTax = _roundByScale(taxAmount, scaleFactor);
    final roundedDiscount = _roundByScale(discountAmount, scaleFactor);
    final totalAmount = _roundByScale(
      math.max(0.0, rawItemsSubtotal + taxAmount - discountAmount),
      scaleFactor,
    );

    final rawTotalsByMember = <String, double>{};
    final rawTaxByMember = <String, double>{};
    final rawDiscountByMember = <String, double>{};

    for (final key in memberKeys) {
      final shareBase = rawItemsSubtotal > 0
          ? (rawMemberItemSubtotals[key] ?? 0.0) / rawItemsSubtotal
          : 1.0 / memberKeys.length;
      final taxShare = taxAmount * shareBase;
      final discountShare = discountAmount * shareBase;
      final netMember = math.max(
        0.0,
        (rawMemberItemSubtotals[key] ?? 0.0) + taxShare - discountShare,
      );

      rawTaxByMember[key] = taxShare;
      rawDiscountByMember[key] = discountShare;
      rawTotalsByMember[key] = rawItemsSubtotal > 0
          ? netMember
          : totalAmount / memberKeys.length;
    }

    final roundedAmounts = <String, double>{};
    var nonOwnerSum = 0.0;

    for (final key in memberKeys) {
      if (key == ownerKey) continue;
      final rounded = _roundByScale(rawTotalsByMember[key]!, scaleFactor);
      final clamped = math.max(0.0, rounded);
      roundedAmounts[key] = clamped;
      nonOwnerSum = _roundByScale(nonOwnerSum + clamped, scaleFactor);
    }

    // Alokasikan selisih pembulatan ke pemilik tagihan agar total porsi = 100% totalAmount.
    var ownerAmount = _roundByScale(totalAmount - nonOwnerSum, scaleFactor);
    if (ownerAmount < 0) {
      // Jaga invarian non-negatif bila diskon besar + pembulatan ke atas mendorong non-owner > totalAmount.
      final step = 1.0 / scaleFactor;
      final nonOwnersByAmount = memberKeys
          .where((k) => k != ownerKey && (roundedAmounts[k] ?? 0) > 0)
          .toList()
        ..sort((a, b) => roundedAmounts[b]!.compareTo(roundedAmounts[a]!));

      var guard = 0;
      while (ownerAmount < -1e-9 &&
          nonOwnersByAmount.isNotEmpty &&
          guard < 1000) {
        for (final key in nonOwnersByAmount) {
          if (ownerAmount >= -1e-9) break;
          final current = roundedAmounts[key] ?? 0;
          if (current >= step) {
            roundedAmounts[key] = _roundByScale(current - step, scaleFactor);
            ownerAmount = _roundByScale(ownerAmount + step, scaleFactor);
          }
        }
        guard++;
      }
      ownerAmount = math.max(0.0, ownerAmount);
    }
    roundedAmounts[ownerKey] = ownerAmount;

    final memberShares = <String, MemberShareBreakdown>{};
    for (final key in memberKeys) {
      final finalAmount = roundedAmounts[key] ?? 0.0;
      final itemSub = _roundByScale(
        rawMemberItemSubtotals[key] ?? 0.0,
        scaleFactor,
      );
      final taxSh = _roundByScale(rawTaxByMember[key] ?? 0.0, scaleFactor);
      final discSh = _roundByScale(
        rawDiscountByMember[key] ?? 0.0,
        scaleFactor,
      );
      final rounding = _roundByScale(
        finalAmount - (rawTotalsByMember[key] ?? 0.0),
        scaleFactor,
      );

      memberShares[key] = MemberShareBreakdown(
        memberKey: key,
        itemSubtotal: itemSub,
        taxShare: taxSh,
        discountShare: discSh,
        roundingAdjustment: rounding,
        amountOwed: finalAmount,
      );
    }

    return BillCalculationResult(
      itemsSubtotal: itemsSubtotal,
      taxAmount: roundedTax,
      discountAmount: roundedDiscount,
      totalAmount: totalAmount,
      memberShares: memberShares,
      normalizedItemRatios: normalizedItemRatios,
    );
  }

  static String _resolveSingleAssigneeKey(
    CalculationItemInput item, {
    required List<String> allMemberKeys,
  }) {
    final explicitKey = item.assignedMemberKey?.trim();
    if (explicitKey != null && explicitKey.isNotEmpty) {
      if (!allMemberKeys.contains(explicitKey)) {
        throw ArgumentError.value(
          explicitKey,
          'assignedMemberKey',
          'Peserta pemesan untuk item "${item.name}" tidak ditemukan.',
        );
      }
      final extraWeightKeys = item.memberWeights.entries
          .where((e) => e.value > 0 && e.key != explicitKey)
          .toList(growable: false);
      if (extraWeightKeys.isNotEmpty) {
        throw ArgumentError(
          'Item "${item.name}" hanya boleh dialokasikan ke 1 peserta (bayar sendiri-sendiri).',
        );
      }
      return explicitKey;
    }

    final validEntries = item.memberWeights.entries
        .where((e) => allMemberKeys.contains(e.key) && e.value > 0)
        .toList(growable: false);

    if (validEntries.length != 1) {
      throw ArgumentError(
        'Item "${item.name}" harus dialokasikan ke tepat 1 peserta (bayar sendiri-sendiri, bukan patungan).',
      );
    }

    return validEntries.first.key;
  }

  static bool _hasSubRupiahDecimals(double value) =>
      (value - value.roundToDouble()).abs() > 1e-6;

  static double _roundByScale(double value, double scaleFactor) =>
      (value * scaleFactor).roundToDouble() / scaleFactor;
}

/// Utilitas normalisasi nomor WhatsApp Indonesia & generator tautan `wa.me` (`UC-26`).
class WhatsAppBillingHelper {
  const WhatsAppBillingHelper._();

  /// Menormalisasi nomor HP Indonesia ke format internasional tanpa `+`:
  /// contoh `0812-4491-0021` -> `6281244910021`, `+62 812...` -> `62812...`.
  static String? normalizeIndonesianPhone(String? raw) {
    if (raw == null) return null;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;

    var normalized = digits;
    if (normalized.startsWith('620')) {
      normalized = '62${normalized.substring(3)}';
    } else if (normalized.startsWith('0')) {
      normalized = '62${normalized.substring(1)}';
    } else if (normalized.startsWith('8')) {
      normalized = '62$normalized';
    }

    if (normalized.length < 9 || normalized.length > 15) {
      return null;
    }
    return normalized;
  }

  /// Memformat nomor WhatsApp untuk tampilan UI (`+62 812...`), atau fallback asli.
  static String formatDisplayPhone(String? raw) {
    final normalized = normalizeIndonesianPhone(raw);
    if (normalized == null) return (raw ?? '').trim();
    if (normalized.startsWith('62') && normalized.length > 2) {
      return '+62 ${normalized.substring(2)}';
    }
    return '+$normalized';
  }

  /// Menyusun draf pesan penagihan yang sopan & transparan lengkap dengan Guest Link.
  static String buildReminderMessage({
    required String memberName,
    required String billTitle,
    required double amountOwed,
    required String guestUrl,
    String? paymentInfo,
  }) {
    final formattedAmount = CurrencyFormatter.formatIdr(amountOwed);
    final buffer = StringBuffer()
      ..writeln('Halo $memberName,')
      ..writeln(
        'Berikut rincian tagihan "$billTitle" pesanan kamu sebesar $formattedAmount.',
      );

    final trimmedPayment = paymentInfo?.trim();
    if (trimmedPayment != null && trimmedPayment.isNotEmpty) {
      buffer.writeln('Tujuan pembayaran: $trimmedPayment');
    }

    buffer.write('Lihat struk lengkap di: $guestUrl');
    return buffer.toString();
  }

  /// Membuat URI `https://wa.me/<62xxx>?text=...`, atau `null` bila nomor tidak valid.
  static Uri? buildWhatsAppUri({
    required String? rawPhone,
    required String memberName,
    required String billTitle,
    required double amountOwed,
    required String guestUrl,
    String? paymentInfo,
  }) {
    final normalized = normalizeIndonesianPhone(rawPhone);
    if (normalized == null) return null;

    final message = buildReminderMessage(
      memberName: memberName,
      billTitle: billTitle,
      amountOwed: amountOwed,
      guestUrl: guestUrl,
      paymentInfo: paymentInfo,
    );

    return Uri.https(
      'wa.me',
      '/$normalized',
      <String, String>{'text': message},
    );
  }
}
