import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('builds relative guest bill url when GUEST_BASE_URL is empty', () {
      expect(
        AppConfig.guestBillUrl('abc-123'),
        '/guest/bill/abc-123',
      );
    });

    test('throws ArgumentError when guest token is blank', () {
      expect(
        () => AppConfig.guestBillUrl('   '),
        throwsArgumentError,
      );
    });
  });
}
