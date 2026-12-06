import 'bill_calculation_service.dart';
import 'split_bill.dart';

/// Input lengkap untuk membuat Split Bill baru beserta peserta & item (`UC-21`, `UC-22`).
class CreateSplitBillInput {
  const CreateSplitBillInput({
    required this.title,
    this.taxAmount = 0,
    this.discountAmount = 0,
    this.accountId,
    this.paymentInfo,
    required this.members,
    required this.items,
  });

  final String title;
  final double taxAmount;
  final double discountAmount;
  final int? accountId;
  final String? paymentInfo;
  final List<CalculationMemberInput> members;
  final List<CalculationItemInput> items;
}

/// Kontrak repository untuk modul Split Bill & Piutang (`UC-21` - `UC-27`).
abstract class SplitBillsRepository {
  Future<List<SplitBillBundle>> fetchSplitBills();

  Future<SplitBillBundle> createSplitBill(CreateSplitBillInput input);

  Future<void> toggleMemberPaid({
    required int memberId,
    required bool isPaid,
  });

  Future<CompleteSplitBillResult> completeSplitBill({
    required String splitBillId,
    int? categoryId,
    int? accountId,
  });

  Future<void> deleteSplitBill(String splitBillId);
}
