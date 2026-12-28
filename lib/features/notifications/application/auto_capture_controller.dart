import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/app_failure.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../data/notification_bridge.dart';
import '../domain/notification_parser.dart';
import 'notification_ingestor.dart';

/// Dompet yang didukung auto-catat: (walletId parser, label UI).
const List<({String id, String label})> kAutoCaptureWallets = [
  (id: 'brimo', label: 'BRImo'),
  (id: 'gopay', label: 'GoPay'),
  (id: 'dana', label: 'DANA'),
  (id: 'shopeepay', label: 'ShopeePay'),
];

class AutoCaptureState {
  const AutoCaptureState({
    this.isSupported = false,
    this.isLoaded = false,
    this.enabled = false,
    this.enabledWalletIds = const <String>{},
    this.accessGranted = false,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastRecordedCount = 0,
    this.errorMessage,
  });

  /// True hanya di aplikasi Android native (bukan Web/test).
  final bool isSupported;
  final bool isLoaded;
  final bool enabled;
  final Set<String> enabledWalletIds;
  final bool accessGranted;
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final int lastRecordedCount;
  final String? errorMessage;

  bool get isActive => enabled && accessGranted;

  AutoCaptureState copyWith({
    bool? isSupported,
    bool? isLoaded,
    bool? enabled,
    Set<String>? enabledWalletIds,
    bool? accessGranted,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    int? lastRecordedCount,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AutoCaptureState(
      isSupported: isSupported ?? this.isSupported,
      isLoaded: isLoaded ?? this.isLoaded,
      enabled: enabled ?? this.enabled,
      enabledWalletIds: enabledWalletIds ?? this.enabledWalletIds,
      accessGranted: accessGranted ?? this.accessGranted,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastRecordedCount: lastRecordedCount ?? this.lastRecordedCount,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final notificationBridgeProvider = Provider<NotificationBridge>((ref) {
  return NotificationBridge();
});

class AutoCaptureController extends Notifier<AutoCaptureState>
    with WidgetsBindingObserver {
  static const String _prefEnabledKey = 'auto_capture_enabled';
  static const String _prefWalletsKey = 'auto_capture_wallets';

  NotificationBridge get _bridge => ref.read(notificationBridgeProvider);
  final Set<String> _seenHashes = <String>{};
  Future<void> _chain = Future<void>.value();
  bool _observerRegistered = false;
  bool _initialized = false;
  String? _lastUserId;

  @override
  AutoCaptureState build() {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final bridge = ref.read(notificationBridgeProvider);
    final userId = user?.id;
    if (_lastUserId != userId) {
      final hadPrevious = _lastUserId != null;
      _lastUserId = userId;
      if (hadPrevious || userId == null) {
        _seenHashes.clear();
      }
      if (_initialized && userId != null) {
        Future<void>.microtask(syncPendingNotifications);
      }
    }
    if (!_observerRegistered) {
      WidgetsBinding.instance.addObserver(this);
      _observerRegistered = true;
      ref.onDispose(() {
        WidgetsBinding.instance.removeObserver(this);
        _observerRegistered = false;
        bridge.clearLiveListener();
      });
    }
    final supported = bridge.isSupportedPlatform;
    if (!_initialized) {
      _initialized = true;
      Future<void>.microtask(_initialize);
    }
    return AutoCaptureState(isSupported: supported);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Aplikasi aktif lagi: antrean yang menumpuk saat app mati
    // diambil dan diproses sekarang.
    unawaited(_onResumed());
  }

  Future<void> _onResumed() async {
    await refreshAccess();
    await syncPendingNotifications();
  }

  Future<void> _initialize() async {
    if (_bridge.isSupportedPlatform) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final enabled = prefs.getBool(_prefEnabledKey) ?? false;
        final savedWallets = prefs.getStringList(_prefWalletsKey);
        final wallets = savedWallets == null
            ? kAutoCaptureWallets.map((w) => w.id).toSet()
            : savedWallets.toSet();
        state = state.copyWith(
          isLoaded: true,
          enabled: enabled,
          enabledWalletIds: wallets,
        );
      } catch (_) {
        state = state.copyWith(isLoaded: true);
      }
      _bridge.setLiveListener(_handleLive);
      await refreshAccess();
    } else {
      state = state.copyWith(isLoaded: true);
    }
    await syncPendingNotifications();
  }

  Future<void> setEnabled(bool value) async {
    state = state.copyWith(enabled: value, clearError: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefEnabledKey, value);
    } catch (_) {}
    if (!value) return;

    // Buang backlog lama yang mengantre sebelum fitur diaktifkan agar
    // notifikasi basi tidak membanjiri pencatatan saat pertama aktif.
    if (_bridge.isSupportedPlatform) {
      await _bridge.drainPendingNotifications();
    }
    await refreshAccess();
    await syncPendingNotifications();
  }

  Future<void> setWalletEnabled(String walletId, bool value) async {
    final next = {...state.enabledWalletIds};
    if (value) {
      next.add(walletId);
    } else {
      next.remove(walletId);
    }
    state = state.copyWith(enabledWalletIds: next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefWalletsKey, next.toList());
    } catch (_) {}
  }

