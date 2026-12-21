import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/guest_bill.dart';
import '../domain/guest_bill_repository.dart';

/// Implementasi publik read-only [GuestBillRepository] berbasis Cloud
/// Firestore: bill dibaca lewat kueri `guest_token`, lalu payload disusun
/// persis seperti RPC lama `get_guest_split_bill` — hanya field bill
/// (id, judul, total, pajak, diskon, status, created_at) serta anggota
/// (nama, jumlah tanggungan, status lunas) dan item (nama, harga, jumlah)
/// yang diekspos, tanpa nomor telepon, `user_id`, maupun data sensitif lain.
class FirestoreGuestBillRepository implements GuestBillRepository {
  FirestoreGuestBillRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _bills =>
      _firestore.collection('split_bills');

  CollectionReference<Map<String, dynamic>> get _members =>
      _firestore.collection('split_bill_members');

  CollectionReference<Map<String, dynamic>> get _items =>
      _firestore.collection('split_bill_items');

  Map<String, dynamic> _normalizeMap(Map<String, dynamic> data) {
    return data.map(
      (key, value) => MapEntry(
        key,
        value is Timestamp ? value.toDate().toIso8601String() : value,
      ),
    );
  }

  double _parseDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }

  int _docNumericId(DocumentSnapshot<Map<String, dynamic>> doc) {
    return int.tryParse(doc.id) ?? 0;
  }

  @override
  Future<GuestSplitBill?> fetchGuestBill(String guestToken) async {
    final normalized = guestToken.trim();
    if (!GuestSplitBill.isValidUuid(normalized)) {
      return null;
    }

    try {
      final billSnapshot = await _bills
          .where('guest_token', isEqualTo: normalized)
          .limit(1)
          .get();
      if (billSnapshot.docs.isEmpty) return null;

      final billDoc = billSnapshot.docs.first;
      final billData = _normalizeMap(billDoc.data());

      final results = await Future.wait([
        _members.where('split_bill_id', isEqualTo: billDoc.id).get(),
        _items.where('split_bill_id', isEqualTo: billDoc.id).get(),
      ]);

      final memberDocs = results[0].docs.toList(growable: false)
        ..sort((a, b) => _docNumericId(a).compareTo(_docNumericId(b)));
      final itemDocs = results[1].docs.toList(growable: false)
        ..sort((a, b) => _docNumericId(a).compareTo(_docNumericId(b)));

      // Payload setara RPC lama: anggota hanya name/amount_owed/is_paid dan
      // item hanya name/price/quantity; nomor telepon peserta dan user_id
      // pemilik tidak pernah disalin ke payload tamu.
      final payload = <String, dynamic>{
        'id': billDoc.id,
        'title': (billData['title'] ?? '').toString(),
        'total_amount': _parseDouble(billData['total_amount']),
        'tax_amount': _parseDouble(billData['tax_amount']),
        'discount_amount': _parseDouble(billData['discount_amount']),
        'status': billData['status']?.toString(),
        'created_at': billData['created_at']?.toString(),
        'members': memberDocs
            .map((doc) {
              final data = _normalizeMap(doc.data());
              return <String, dynamic>{
                'name': (data['name'] ?? '').toString(),
                'amount_owed': _parseDouble(data['amount_owed']),
                'is_paid': data['is_paid'] as bool? ?? false,
              };
            })
            .toList(growable: false),
        'items': itemDocs
            .map((doc) {
              final data = _normalizeMap(doc.data());
              return <String, dynamic>{
                'name': (data['name'] ?? '').toString(),
                'price': _parseDouble(data['price']),
                'quantity': (data['quantity'] as num?)?.toInt() ?? 1,
              };
            })
            .toList(growable: false),
      };

      return GuestSplitBill.fromRpcMap(payload);
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }
}

class UnconfiguredGuestBillRepository implements GuestBillRepository {
  const UnconfiguredGuestBillRepository();

  @override
  Future<GuestSplitBill?> fetchGuestBill(String guestToken) async => null;
}
