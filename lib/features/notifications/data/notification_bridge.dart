import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/notification_parser.dart';

/// Jembatan tipis ke Android `DomasNotificationListener` via MethodChannel.
/// Aman di semua platform: no-op di luar Android (termasuk Web) dan di test.
class NotificationBridge {
  NotificationBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('domas/notifications');

  final MethodChannel _channel;

  bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void setLiveListener(ValueChanged<RawFinanceNotification> onNotification) {
    if (!isSupportedPlatform) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNotification' && call.arguments is Map) {
        onNotification(
          RawFinanceNotification.fromMap(call.arguments as Map<Object?, Object?>),
        );
      }
    });
  }

  void clearLiveListener() {
    if (!isSupportedPlatform) return;
    _channel.setMethodCallHandler(null);
  }

  Future<bool> isAccessEnabled() async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel.invokeMethod<bool>(
              'isNotificationAccessEnabled') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openNotificationAccessSettings() async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel
              .invokeMethod<bool>('openNotificationAccessSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAppDetailsSettings() async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel.invokeMethod<bool>('openAppDetailsSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Mengambil antrean notifikasi yang tersimpan di listener Android
  /// (dipakai saat aplikasi dibuka lagi) dan mengosongkan antrean.
  Future<List<RawFinanceNotification>> drainPendingNotifications() async {
    if (!isSupportedPlatform) return const [];
    try {
      final rawList = await _channel
          .invokeMethod<List<Object?>>('drainPendingNotifications');
      if (rawList == null || rawList.isEmpty) return const [];
      return rawList
          .whereType<Map<Object?, Object?>>()
          .map(RawFinanceNotification.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