  Future<void> refreshAccess() async {
    if (!_bridge.isSupportedPlatform) return;
    final granted = await _bridge.isAccessEnabled();
    state = state.copyWith(accessGranted: granted);
  }

  Future<bool> openNotificationAccessSettings() async {
    final opened = await _bridge.openNotificationAccessSettings();
    await refreshAccess();
    return opened;
  }

  Future<bool> openAppDetailsSettings() async {
    return _bridge.openAppDetailsSettings();
  }

  /// Mengambil antrean notifikasi dari listener Android dan mencatatnya.
  /// Tidak melakukan drain bila belum login / Supabase belum aktif /
  /// fitur nonaktif, agar antrean tidak hilang tanpa diproses.
  Future<void> syncPendingNotifications() async {
    _chain = _chain.then((_) => _drainAndIngest());
    await _chain;
  }

  void _handleLive(RawFinanceNotification raw) {
    _chain = _chain.then((_) => _ingestOne(raw)).catchError((Object error) {
      _setError(error);
    });
  }

  Future<void> _ingestOne(RawFinanceNotification raw) async {
    if (!_canIngest()) return;
    if (!await _ensureDataLoaded()) return;
    final ingestor = _makeIngestor();
    final outcome = await ingestor.ingest(raw);
    if (outcome == IngestOutcome.recorded) {
      await _refreshAfterRecorded(1);
    }
  }

  Future<void> _drainAndIngest() async {
    if (state.isSyncing) return;
    if (!_canIngest()) return;
    if (!await _ensureDataLoaded()) return;

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final pending = await _bridge.drainPendingNotifications();
      if (pending.isEmpty) return;
      final ingestor = _makeIngestor();
      var recorded = 0;
      for (final raw in pending) {
        try {
          final outcome = await ingestor.ingest(raw);
          if (outcome == IngestOutcome.recorded) recorded++;
        } catch (error) {
          // Satu notifikasi gagal tidak boleh menghentikan sisanya.
          _setError(error);
        }
      }
      if (recorded > 0) {
        await _refreshAfterRecorded(recorded);
      } else {
        state = state.copyWith(
          lastSyncedAt: DateTime.now(),
          lastRecordedCount: 0,
        );
      }
    } catch (error) {
      _setError(error);
    } finally {
      state = state.copyWith(isSyncing: false);
    }
  }

  bool _canIngest() {
    if (!_bridge.isSupportedPlatform || !state.enabled) return false;
    if (ref.read(authControllerProvider).user == null) return false;
    if (ref.read(supabaseClientProvider) == null) return false;
    return true;
  }

  Future<bool> _ensureDataLoaded() async {
    final txState = ref.read(transactionsControllerProvider);
    if (txState.categories.isEmpty) {
      await ref.read(transactionsControllerProvider.notifier).refresh();
    }
    final accState = ref.read(accountsControllerProvider);
    if (accState.accounts.isEmpty) {
      await ref.read(accountsControllerProvider.notifier).refresh();
    }
    return ref.read(transactionsControllerProvider).categories.isNotEmpty;
  }

  NotificationIngestor _makeIngestor() {
    return NotificationIngestor(
      repository: ref.read(transactionsRepositoryProvider),
      categories: ref.read(transactionsControllerProvider).categories,
      accounts: ref.read(accountsControllerProvider).accounts,
      enabledWalletIds: state.enabledWalletIds,
      seenHashes: _seenHashes,
    );
  }

  Future<void> _refreshAfterRecorded(int count) async {
    await ref.read(transactionsControllerProvider.notifier).refresh();
    await ref.read(accountsControllerProvider.notifier).refresh();
    state = state.copyWith(
      lastSyncedAt: DateTime.now(),
      lastRecordedCount: count,
    );
  }

  void _setError(Object error) {
    final failure = FailureMapper.fromException(error);
    state = state.copyWith(errorMessage: failure.message);
  }
}

final autoCaptureControllerProvider =
    NotifierProvider<AutoCaptureController, AutoCaptureState>(
  AutoCaptureController.new,
);
