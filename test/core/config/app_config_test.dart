import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('builds guest bill url matching GUEST_BASE_URL config', () {
      if (AppConfig.hasGuestBaseUrl) {
        final expectedBase =
            AppConfig.guestBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
        expect(
          AppConfig.guestBillUrl('abc-123'),
          '$expectedBase/guest/bill/abc-123',
        );
      } else {
        expect(
          AppConfig.guestBillUrl('abc-123'),
          '/guest/bill/abc-123',
        );
      }
    });

    test('throws ArgumentError when guest token is blank', () {
      expect(
        () => AppConfig.guestBillUrl('   '),
        throwsArgumentError,
      );
    });
  });
}
