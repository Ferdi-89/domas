import 'package:domas/features/friends/social.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSocial implements Social {
  String? handle;
  @override
  Future<RowData> call(String action, [RowData args = const {}]) async {
    if (action == 'claim') handle = args['query'] as String;
    return {'handle': handle};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('Username menerima huruf, angka dan garis bawah', () {
    expect(usernameError('Ferdi_89'), isNull);
    for (final v in ['ab', 'a b', '@test', 'x' * 25]) {
      expect(usernameError(v), isNotNull);
    }
  });
  test('QR dan tautan menghasilkan token sama', () {
    const id = '01234567-0000-0000-0000-123456789012';
    expect(inviteToken('https://domas.example/teman/$id'), id);
    expect(inviteToken(id), id);
    expect(inviteToken('https://domas.example/guest/bill/$id'), isNull);
  });
  testWidgets('Akun lama harus menyimpan username sebelum membuka undangan', (
    t,
  ) async {
    final api = FakeSocial();
    await t.pumpWidget(
      ProviderScope(
        overrides: [socialProvider.overrideWithValue(api)],
        child: const MaterialApp(home: UsernameGate(child: Text('Undangan'))),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Undangan'), findsNothing);
    await t.enterText(find.byType(TextField), 'Ferdi_89');
    await t.tap(find.text('Simpan dan lanjutkan'));
    await t.pumpAndSettle();
    expect(api.handle, 'ferdi_89');
    expect(find.text('Undangan'), findsOneWidget);
  });
}
