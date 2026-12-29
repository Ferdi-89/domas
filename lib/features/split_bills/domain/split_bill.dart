import '../../transactions/domain/ledger_transaction.dart';

/// Status siklus acara patungan (`public.split_bills.status`).
enum SplitBillStatus {
  active('active', 'Belum Lunas'),
  settled('settled', 'Selesai');

  const SplitBillStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static SplitBillStatus fromDb(String? value) {
    return SplitBillStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => SplitBillStatus.active,
    );
  }
}

/// Entitas utama Split Bill (`public.split_bills`).
class SplitBill {
  const SplitBill({
    required this.id,
    required this.userId,
    required this.title,
    required this.totalAmount,
    this.taxAmount = 0,
    this.discountAmount = 0,
    required this.guestToken,
    this.status = SplitBillStatus.active,
    this.accountId,
    this.paymentInfo,
    this.createdAt,
    this.settledAt,
  });

  final String id;
  final String userId;
  final String title;
  final double totalAmount;
  final double taxAmount;
  final double discountAmount;
  final String guestToken;
  final SplitBillStatus status;
  final int? accountId;
  final String? paymentInfo;
  final DateTime? createdAt;
  final DateTime? settledAt;

  String get shortLedgerCode {
    final compact = id.replaceAll('-', '').toUpperCase();
    final suffix = compact.length >= 6 ? compact.substring(0, 6) : compact;
    return '#SPL-$suffix';
  }

