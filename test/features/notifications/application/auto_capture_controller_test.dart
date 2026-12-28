import 'package:domas/features/auth/application/auth_providers.dart';
import 'package:domas/features/auth/domain/user_profile.dart';
import 'package:domas/features/notifications/application/auto_capture_controller.dart';
import 'package:domas/features/notifications/data/notification_bridge.dart';
import 'package:domas/features/notifications/domain/notification_parser.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/application/auth_controller_test.dart';

class _FakeNotificationBridge extends NotificationBridge {
  _FakeNotificationBridge({
    this.pending = const [],
  });

  final List<RawFinanceNotification> pending;

  int drainCalls = 0;
  int clearListenerCalls = 0;
  ValueChanged<RawFinanceNotification>? liveListener;

  @override
  bool get isSupportedPlatform => true;

  @override
  void setLiveListener(ValueChanged<RawFinanceNotification> onNotification) {
    liveListener = onNotification;
  }

  @override
  void clearLiveListener() {
    clearListenerCalls++;
    liveListener = null;
  }

  @override
  Future<bool> isAccessEnabled() async => true;

  @override
  Future<List<RawFinanceNotification>> drainPendingNotifications() async {
    drainCalls++;
    return pending;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleNotif = RawFinanceNotification(
    packageName: 'id.co.bri.brimo',
    title: 'BRImo',
    text: 'Dana Rp10.000 masuk ke rekening 160301010540530.',
    postedAt: DateTime(2026, 11, 23, 14, 30),
  );

  final testUser = UserProfile(
    id: 'u-notif-1',
    name: 'Raka Pratama',
    email: 'raka@domas.id',
    createdAt: DateTime(2026, 11, 1),
  );

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'auto_capture_enabled': true,
      'auto_capture_wallets': ['brimo', 'gopay'],
    });
  });

  test('does not drain queue when user is logged out', () async {
    final bridge = _FakeNotificationBridge(pending: [sampleNotif]);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        supabaseClientProvider.overrideWithValue(null),
        notificationBridgeProvider.overrideWithValue(bridge),
      ],
    );

    final sub = container.listen(autoCaptureControllerProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    await container
        .read(autoCaptureControllerProvider.notifier)
        .syncPendingNotifications();

    expect(bridge.drainCalls, 0);
    sub.close();
    container.dispose();
    expect(bridge.clearListenerCalls, 1);
  });

  test('does not drain queue when Supabase client is null even if logged in',
      () async {
    final bridge = _FakeNotificationBridge(pending: [sampleNotif]);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(initialUser: testUser),
        ),
        supabaseClientProvider.overrideWithValue(null),
        notificationBridgeProvider.overrideWithValue(bridge),
      ],
    );

    final sub = container.listen(autoCaptureControllerProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    await container
        .read(autoCaptureControllerProvider.notifier)
        .syncPendingNotifications();

    expect(bridge.drainCalls, 0);
    sub.close();
    container.dispose();
    expect(bridge.clearListenerCalls, 1);
  });

  test('does not drain queue when auto-capture is disabled', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'auto_capture_enabled': false,
    });
    final bridge = _FakeNotificationBridge(pending: [sampleNotif]);
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(initialUser: testUser),
        ),
        supabaseClientProvider.overrideWithValue(null),
        notificationBridgeProvider.overrideWithValue(bridge),
      ],
    );

    final sub = container.listen(autoCaptureControllerProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    await container
        .read(autoCaptureControllerProvider.notifier)
        .syncPendingNotifications();

    final state = container.read(autoCaptureControllerProvider);
    expect(state.isLoaded, isTrue);
    expect(state.enabled, isFalse);
    expect(bridge.drainCalls, 0);
    sub.close();
    container.dispose();
    expect(bridge.clearListenerCalls, 1);
  });

  test('disposes cleanly without throwing Riverpod lifecycle assertion',
      () async {
    final bridge = _FakeNotificationBridge();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        supabaseClientProvider.overrideWithValue(null),
        notificationBridgeProvider.overrideWithValue(bridge),
      ],
    );

    container.read(autoCaptureControllerProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.dispose, returnsNormally);
    expect(bridge.clearListenerCalls, 1);
  });
}
