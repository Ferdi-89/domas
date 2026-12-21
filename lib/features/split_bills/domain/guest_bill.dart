import 'split_bill.dart';

/// Data peserta publik untuk Guest Webview (bebas nomor telepon & data sensitif).
class GuestBillMember {
  const GuestBillMember({
    this.id,
    required this.name,
    required this.amountOwed,
    this.isPaid = false,
    this.paidAt,
  });

  final int? id;
  final String name;
  final double amountOwed;
  final bool isPaid;
  final DateTime? paidAt;

  factory GuestBillMember.fromMap(Map<String, dynamic> map) {
    return GuestBillMember(
      id: (map['id'] as num?)?.toInt(),
      name: (map['name'] ?? '').toString(),
      amountOwed: _parseDouble(map['amount_owed']),
      isPaid: map['is_paid'] as bool? ?? false,
      paidAt: DateTime.tryParse((map['paid_at'] ?? '').toString()),
    );
  }
}

/// Rincian item pesanan publik untuk Guest Webview.
class GuestBillItem {
  const GuestBillItem({
    this.id,
    required this.name,
    required this.price,
    this.quantity = 1,
  });

  final int? id;
  final String name;
  final double price;
  final int quantity;

  double get lineTotal => price * quantity;

  factory GuestBillItem.fromMap(Map<String, dynamic> map) {
    return GuestBillItem(
      id: (map['id'] as num?)?.toInt(),
      name: (map['name'] ?? '').toString(),
      price: _parseDouble(map['price']),
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Rincian alokasi item ke peserta pada Guest Webview bila disediakan
/// payload Firestore.
class GuestBillAssignment {
  const GuestBillAssignment({
    this.itemId,
    this.memberId,
    this.memberName,
    required this.splitRatio,
  });

  final int? itemId;
  final int? memberId;
  final String? memberName;
  final double splitRatio;

  factory GuestBillAssignment.fromMap(Map<String, dynamic> map) {
    return GuestBillAssignment(
      itemId: (map['split_bill_item_id'] as num?)?.toInt() ??
          (map['item_id'] as num?)?.toInt(),
      memberId: (map['split_bill_member_id'] as num?)?.toInt() ??
          (map['member_id'] as num?)?.toInt(),
      memberName: map['member_name'] as String?,
      splitRatio: _parseDouble(map['split_ratio']),
    );
  }
}

/// Model struk digital publik read-only (dokumen Firestore `split_bills`
/// yang dibaca lewat `guest_token`).
///
/// Sengaja tidak memuat `phoneNumber`, `userId`, maupun `email` pemilik/peserta.
class GuestSplitBill {
  const GuestSplitBill({
    required this.id,
    required this.title,
    this.organizerName,
    required this.totalAmount,
    this.taxAmount = 0,
    this.discountAmount = 0,
    this.status = SplitBillStatus.active,
    this.paymentInfo,
    this.accountName,
    this.accountNumber,
    this.createdAt,
    this.settledAt,
    this.members = const <GuestBillMember>[],
    this.items = const <GuestBillItem>[],
    this.assignments = const <GuestBillAssignment>[],
  });

  final String id;
  final String title;
  final String? organizerName;
  final double totalAmount;
  final double taxAmount;
  final double discountAmount;
  final SplitBillStatus status;
  final String? paymentInfo;
  final String? accountName;
  final String? accountNumber;
  final DateTime? createdAt;
  final DateTime? settledAt;
  final List<GuestBillMember> members;
  final List<GuestBillItem> items;
  final List<GuestBillAssignment> assignments;

  String get shortRef {
    final compact = id.replaceAll('-', '').toUpperCase();
    final suffix = compact.length >= 6
        ? compact.substring(compact.length - 6)
        : compact;
    return '#INS-${suffix.isEmpty ? 'RECEIPT' : suffix}';
  }

  bool get isSettled => status == SplitBillStatus.settled;

  bool get isAllPaid =>
      isSettled || (members.isNotEmpty && members.every((m) => m.isPaid));

  double get itemsSubtotal =>
      items.fold(0.0, (sum, item) => sum + item.lineTotal);

  double get roundingAdjustment =>
      totalAmount - (itemsSubtotal + taxAmount - discountAmount);

  double get unpaidAmount => members
      .where((m) => !m.isPaid)
      .fold(0.0, (sum, m) => sum + m.amountOwed);

  double get paidAmount => members
      .where((m) => m.isPaid)
      .fold(0.0, (sum, m) => sum + m.amountOwed);

  /// Teks instruksi tujuan transfer yang siap ditampilkan kepada tamu.
  String get displayPaymentInstruction {
    final explicitInfo = paymentInfo?.trim();
    if (explicitInfo != null && explicitInfo.isNotEmpty) {
      return explicitInfo;
    }
    final accName = accountName?.trim() ?? '';
    final accNum = accountNumber?.trim() ?? '';
    if (accName.isNotEmpty && accNum.isNotEmpty) {
      return '$accName ($accNum)';
    }
    if (accName.isNotEmpty) return accName;
    if (accNum.isNotEmpty) return accNum;
    return 'Hubungi penyelenggara untuk tujuan transfer';
  }

  /// Nomor rekening atau token instruksi pembayaran yang disalin tombol Salin.
  String? get copyablePaymentTarget {
    final explicitAccNum = accountNumber?.trim();
    if (explicitAccNum != null && explicitAccNum.isNotEmpty) {
      return explicitAccNum;
    }
    final info = paymentInfo?.trim();
    if (info == null || info.isEmpty) return null;

    final match = RegExp(r'\d[\d\-\s]{4,}\d').firstMatch(info);
    if (match != null) {
      final compact = match.group(0)!.replaceAll(RegExp(r'[\s\-]'), '');
      if (compact.isNotEmpty) return compact;
    }
    return info;
  }

  /// Validasi token UUID sebelum mengirim kueri Firestore.
  static bool isValidUuid(String token) {
    final uuidRegex = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    return uuidRegex.hasMatch(token.trim());
  }

  factory GuestSplitBill.fromRpcMap(Map<String, dynamic> map) {
    final rawMembers = map['members'];
    final membersList = rawMembers is List
        ? rawMembers
            .whereType<Map>()
            .map(
              (m) => GuestBillMember.fromMap(Map<String, dynamic>.from(m)),
            )
            .toList(growable: false)
        : const <GuestBillMember>[];

    final rawItems = map['items'];
    final itemsList = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map(
              (i) => GuestBillItem.fromMap(Map<String, dynamic>.from(i)),
            )
            .toList(growable: false)
        : const <GuestBillItem>[];

    final rawAssignments = map['assignments'];
    final assignmentsList = rawAssignments is List
        ? rawAssignments
            .whereType<Map>()
            .map(
              (a) => GuestBillAssignment.fromMap(Map<String, dynamic>.from(a)),
            )
            .toList(growable: false)
        : const <GuestBillAssignment>[];

    final rawPaymentAccount = map['payment_account'] is Map
        ? Map<String, dynamic>.from(map['payment_account'] as Map)
        : null;

    return GuestSplitBill(
      id: (map['id'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      organizerName: (map['organizer_name'] ?? map['owner_name']) as String?,
      totalAmount: _parseDouble(map['total_amount']),
      taxAmount: _parseDouble(map['tax_amount']),
      discountAmount: _parseDouble(map['discount_amount']),
      status: SplitBillStatus.fromDb(map['status'] as String?),
      paymentInfo: map['payment_info'] as String?,
      accountName: (map['account_name'] ??
          rawPaymentAccount?['name']) as String?,
      accountNumber: (map['account_number'] ??
          rawPaymentAccount?['account_number']) as String?,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      settledAt: DateTime.tryParse((map['settled_at'] ?? '').toString()),
      members: membersList,
      items: itemsList,
      assignments: assignmentsList,
    );
  }
}

double _parseDouble(Object? value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}
