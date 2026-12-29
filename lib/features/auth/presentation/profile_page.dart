import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../notifications/application/auto_capture_controller.dart';
import '../../feedback/feedback.dart';
import '../../notifications/presentation/auto_capture_sheet.dart';
import '../application/auth_providers.dart';
import '../domain/auth_validators.dart';

/// Halaman Pengaturan Profil DOMAS mengikuti Google Stitch (`pengaturan_profil.html`).
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  String? _seededUserId;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await ref
        .read(authControllerProvider.notifier)
        .updateProfileName(_nameController.text);
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Keluar dari DOMAS?', style: AppTypography.headlineSm()),
        content: Text(
          'Sesi aktif Anda akan diakhiri. Anda perlu masuk kembali untuk mengakses catatan keuangan.',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerRed,
              foregroundColor: AppColors.onPrimary,
            ),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final autoCaptureSupported = ref.watch(
      autoCaptureControllerProvider.select((s) => s.isSupported),
    );
    final user = authState.user;

    if (user != null && _seededUserId != user.id) {
      _seededUserId = user.id;
      _nameController.text = user.name;
    }

    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final isTabletOrDesktop = width >= AppSpacing.tabletBreakpoint;

    final displayName =
        (user?.name ?? '').trim().isNotEmpty ? user!.name : 'Pengguna DOMAS';
    final displayEmail =
        (user?.email ?? '').trim().isNotEmpty ? user!.email : '-';
    final isCloud = AppConfig.isSupabaseConfigured;
    final registeredText = user?.createdAt != null
        ? 'Terdaftar ${DateFormatter.formatShort(user!.createdAt!.toLocal())}'
        : null;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isTabletOrDesktop ? 24 : 16,
        isDesktop ? 88 : 104,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 768),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (authState.errorMessage != null) ...[
                _ProfileBanner(
                  message: authState.errorMessage!,
                  isError: true,
                ),
                const SizedBox(height: 16),
              ],
              if (authState.infoMessage != null) ...[
                _ProfileBanner(
                  message: authState.infoMessage!,
                  isError: false,
                ),
                const SizedBox(height: 16),
              ],

              // 1. Identity Card at Top (tint-blue + google-blue border + initials circle)
              Container(
                padding: EdgeInsets.all(isTabletOrDesktop ? 24 : 16),
                decoration: BoxDecoration(
                  color: AppColors.tintBlue,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.googleBlue),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: isTabletOrDesktop ? 64 : 56,
                      height: isTabletOrDesktop ? 64 : 56,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLowest,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.googleBlue,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        user?.initials ?? 'DM',
                        style: isTabletOrDesktop
                            ? AppTypography.headlineMd(
                                color: AppColors.onTintBlue,
                              )
                            : AppTypography.titleLg(
                                color: AppColors.onTintBlue,
                              ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                displayName,
                                style: AppTypography.headlineMd(),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceLowest,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Text(
                                  isCloud ? 'Supabase Aktif' : 'Mode Lokal',
                                  style: AppTypography.labelSm(
                                    color: isCloud
                                        ? AppColors.onTintGreen
                                        : AppColors.onTintBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            registeredText != null
                                ? '$displayEmail · $registeredText'
                                : displayEmail,
                            style: AppTypography.bodyMd(
                              color: AppColors.onTintBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 2. Informasi Pribadi Card
              Container(
                padding: EdgeInsets.all(isTabletOrDesktop ? 24 : 16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Informasi Pribadi', style: AppTypography.titleMd()),
                      const SizedBox(height: 4),
                      Text(
                        'Nama tampilan ini muncul di profil, navigasi, dan tagihan Split Bill kamu.',
                        style: AppTypography.bodySm(),
                      ),
                      const SizedBox(height: 20),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final twoCols = constraints.maxWidth >= 520;
                          final nameField = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nama Lengkap',
                                style: AppTypography.labelMd(),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _nameController,
                                enabled: !authState.isSubmitting,
                                validator: AuthValidators.validateName,
                                style: AppTypography.bodyMd(),
                                decoration: InputDecoration(
                                  fillColor: AppColors.surface,
                                  hintText: 'Masukkan nama tampilan',
                                ),
                              ),
                            ],
                          );

                          final emailField = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Email Akun',
                                style: AppTypography.labelMd(),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSubtle,
                                  borderRadius: AppBorders.controlRadius,
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Text(
                                  displayEmail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodyMd(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          );

                          if (!twoCols) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                nameField,
                                const SizedBox(height: 16),
                                emailField,
                              ],
                            );
                          }

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: nameField),
                              const SizedBox(width: 16),
                              Expanded(child: emailField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      Align(
                        alignment: isTabletOrDesktop
                            ? Alignment.centerRight
                            : Alignment.center,
                        child: SizedBox(
                          width: isTabletOrDesktop ? null : double.infinity,
                          child: FilledButton.icon(
                            onPressed: authState.isSubmitting ? null : _saveName,
                            icon: authState.isSubmitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.onPrimary,
                                    ),
                                  )
                                : const Icon(Icons.check, size: 18),
                            label: const Text('Simpan Perubahan'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // 3. Status Koneksi & Info Akun Card
              Container(
                padding: EdgeInsets.all(isTabletOrDesktop ? 24 : 16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Status Sinkronisasi', style: AppTypography.titleMd()),
                    const SizedBox(height: 4),
                    Text(
                      'Ringkasan koneksi penyimpanan data keuangan kamu.',
                      style: AppTypography.bodySm(),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppBorders.controlRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isCloud
                                  ? AppColors.tintGreen
                                  : AppColors.tintBlue,
                              borderRadius: AppBorders.controlRadius,
                            ),
                            child: Icon(
                              isCloud
                                  ? Icons.cloud_done_outlined
                                  : Icons.storage_outlined,
                              size: 18,
                              color: isCloud
                                  ? AppColors.onTintGreen
                                  : AppColors.onTintBlue,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isCloud
                                      ? 'Terhubung ke Supabase Cloud'
                                      : 'Mode Penyimpanan Lokal',
                                  style: AppTypography.titleSm(),
                                ),
                                Text(
                                  isCloud
                                      ? 'Transaksi, anggaran, dan split bill tersinkronisasi aman.'
                                      : 'Berjalan dengan repositori lokal tanpa konfigurasi Supabase.',
                                  style: AppTypography.bodySm(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const FeedbackSettings(),
              const SizedBox(height: 20),
              // 4. Auto-Catat Notifikasi Card (khusus Android)
              if (autoCaptureSupported) ...[
                Material(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.cardRadius,
                  child: InkWell(
                    borderRadius: AppBorders.cardRadius,
                    onTap: () => showAutoCaptureSheet(context),
                    child: Container(
                      padding:
                          EdgeInsets.all(isTabletOrDesktop ? 24 : 16),
                      decoration: BoxDecoration(
                        borderRadius: AppBorders.cardRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.tintBlue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.notifications_active_outlined,
                              size: 18,
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Auto-Catat Notifikasi',
                                  style: AppTypography.titleSm(),
                                ),
                                Text(
                                  'Catat transaksi otomatis dari notifikasi BRImo, GoPay, DANA, dan ShopeePay.',
                                  style: AppTypography.bodySm(),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // 5. Sesi & Akun Card (Sign Out)
              Container(
                padding: EdgeInsets.all(isTabletOrDesktop ? 24 : 16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  borderRadius: AppBorders.cardRadius,
                  border: Border.all(color: AppColors.border),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Sesi & Akun', style: AppTypography.titleMd()),
                          const SizedBox(height: 4),
                          Text(
                            'Keluar dari perangkat ini untuk mengakhiri sesi aktif dan kembali ke halaman masuk.',
                            style: AppTypography.bodySm(),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          authState.isSubmitting ? null : _confirmSignOut,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.onTintRed,
                        side: const BorderSide(color: AppColors.googleRed),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Keluar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileBanner extends StatelessWidget {
  const _ProfileBanner({
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isError ? AppColors.tintRed : AppColors.tintGreen,
        borderRadius: AppBorders.controlRadius,
        border: Border.all(
          color: isError ? AppColors.googleRed : AppColors.googleGreen,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySm(
                color: isError ? AppColors.onTintRed : AppColors.onTintGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
