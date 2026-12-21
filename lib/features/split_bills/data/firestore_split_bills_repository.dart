import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_failure.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../domain/bill_calculation_service.dart';
import '../domain/split_bill.dart';
import '../domain/split_bills_repository.dart';

/// Implementasi [SplitBillsRepository] berbasis Cloud Firestore.
/// Pembuatan bill beserta anggota, item, dan alokasinya ditulis dalam satu
/// [WriteBatch]; penutupan bill (`completeSplitBill`) dijalankan dalam satu
/// transaksi Firestore, mengikuti logika RPC atomik lama.
class FirestoreSplitBillsRepository implements SplitBillsRepository {
  FirestoreSplitBillsRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _bills =>
      _firestore.collection('split_bills');

  CollectionReference<Map<String, dynamic>> get _members =>
      _firestore.collection('split_bill_members');

  CollectionReference<Map<String, dynamic>> get _items =>
      _firestore.collection('split_bill_items');

  CollectionReference<Map<String, dynamic>> get _assignments =>
      _firestore.collection('split_bill_item_assignments');

  CollectionReference<Map<String, dynamic>> get _transactions =>
      _firestore.collection('transactions');

  CollectionReference<Map<String, dynamic>> get _accounts =>
      _firestore.collection('accounts');

  CollectionReference<Map<String, dynamic>> get _categories =>
      _firestore.collection('categories');

