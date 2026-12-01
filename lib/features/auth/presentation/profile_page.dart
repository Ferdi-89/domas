import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/brutalist_badge.dart';
import '../../../../core/widgets/brutalist_button.dart';
import '../../../../core/widgets/brutalist_card.dart';
import '../../../../core/widgets/brutalist_input.dart';
import '../../../../core/widgets/mascot_widget.dart';
import '../application/auth_providers.dart';
import '../domain/auth_validators.dart';

/// Halaman Profil & Pengaturan Akun (`UC-03` Logout & pembaruan profil `public.users`).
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
        title: Text('KELUAR DARI SISTEM?', style: AppTypography.headlineSm()),
        content: Text(
          'Sesi aktif Anda akan diakhiri. Anda perlu masuk kembali untuk mengakses buku kas.',
          style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        ),
        actions: [
          BrutalistButton(
            label: 'BATAL',
            variant: BrutalistButtonVariant.secondary,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          BrutalistButton(
            label: 'KELUAR',
            variant: BrutalistButtonVariant.danger,
            compact: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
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
    final user = authState.user;

    if (user != null && _seededUserId != user.id) {
      _seededUserId = user.id;
      _nameController.text = user.name;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AKUN // PROFIL & SESI',
                          style: AppTypography.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Pengaturan Akun Mahasiswa',
                          style: AppTypography.headlineLg(),
                        ),
                      ],
                    ),
                  ),
                  const MascotWidget(
                    mascot: InisiatorMascot.hitamPetak,
                    width: 48,
                    height: 48,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (authState.errorMessage != null) ...[
                _FeedbackBanner(
                  message: authState.errorMessage!,
                  color: AppColors.dangerRed,
                  bgColor: AppColors.dangerRedTint,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (authState.infoMessage != null) ...[
                _FeedbackBanner(
                  message: authState.infoMessage!,
                  color: AppColors.safeGreen,
                  bgColor: AppColors.safeGreenTint,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              BrutalistCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                borderColor: AppColors.primary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          color: AppColors.primary,
                          alignment: Alignment.center,
                          child: Text(
                            user?.initials ?? 'IN',
                            style: AppTypography.headlineSm(
                              color: AppColors.onPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.name ?? '-',
                                style: AppTypography.headlineSm(),
                              ),
                              Text(
                                user?.email ?? '-',
                                style: AppTypography.bodySm(),
                              ),
                            ],
                          ),
                        ),
                        BrutalistBadge(
                          label: AppConfig.isSupabaseConfigured
                              ? 'SESI AKTIF'
                              : 'MODE LOKAL',
                          tone: BrutalistBadgeTone.safe,
                          compact: true,
                        ),
                      ],
                    ),
                    if (user?.createdAt != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      const Divider(),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'TERDAFTAR SEJAK: ${DateFormatter.formatShort(user!.createdAt!.toLocal())}',
                        style: AppTypography.labelSm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              BrutalistCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'PERBARUI IDENTITAS TAMPILAN',
                        style: AppTypography.labelLg(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      BrutalistInput(
                        controller: _nameController,
                        label: 'Nama Lengkap',
                        hintText: 'Masukkan nama tampilan',
                        validator: AuthValidators.validateName,
                        enabled: !authState.isSubmitting,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Align(
                        alignment: Alignment.centerRight,
                        child: BrutalistButton(
                          label: 'SIMPAN PERUBAHAN',
                          isLoading: authState.isSubmitting,
                          onPressed: _saveName,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              BrutalistCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                backgroundColor: AppColors.surface,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AKHIRI SESI LOGIN',
                            style: AppTypography.labelLg(
                              color: AppColors.dangerRed,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Keluar dari perangkat ini dan arahkan kembali ke halaman Login.',
                            style: AppTypography.bodySm(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    BrutalistButton(
                      label: 'KELUAR',
                      variant: BrutalistButtonVariant.danger,
                      icon: Icons.logout,
                      isLoading: authState.isSubmitting,
                      onPressed: _confirmSignOut,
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

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.color,
    required this.bgColor,
  });

  final String message;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(color: color, width: 1),
      ),
      child: Text(message, style: AppTypography.bodySm(color: color)),
    );
  }
}
