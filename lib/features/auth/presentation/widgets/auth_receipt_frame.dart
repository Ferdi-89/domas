import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/brutalist_badge.dart';
import '../../../../core/widgets/mascot_widget.dart';

/// Kerangka halaman autentikasi bergaya Swiss-Brutalist receipt untuk Login & Registrasi.
class AuthReceiptFrame extends StatelessWidget {
  const AuthReceiptFrame({
    super.key,
    required this.headerTag,
    required this.title,
    required this.subtitle,
    required this.child,
    this.errorMessage,
    this.infoMessage,
    this.mascot = InisiatorMascot.pegangKoin,
    this.footer,
  });

  final String headerTag;
  final String title;
  final String subtitle;
  final Widget child;
  final String? errorMessage;
  final String? infoMessage;
  final InisiatorMascot mascot;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceLowest,
                  border: Border.all(color: AppColors.primary, width: 1),
                ),
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: AppColors.primary,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          const MascotWidget(
                            mascot: InisiatorMascot.hitamPetak,
                            width: 32,
                            height: 32,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'INISIATOR',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.headlineSm().copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  headerTag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSm(
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          BrutalistBadge(
                            label: AppConfig.isSupabaseConfigured
                                ? 'SUPABASE'
                                : 'STANDBY',
                            tone: AppConfig.isSupabaseConfigured
                                ? BrutalistBadgeTone.safe
                                : BrutalistBadgeTone.warning,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: AppTypography.headlineLg(),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                subtitle,
                                style: AppTypography.bodySm(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        MascotWidget(
                          mascot: mascot,
                          width: 56,
                          height: 56,
                        ),
                      ],
                    ),
                    if (!AppConfig.isSupabaseConfigured) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AlertStrip(
                        text:
                            'Supabase belum dikonfigurasi. Jalankan dengan --dart-define-from-file=.env agar login/registrasi aktif.',
                        color: AppColors.warningAmber,
                        backgroundColor: AppColors.warningAmberTint,
                      ),
                    ],
                    if (errorMessage != null && errorMessage!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AlertStrip(
                        text: errorMessage!,
                        color: AppColors.dangerRed,
                        backgroundColor: AppColors.dangerRedTint,
                      ),
                    ],
                    if (infoMessage != null && infoMessage!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AlertStrip(
                        text: infoMessage!,
                        color: AppColors.safeGreen,
                        backgroundColor: AppColors.safeGreenTint,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    child,
                    if (footer != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      const Divider(),
                      const SizedBox(height: AppSpacing.md),
                      footer!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlertStrip extends StatelessWidget {
  const _AlertStrip({
    required this.text,
    required this.color,
    required this.backgroundColor,
  });

  final String text;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        text,
        style: AppTypography.bodySm(color: color),
      ),
    );
  }
}