  String _requireUserId() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw const AuthFailure('Sesi pengguna tidak aktif.');
    }
    return userId;
  }

  String _newNumericId([int offset = 0]) {
    return (DateTime.now().microsecondsSinceEpoch + offset).toString();
  }

  Map<String, dynamic> _normalizeMap(Map<String, dynamic> data) {
    return data.map(
      (key, value) => MapEntry(
        key,
        value is Timestamp ? value.toDate().toIso8601String() : value,
      ),
    );
  }

  /// Peta dokumen bill dengan `id` dari ID dokumen Firestore (String).
  Map<String, dynamic> _billMapFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return <String, dynamic>{
      ..._normalizeMap(doc.data() ?? <String, dynamic>{}),
      'id': doc.id,
    };
  }

  /// Peta dokumen ber-ID int (members/items/assignments) dengan `id`
  /// numerik yang diparsing dari ID dokumen Firestore.
  Map<String, dynamic> _intMapFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = _normalizeMap(doc.data() ?? <String, dynamic>{});
    final rawId = data['id'];
    return <String, dynamic>{
      ...data,
      'id':
          int.tryParse(doc.id) ??
          (rawId is num
              ? rawId.toInt()
              : int.tryParse(rawId?.toString() ?? '') ?? 0),
    };
  }

  double _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }

  bool _isOwnedBy(Map<String, dynamic>? data, String userId) {
    return data != null && data['user_id']?.toString() == userId;
  }

  static String _formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Token tamu berformat UUID (v4) yang dibuat secara lokal; basis validasi
  /// `GuestSplitBill.isValidUuid` pada halaman tamu.
  String _generateGuestToken() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  @override
  Future<List<SplitBillBundle>> fetchSplitBills() async {
    try {
      final userId = _requireUserId();

      final billSnapshot = await _bills
          .where('user_id', isEqualTo: userId)
          .get();
      final bills = billSnapshot.docs
          .map<SplitBill>((doc) => SplitBill.fromMap(_billMapFromDoc(doc)))
          .toList(growable: false);
      if (bills.isEmpty) return const <SplitBillBundle>[];

      // Urut terbaru lebih dulu, mengikuti `order by created_at desc` lama.
      bills.sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMicrosecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMicrosecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });

      final results = await Future.wait([
        _members.where('user_id', isEqualTo: userId).get(),
        _items.where('user_id', isEqualTo: userId).get(),
        _assignments.where('user_id', isEqualTo: userId).get(),
      ]);

      final members =
          results[0].docs
              .map<SplitBillMember>(
                (doc) => SplitBillMember.fromMap(_intMapFromDoc(doc)),
              )
              .toList(growable: false)
            ..sort((a, b) => a.id.compareTo(b.id));

      final items =
          results[1].docs
              .map<SplitBillItem>(
                (doc) => SplitBillItem.fromMap(_intMapFromDoc(doc)),
              )
              .toList(growable: false)
            ..sort((a, b) => a.id.compareTo(b.id));

      final assignments =
          results[2].docs
              .map<SplitBillItemAssignment>(
                (doc) => SplitBillItemAssignment.fromMap(_intMapFromDoc(doc)),
              )
              .toList(growable: false)
            ..sort((a, b) => a.id.compareTo(b.id));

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
    try {
      final userId = _requireUserId();
      final calculation = BillCalculationService.calculate(
        members: input.members,
        items: input.items,
        taxAmount: input.taxAmount,
        discountAmount: input.discountAmount,
      );

      final now = DateTime.now().toUtc();
      final nowIso = now.toIso8601String();
      final guestToken = _generateGuestToken();
      final billRef = _bills.doc();

      final billData = <String, dynamic>{
        'user_id': userId,
        'title': input.title.trim(),
        'total_amount': calculation.totalAmount,
        'tax_amount': calculation.taxAmount,
        'discount_amount': calculation.discountAmount,
        'guest_token': guestToken,
        'account_id': input.accountId,
        'payment_info': _nullIfEmpty(input.paymentInfo),
        'status': SplitBillStatus.active.dbValue,
        'created_at': nowIso,
        'settled_at': null,
      };

      var sequence = 0;
      String newIntDocId() => _newNumericId(sequence++);

      final memberIdByKey = <String, int>{};
      final members = <SplitBillMember>[];
      final memberPayloads =
          <String, DocumentReference<Map<String, dynamic>>>{};
      for (final member in input.members) {
        final memberId = int.parse(newIntDocId());
        memberIdByKey[member.key] = memberId;
        final share = calculation.memberShares[member.key];
        final normalizedPhone = WhatsAppBillingHelper.normalizeIndonesianPhone(
          member.phoneNumber,
        );
        final rawPhone = member.phoneNumber?.trim();
        final phoneToSave =
            normalizedPhone ??
            (rawPhone == null || rawPhone.isEmpty ? null : rawPhone);
        final paidAt = member.isOwner ? now : null;

        members.add(
          SplitBillMember(
            id: memberId,
            splitBillId: billRef.id,
            name: member.name.trim(),
            phoneNumber: phoneToSave,
            amountOwed: share?.amountOwed ?? 0,
            isPaid: member.isOwner,
            paidAt: paidAt,
          ),
        );
        memberPayloads[member.key] = _members.doc(memberId.toString());
      }

      final items = <SplitBillItem>[];
      final assignments = <SplitBillItemAssignment>[];
      final itemPayloads = <String, DocumentReference<Map<String, dynamic>>>{};
      final assignmentPayloads =
          <String, DocumentReference<Map<String, dynamic>>>{};
      for (final item in input.items) {
        final itemId = int.parse(newIntDocId());
        itemPayloads[item.key] = _items.doc(itemId.toString());
        items.add(
          SplitBillItem(
            id: itemId,
            splitBillId: billRef.id,
            name: item.name.trim(),
            price: item.unitPrice,
            quantity: item.quantity,
          ),
        );

        final ratios =
            calculation.normalizedItemRatios[item.key] ??
            const <String, double>{};
        for (final entry in ratios.entries) {
          final memberId = memberIdByKey[entry.key];
          if (memberId != null && entry.value > 0) {
            final assignmentId = int.parse(newIntDocId());
            assignmentPayloads['$itemId:$memberId'] = _assignments.doc(
              assignmentId.toString(),
            );
            assignments.add(
              SplitBillItemAssignment(
                id: assignmentId,
                splitBillItemId: itemId,
                splitBillMemberId: memberId,
                splitRatio: entry.value,
              ),
            );
          }
        }
      }

      final batch = _firestore.batch();
      batch.set(billRef, billData);

      for (final member in input.members) {
        final created = members.firstWhere(
          (m) => memberIdByKey[member.key] == m.id,
        );
        batch.set(memberPayloads[member.key]!, <String, dynamic>{
          'user_id': userId,
          'split_bill_id': billRef.id,
          'name': created.name,
          'phone_number': created.phoneNumber,
          'amount_owed': created.amountOwed,
          'is_paid': created.isPaid,
          'paid_at': created.isPaid ? nowIso : null,
        });
      }

      for (final item in input.items) {
        final created = items.firstWhere(
          (i) => itemPayloads[item.key]!.id == i.id.toString(),
        );
        batch.set(itemPayloads[item.key]!, <String, dynamic>{
          'user_id': userId,
          'split_bill_id': billRef.id,
          'name': created.name,
          'price': created.price,
          'quantity': created.quantity,
        });
      }

      for (final assignment in assignments) {
        final ref =
            assignmentPayloads['${assignment.splitBillItemId}:${assignment.splitBillMemberId}']!;
        batch.set(ref, <String, dynamic>{
          'user_id': userId,
          'split_bill_item_id': assignment.splitBillItemId,
          'split_bill_member_id': assignment.splitBillMemberId,
          'split_ratio': assignment.splitRatio,
        });
      }

      await batch.commit();

      final bill = SplitBill.fromMap(<String, dynamic>{
        ...billData,
        'id': billRef.id,
      });
      return SplitBillBundle(
        bill: bill,
        members: members,
        items: items,
        assignments: assignments,
      );
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> toggleMemberPaid({
    required int memberId,
    required bool isPaid,
  }) async {
    try {
      final userId = _requireUserId();
      final docRef = _members.doc(memberId.toString());
      final snapshot = await docRef.get();
      if (!snapshot.exists || !_isOwnedBy(snapshot.data(), userId)) {
        throw const NotFoundFailure();
      }
      await docRef.update(<String, dynamic>{
        'is_paid': isPaid,
        'paid_at': isPaid ? DateTime.now().toUtc().toIso8601String() : null,
      });
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  Future<int> _resolveIncomeCategoryId(String userId) async {
    // Firestore tidak mendukung kueri `user_id == null`, sehingga kategori
    // sistem dan kategori milik pengguna diambil sekaligus lalu disaring.
    final snapshot = await _categories.get();
    final incomeCategories = snapshot.docs
        .where((doc) {
          final data = doc.data();
          final categoryUserId = data['user_id']?.toString();
          return data['type']?.toString() == TransactionType.income.dbValue &&
              (categoryUserId == null || categoryUserId == userId);
        })
        .toList(growable: false);

    if (incomeCategories.isEmpty) {
      throw const ValidationFailure(
        'Pilih kategori pemasukan terlebih dahulu.',
      );
    }

    final preferred = incomeCategories.firstWhere(
      (doc) => (doc.data()['name']?.toString() ?? '').toLowerCase().contains(
        'patungan',
      ),
      orElse: () => incomeCategories.first,
    );
    final rawId = preferred.data()['id'];
    return int.tryParse(preferred.id) ??
        (rawId is num
            ? rawId.toInt()
            : int.tryParse(rawId?.toString() ?? '') ?? 0);
  }

  @override
  Future<CompleteSplitBillResult> completeSplitBill({
    required String splitBillId,
    int? categoryId,
    int? accountId,
  }) async {
    try {
      final userId = _requireUserId();
      final billRef = _bills.doc(splitBillId);
      final effectiveCategoryId =
          categoryId ?? await _resolveIncomeCategoryId(userId);
      final categoryRef = _categories.doc(effectiveCategoryId.toString());

      // Referensi anggota bill dibaca lebih dulu karena transaksi Firestore
      // hanya dapat membaca dokumen (bukan hasil kueri); status `is_paid`
      // masing-masing anggota tetap dibaca ulang di dalam transaksi.
      final membersSnapshot = await _members
          .where('split_bill_id', isEqualTo: splitBillId)
          .get();
      final memberRefs = membersSnapshot.docs
          .map((doc) => doc.reference)
          .toList(growable: false);

      final now = DateTime.now();
      final nowIso = now.toIso8601String();
      final transactionId = _newNumericId();
      final transactionRef = _transactions.doc(transactionId);

      CompleteSplitBillResult? result;

      await _firestore.runTransaction((transaction) async {
        final billSnapshot = await transaction.get(billRef);
        final billData = billSnapshot.data();
        if (!billSnapshot.exists ||
            billData == null ||
            billData['user_id']?.toString() != userId) {
          throw const NotFoundFailure();
        }
        final normalizedBill = _normalizeMap(billData);
        final bill = SplitBill.fromMap(<String, dynamic>{
          ...normalizedBill,
          'id': billSnapshot.id,
        });

        if (bill.status == SplitBillStatus.settled) {
          result = CompleteSplitBillResult(alreadySettled: true, bill: bill);
          return;
        }

        final categorySnapshot = await transaction.get(categoryRef);
        final categoryUserId = categorySnapshot.data()?['user_id']?.toString();
        if (!categorySnapshot.exists ||
            categorySnapshot.data()?['type']?.toString() !=
                TransactionType.income.dbValue ||
            (categoryUserId != null && categoryUserId != userId)) {
          throw const ValidationFailure(
            'Kategori tidak valid atau tidak sesuai tipe transaksi.',
          );
        }

        final unpaidMemberRefs = <DocumentReference<Map<String, dynamic>>>[];
        for (final memberRef in memberRefs) {
          final memberSnapshot = await transaction.get(memberRef);
          final memberData = memberSnapshot.data();
          if (!memberSnapshot.exists ||
              memberData == null ||
              !_isOwnedBy(memberData, userId)) {
            continue;
          }
          if (!(memberData['is_paid'] as bool? ?? false)) {
            unpaidMemberRefs.add(memberRef);
          }
        }

        final effectiveAccountId = accountId ?? bill.accountId;
        DocumentReference<Map<String, dynamic>>? accountRef;
        double? accountBalance;
        if (effectiveAccountId != null) {
          accountRef = _accounts.doc(effectiveAccountId.toString());
          final accountSnapshot = await transaction.get(accountRef);
          final accountData = accountSnapshot.data();
          if (!accountSnapshot.exists || !_isOwnedBy(accountData, userId)) {
            throw const NotFoundFailure();
          }
          accountBalance =
              _parseDouble(accountData!['balance']) + bill.totalAmount;
        }

        transaction.update(billRef, <String, dynamic>{
          'status': SplitBillStatus.settled.dbValue,
          'settled_at': nowIso,
        });

        for (final memberRef in unpaidMemberRefs) {
          transaction.update(memberRef, <String, dynamic>{
            'is_paid': true,
            'paid_at': nowIso,
          });
        }

        LedgerTransaction? createdTransaction;
        if (bill.totalAmount > 0) {
          final transactionData = <String, dynamic>{
            'user_id': userId,
            'category_id': effectiveCategoryId,
            'account_id': effectiveAccountId,
            'budget_id': null,
            'type': TransactionType.income.dbValue,
            'amount': bill.totalAmount,
            'transaction_date': _formatDateOnly(now),
            'description': 'Pelunasan Split Bill: ${bill.title}',
            'source': TransactionSource.splitBill.dbValue,
            'reference_id': splitBillId,
            'created_at': nowIso,
            'updated_at': nowIso,
          };
          transaction.set(transactionRef, transactionData);
          createdTransaction = LedgerTransaction.fromMap(<String, dynamic>{
            ...transactionData,
            'id': int.parse(transactionId),
          });

          if (accountRef != null && accountBalance != null) {
            transaction.update(accountRef, <String, dynamic>{
              'balance': accountBalance,
              'updated_at': nowIso,
            });
          }
        }

        result = CompleteSplitBillResult(
          alreadySettled: false,
          bill: bill.copyWith(status: SplitBillStatus.settled, settledAt: now),
          transaction: createdTransaction,
          accountBalance: bill.totalAmount > 0 ? accountBalance : null,
        );
      });

      return result!;
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }

  @override
  Future<void> deleteSplitBill(String splitBillId) async {
    try {
      final userId = _requireUserId();
      final billRef = _bills.doc(splitBillId);
      final snapshot = await billRef.get();
      if (!snapshot.exists || !_isOwnedBy(snapshot.data(), userId)) {
        return;
      }

      // Meniru cascade FK lama: anggota, item, dan alokasi ikut terhapus.
      final results = await Future.wait([
        _members.where('split_bill_id', isEqualTo: splitBillId).get(),
        _items.where('split_bill_id', isEqualTo: splitBillId).get(),
      ]);
      final itemIds = results[1].docs
          .map((doc) => int.tryParse(doc.id) ?? 0)
          .where((id) => id != 0)
          .toList(growable: false);

      final assignmentDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      for (var i = 0; i < itemIds.length; i += 30) {
        final chunk = itemIds.sublist(
          i,
          i + 30 > itemIds.length ? itemIds.length : i + 30,
        );
        final chunkSnapshot = await _assignments
            .where('split_bill_item_id', whereIn: chunk)
            .get();
        assignmentDocs.addAll(chunkSnapshot.docs);
      }

      final batch = _firestore.batch();
      for (final doc in results[0].docs) {
        batch.delete(doc.reference);
      }
      for (final doc in results[1].docs) {
        batch.delete(doc.reference);
      }
      for (final doc in assignmentDocs) {
        batch.delete(doc.reference);
      }
      batch.delete(billRef);
      await batch.commit();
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
    throw StateError('Firebase belum dikonfigurasi.');
  }

  @override
  Future<void> toggleMemberPaid({required int memberId, required bool isPaid}) {
    throw StateError('Firebase belum dikonfigurasi.');
  }

  @override
  Future<CompleteSplitBillResult> completeSplitBill({
    required String splitBillId,
    int? categoryId,
    int? accountId,
  }) {
    throw StateError('Firebase belum dikonfigurasi.');
  }

  @override
  Future<void> deleteSplitBill(String splitBillId) {
    throw StateError('Firebase belum dikonfigurasi.');
  }
}
