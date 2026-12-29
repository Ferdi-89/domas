import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/bill_calculation_service.dart';
import '../domain/split_bill.dart';
import '../domain/split_bills_repository.dart';

/// Implementasi [SplitBillsRepository] berbasis Supabase PostgREST + RPC atomik.
class SupabaseSplitBillsRepository implements SplitBillsRepository {
  SupabaseSplitBillsRepository(this._client);

  final SupabaseClient _client;

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  @override
  Future<List<SplitBillBundle>> fetchSplitBills() async {
    try {
      final billRows = await _client
          .from('split_bills')
          .select()
          .order('created_at', ascending: false);

      final bills = billRows
          .map<SplitBill>(
            (row) => SplitBill.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);

      if (bills.isEmpty) return const <SplitBillBundle>[];

      final billIds = bills.map((b) => b.id).toList(growable: false);

      final results = await Future.wait<List<dynamic>>([
        _client
            .from('split_bill_members')
            .select()
            .inFilter('split_bill_id', billIds)
            .order('id', ascending: true),
        _client
            .from('split_bill_items')
            .select()
            .inFilter('split_bill_id', billIds)
            .order('id', ascending: true),
      ]);

      final members = results[0]
          .map<SplitBillMember>(
            (row) => SplitBillMember.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);

      final items = results[1]
          .map<SplitBillItem>(
            (row) => SplitBillItem.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);

      final itemIds = items.map((i) => i.id).toList(growable: false);
      final List<SplitBillItemAssignment> assignments;
      if (itemIds.isEmpty) {
        assignments = const <SplitBillItemAssignment>[];
      } else {
        final assignmentRows = await _client
            .from('split_bill_item_assignments')
            .select()
            .inFilter('split_bill_item_id', itemIds)
            .order('id', ascending: true);
        assignments = assignmentRows
            .map<SplitBillItemAssignment>(
              (row) => SplitBillItemAssignment.fromMap(
                Map<String, dynamic>.from(row),
              ),
            )
            .toList(growable: false);
      }

      final membersByBill = <String, List<SplitBillMember>>{};
      for (final member in members) {
        membersByBill
            .putIfAbsent(member.splitBillId, () => <SplitBillMember>[])
            .add(member);
      }

      final itemsByBill = <String, List<SplitBillItem>>{};
      final itemToBill = <int, String>{};
      for (final item in items) {
        itemsByBill
            .putIfAbsent(item.splitBillId, () => <SplitBillItem>[])
            .add(item);
        itemToBill[item.id] = item.splitBillId;
      }

      final assignmentsByBill = <String, List<SplitBillItemAssignment>>{};
      for (final assignment in assignments) {
        final billId = itemToBill[assignment.splitBillItemId];
        if (billId != null) {
          assignmentsByBill
              .putIfAbsent(billId, () => <SplitBillItemAssignment>[])
              .add(assignment);
        }
      }

      return bills
          .map(
            (bill) => SplitBillBundle(
              bill: bill,
              members: membersByBill[bill.id] ?? const <SplitBillMember>[],
              items: itemsByBill[bill.id] ?? const <SplitBillItem>[],
              assignments:
                  assignmentsByBill[bill.id] ??
                  const <SplitBillItemAssignment>[],
            ),
          )
          .toList(growable: false);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<SplitBillBundle> createSplitBill(CreateSplitBillInput input) async {
    String? createdBillId;
    try {
      final userId = _requireUserId();
      final calculation = BillCalculationService.calculate(
        members: input.members,
        items: input.items,
        taxAmount: input.taxAmount,
        discountAmount: input.discountAmount,
      );

      final billRow = await _client
          .from('split_bills')
          .insert(<String, dynamic>{
            'user_id': userId,
            'title': input.title.trim(),
            'total_amount': calculation.totalAmount,
            'tax_amount': calculation.taxAmount,
            'discount_amount': calculation.discountAmount,
            'account_id': input.accountId,
            'payment_info': ?_nullIfEmpty(input.paymentInfo),
            'status': SplitBillStatus.active.dbValue,
          })
          .select()
          .single();

      final bill = SplitBill.fromMap(Map<String, dynamic>.from(billRow));
      createdBillId = bill.id;
      final nowIso = DateTime.now().toUtc().toIso8601String();

      final memberPayloads = input.members
          .map((member) {
            final share = calculation.memberShares[member.key];
            final normalizedPhone =
                WhatsAppBillingHelper.normalizeIndonesianPhone(
                  member.phoneNumber,
                );
            final rawPhone = member.phoneNumber?.trim();
            final phoneToSave =
                normalizedPhone ??
                (rawPhone == null || rawPhone.isEmpty ? null : rawPhone);

            return <String, dynamic>{
              'split_bill_id': bill.id,
              'name': member.name.trim(),
              'phone_number': ?phoneToSave,
              'friend_id': ?member.friendId,
              'amount_owed': share?.amountOwed ?? 0,
              'is_paid': member.isOwner,
              if (member.isOwner) 'paid_at': nowIso,
            };
          })
          .toList(growable: false);

      final insertedMemberRows = await _client
          .from('split_bill_members')
          .insert(memberPayloads)
          .select();

      final insertedMembers = insertedMemberRows
          .map<SplitBillMember>(
            (row) => SplitBillMember.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);

      final memberIdByKey = <String, int>{};
      for (
        var i = 0;
        i < input.members.length && i < insertedMembers.length;
        i++
      ) {
        memberIdByKey[input.members[i].key] = insertedMembers[i].id;
      }

      final insertedItems = <SplitBillItem>[];
      final insertedAssignments = <SplitBillItemAssignment>[];

      if (input.items.isNotEmpty) {
        final itemPayloads = input.items
            .map(
              (item) => <String, dynamic>{
                'split_bill_id': bill.id,
                'name': item.name.trim(),
                'price': item.unitPrice,
                'quantity': item.quantity,
              },
            )
            .toList(growable: false);

        final insertedItemRows = await _client
            .from('split_bill_items')
            .insert(itemPayloads)
            .select();

        insertedItems.addAll(
          insertedItemRows.map<SplitBillItem>(
            (row) => SplitBillItem.fromMap(Map<String, dynamic>.from(row)),
          ),
        );

        final assignmentPayloads = <Map<String, dynamic>>[];
        for (
          var i = 0;
          i < input.items.length && i < insertedItems.length;
          i++
        ) {
          final itemInput = input.items[i];
          final createdItem = insertedItems[i];
          final ratios =
              calculation.normalizedItemRatios[itemInput.key] ??
              const <String, double>{};
          for (final entry in ratios.entries) {
            final memberId = memberIdByKey[entry.key];
            if (memberId != null && entry.value > 0) {
              assignmentPayloads.add(<String, dynamic>{
                'split_bill_item_id': createdItem.id,
                'split_bill_member_id': memberId,
                'split_ratio': entry.value,
              });
            }
          }
        }

        if (assignmentPayloads.isNotEmpty) {
          final assignmentRows = await _client
              .from('split_bill_item_assignments')
              .insert(assignmentPayloads)
              .select();
          insertedAssignments.addAll(
            assignmentRows.map<SplitBillItemAssignment>(
              (row) => SplitBillItemAssignment.fromMap(
                Map<String, dynamic>.from(row),
              ),
            ),
          );
        }
      }

      return SplitBillBundle(
        bill: bill,
        members: insertedMembers,
        items: insertedItems,
        assignments: insertedAssignments,
      );
    } catch (error) {
      if (createdBillId != null) {
        try {
          await _client.from('split_bills').delete().eq('id', createdBillId);
        } catch (_) {
          // Abaikan kesalahan pembersihan rollback agar exception utama tetap muncul.
        }
      }
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> toggleMemberPaid({
    required int memberId,
    required bool isPaid,
  }) async {
    try {
      await _client
          .from('split_bill_members')
          .update(<String, dynamic>{
            'is_paid': isPaid,
            'paid_at': isPaid ? DateTime.now().toUtc().toIso8601String() : null,
          })
          .eq('id', memberId);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<CompleteSplitBillResult> completeSplitBill({
    required String splitBillId,
    int? categoryId,
    int? accountId,
  }) async {
    try {
      final response = await _client.rpc(
        'complete_split_bill',
        params: <String, dynamic>{
          'p_split_bill_id': splitBillId,
          'p_category_id': ?categoryId,
          'p_account_id': ?accountId,
        },
      );

      if (response is Map) {
        final payload = Map<String, dynamic>.from(response);
        final billMap = payload['bill'] is Map
            ? Map<String, dynamic>.from(payload['bill'] as Map)
            : null;
        final txMap = payload['transaction'] is Map
            ? Map<String, dynamic>.from(payload['transaction'] as Map)
            : null;

        final bill = billMap != null
            ? SplitBill.fromMap(billMap)
            : await _fetchSingleBill(splitBillId);

        return CompleteSplitBillResult(
          alreadySettled: payload['already_settled'] as bool? ?? false,
          bill: bill,
          transaction: txMap != null ? LedgerTransaction.fromMap(txMap) : null,
          accountBalance: (payload['account_balance'] as num?)?.toDouble(),
        );
      }

      final bill = await _fetchSingleBill(splitBillId);
      return CompleteSplitBillResult(alreadySettled: false, bill: bill);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  Future<SplitBill> _fetchSingleBill(String splitBillId) async {
    final row = await _client
        .from('split_bills')
        .select()
        .eq('id', splitBillId)
        .single();
    return SplitBill.fromMap(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> deleteSplitBill(String splitBillId) async {
    try {
      await _client.from('split_bills').delete().eq('id', splitBillId);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  String? _nullIfEmpty(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}

class UnconfiguredSplitBillsRepository implements SplitBillsRepository {
  const UnconfiguredSplitBillsRepository();

  @override
  Future<List<SplitBillBundle>> fetchSplitBills() async =>
      const <SplitBillBundle>[];

  @override
  Future<SplitBillBundle> createSplitBill(CreateSplitBillInput input) {
    throw StateError('Supabase belum dikonfigurasi.');
  }

  @override
  Future<void> toggleMemberPaid({required int memberId, required bool isPaid}) {
    throw StateError('Supabase belum dikonfigurasi.');
  }

  @override
  Future<CompleteSplitBillResult> completeSplitBill({
    required String splitBillId,
    int? categoryId,
    int? accountId,
  }) {
    throw StateError('Supabase belum dikonfigurasi.');
  }

  @override
  Future<void> deleteSplitBill(String splitBillId) {
    throw StateError('Supabase belum dikonfigurasi.');
  }
}