  factory SplitBill.fromMap(Map<String, dynamic> map) {
    return SplitBill(
      id: (map['id'] ?? '').toString(),
      userId: (map['user_id'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      totalAmount: _parseDouble(map['total_amount']),
      taxAmount: _parseDouble(map['tax_amount']),
      discountAmount: _parseDouble(map['discount_amount']),
      guestToken: (map['guest_token'] ?? '').toString(),
      status: SplitBillStatus.fromDb(map['status'] as String?),
      accountId: (map['account_id'] as num?)?.toInt(),
      paymentInfo: map['payment_info'] as String?,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      settledAt: DateTime.tryParse((map['settled_at'] ?? '').toString()),
    );
  }

  SplitBill copyWith({
    String? id,
    String? userId,
    String? title,
    double? totalAmount,
    double? taxAmount,
    double? discountAmount,
    String? guestToken,
    SplitBillStatus? status,
    int? accountId,
    bool clearAccountId = false,
    String? paymentInfo,
    bool clearPaymentInfo = false,
    DateTime? createdAt,
    DateTime? settledAt,
  }) {
    return SplitBill(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      totalAmount: totalAmount ?? this.totalAmount,
      taxAmount: taxAmount ?? this.taxAmount,
      discountAmount: discountAmount ?? this.discountAmount,
      guestToken: guestToken ?? this.guestToken,
      status: status ?? this.status,
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      paymentInfo: clearPaymentInfo ? null : (paymentInfo ?? this.paymentInfo),
      createdAt: createdAt ?? this.createdAt,
      settledAt: settledAt ?? this.settledAt,
    );
  }
}

/// Peserta patungan (`public.split_bill_members`).
class SplitBillMember {
  const SplitBillMember({
    required this.id,
    required this.splitBillId,
    required this.name,
    this.phoneNumber,
    this.friendId,
    required this.amountOwed,
    this.isPaid = false,
    this.paidAt,
  });

  final int id;
  final String splitBillId;
  final String name;
  final String? phoneNumber;
  final String? friendId;
  final double amountOwed;
  final bool isPaid;
  final DateTime? paidAt;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SB';
    if (parts.length == 1) {
      final word = parts.first.toUpperCase();
      return word.length >= 2 ? word.substring(0, 2) : word;
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory SplitBillMember.fromMap(Map<String, dynamic> map) {
    return SplitBillMember(
      id: (map['id'] as num).toInt(),
      splitBillId: (map['split_bill_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      friendId: map['friend_id'] as String?,
      phoneNumber: map['phone_number'] as String?,
      amountOwed: _parseDouble(map['amount_owed']),
      isPaid: map['is_paid'] as bool? ?? false,
      paidAt: DateTime.tryParse((map['paid_at'] ?? '').toString()),
    );
  }

  SplitBillMember copyWith({
    int? id,
    String? splitBillId,
    String? name,
    String? phoneNumber,
    double? amountOwed,
    bool? isPaid,
    DateTime? paidAt,
    bool clearPaidAt = false,
  }) {
    return SplitBillMember(
      id: id ?? this.id,
      splitBillId: splitBillId ?? this.splitBillId,
      name: name ?? this.name,
      friendId: friendId,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      amountOwed: amountOwed ?? this.amountOwed,
      isPaid: isPaid ?? this.isPaid,
      paidAt: clearPaidAt ? null : (paidAt ?? this.paidAt),
    );
  }
}

/// Baris pesanan dalam struk split bill (`public.split_bill_items`).
class SplitBillItem {
  const SplitBillItem({
    required this.id,
    required this.splitBillId,
    required this.name,
    required this.price,
    this.quantity = 1,
  });

  final int id;
  final String splitBillId;
  final String name;
  final double price;
  final int quantity;

  double get lineTotal => price * quantity;

  factory SplitBillItem.fromMap(Map<String, dynamic> map) {
    return SplitBillItem(
      id: (map['id'] as num).toInt(),
      splitBillId: (map['split_bill_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      price: _parseDouble(map['price']),
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Relasi porsi item ke peserta (`public.split_bill_item_assignments`).
class SplitBillItemAssignment {
  const SplitBillItemAssignment({
    required this.id,
    required this.splitBillItemId,
    required this.splitBillMemberId,
    required this.splitRatio,
  });

  final int id;
  final int splitBillItemId;
  final int splitBillMemberId;
  final double splitRatio;

  factory SplitBillItemAssignment.fromMap(Map<String, dynamic> map) {
    return SplitBillItemAssignment(
      id: (map['id'] as num).toInt(),
      splitBillItemId: (map['split_bill_item_id'] as num).toInt(),
      splitBillMemberId: (map['split_bill_member_id'] as num).toInt(),
      splitRatio: _parseDouble(map['split_ratio']),
    );
  }
}

/// Agregasi lengkap satu Split Bill beserta peserta, item, dan alokasinya.
class SplitBillBundle {
  const SplitBillBundle({
    required this.bill,
    this.members = const <SplitBillMember>[],
    this.items = const <SplitBillItem>[],
    this.assignments = const <SplitBillItemAssignment>[],
  });

  final SplitBill bill;
  final List<SplitBillMember> members;
  final List<SplitBillItem> items;
  final List<SplitBillItemAssignment> assignments;

  double get itemsSubtotal =>
      items.fold(0.0, (sum, item) => sum + item.lineTotal);

  double get roundingAdjustment =>
      bill.totalAmount - (itemsSubtotal + bill.taxAmount - bill.discountAmount);

  double get unpaidReceivableAmount =>
      members.where((m) => !m.isPaid).fold(0.0, (sum, m) => sum + m.amountOwed);

  double get paidCollectedAmount =>
      members.where((m) => m.isPaid).fold(0.0, (sum, m) => sum + m.amountOwed);

  int get paidMemberCount => members.where((m) => m.isPaid).length;

  int get unpaidMemberCount => members.where((m) => !m.isPaid).length;

  bool get isSettled => bill.status == SplitBillStatus.settled;

  bool get isAllPaid => members.isNotEmpty && unpaidMemberCount == 0;

  double get recoveryRatio {
    if (bill.totalAmount <= 0) {
      return isSettled ? 1.0 : 0.0;
    }
    return (paidCollectedAmount / bill.totalAmount).clamp(0.0, 1.0);
  }

  List<SplitBillItemAssignment> assignmentsForItem(int itemId) =>
      assignments.where((a) => a.splitBillItemId == itemId).toList();

  List<SplitBillItemAssignment> assignmentsForMember(int memberId) =>
      assignments.where((a) => a.splitBillMemberId == memberId).toList();

  SplitBillBundle copyWith({
    SplitBill? bill,
    List<SplitBillMember>? members,
    List<SplitBillItem>? items,
    List<SplitBillItemAssignment>? assignments,
  }) {
    return SplitBillBundle(
      bill: bill ?? this.bill,
      members: members ?? this.members,
      items: items ?? this.items,
      assignments: assignments ?? this.assignments,
    );
  }
}

/// Hasil RPC atomik `complete_split_bill`.
class CompleteSplitBillResult {
  const CompleteSplitBillResult({
    required this.alreadySettled,
    required this.bill,
    this.transaction,
    this.accountBalance,
  });

  final bool alreadySettled;
  final SplitBill bill;
  final LedgerTransaction? transaction;
  final double? accountBalance;
}

double _parseDouble(Object? value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}
