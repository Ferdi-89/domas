import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../application/auto_capture_controller.dart';

Future<void> showAutoCaptureSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceLowest,
    isScrollControlled: true,
    builder: (_) => const AutoCaptureSheet(),
  );
}

/// Pengaturan auto-catat transaksi dari notifikasi Android
/// (BRImo, GoPay, DANA, ShopeePay). Hanya tersedia di Android.
class AutoCaptureSheet extends ConsumerWidget {
  const AutoCaptureSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(autoCaptureControllerProvider);
    final notifier = ref.read(autoCaptureControllerProvider.notifier);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(9999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: AppColors.onTintBlue,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Auto-Catat Notifikasi',
                    style: AppTypography.titleMd(),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'Tutup',
                ),
              ],
            ),
            Text(
              'Transaksi dari notifikasi BRImo, GoPay, DANA, dan ShopeePay '
              'dicatat otomatis. Notifikasi promo dan OTP selalu diabaikan.',
              style: AppTypography.bodySm(),
            ),
            const SizedBox(height: 16),
            if (!state.isSupported)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'Fitur ini hanya tersedia di aplikasi Android.',
                  style: AppTypography.bodyMd(),
                ),
              )
            else ...[
              _AccessStatusRow(
                granted: state.accessGranted,
                onOpenSettings: notifier.openNotificationAccessSettings,
              ),
              const SizedBox(height: 8),
              Text(
                'Android 13 ke atas: bila toggle tidak muncul, buka Info Aplikasi '
                'DOMAS → menu titik tiga (⋮) → “Izinkan setelan terbatas”, lalu '
                'aktifkan “DOMAS Auto-Catat” di Pengaturan Akses Notifikasi.',
                style: AppTypography.bodySm(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: notifier.openAppDetailsSettings,
                  icon: const Icon(Icons.settings_applications_outlined, size: 18),
                  label: const Text('Buka Info Aplikasi'),
                ),
              ),
              const SizedBox(height: 4),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Auto-catat transaksi',
                  style: AppTypography.labelLg(),
                ),
                subtitle: Text(
                  'Catat otomatis saat notifikasi transaksi masuk.',
                  style: AppTypography.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                value: state.enabled,
                onChanged: notifier.setEnabled,
              ),
              const Divider(height: 1),
              for (final wallet in kAutoCaptureWallets)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(wallet.label, style: AppTypography.labelLg()),
                  value: state.enabledWalletIds.contains(wallet.id),
                  onChanged: state.enabled
                      ? (value) =>
                          notifier.setWalletEnabled(wallet.id, value)
                      : null,
                ),
              Text(
                'Catatan: DANA dan ShopeePay umumnya hanya mengirim notifikasi '
                'uang masuk. Pengeluaran dari kedua dompet itu biasanya tetap '
                'perlu dicatat manual.',
                style: AppTypography.bodySm(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (state.errorMessage != null) ...[
                Text(
                  state.errorMessage!,
                  style: AppTypography.bodySm(color: AppColors.googleRed),
                ),
                const SizedBox(height: 8),
              ],
              if (state.lastSyncedAt != null)
                Text(
                  'Sinkronisasi terakhir ${DateFormatter.formatDateTimeWib(state.lastSyncedAt!)}'
                  '${state.lastRecordedCount > 0 ? ' · ${state.lastRecordedCount} transaksi tercatat' : ''}',
                  style: AppTypography.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: state.isSyncing
                      ? null
                      : () async {
                          await notifier.refreshAccess();
                          await notifier.syncPendingNotifications();
                        },
                  icon: state.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 18),
                  label: const Text('Sinkronkan Antrean'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AccessStatusRow extends StatelessWidget {
  const _AccessStatusRow({
    required this.granted,
    required this.onOpenSettings,
  });

  final bool granted;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            granted
                ? Icons.verified_outlined
                : Icons.warning_amber_rounded,
            color: granted ? AppColors.googleGreen : AppColors.googleYellowDark,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  granted
                      ? 'Akses notifikasi aktif'
                      : 'Akses notifikasi belum aktif',
                  style: AppTypography.labelLg(),
                ),
                Text(
                  granted
                      ? 'DOMAS siap membaca notifikasi transaksi.'
                      : 'Aktifkan DOMAS Auto-Catat di pengaturan Android.',
                  style: AppTypography.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (!granted)
            TextButton(
              onPressed: onOpenSettings,
              child: const Text('Atur'),
            ),
        ],
      ),
    );
  }
}
