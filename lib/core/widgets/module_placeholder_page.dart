import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'brutalist_badge.dart';
import 'brutalist_card.dart';
import 'mascot_widget.dart';

/// Tampilan placeholder sementara untuk modul yang akan dibangun pada Bagian berikutnya.
class ModulePlaceholderPage extends StatelessWidget {
  const ModulePlaceholderPage({
    super.key,
    required this.moduleCode,
    required this.title,
    required this.subtitle,
    required this.planPartLabel,
    this.mascot = InisiatorMascot.tidur,
    this.highlights = const <String>[],
  });

  final String moduleCode;
  final String title;
  final String subtitle;
  final String planPartLabel;
  final InisiatorMascot mascot;
  final List<String> highlights;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: BrutalistCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    BrutalistBadge(
                      label: moduleCode,
                      tone: BrutalistBadgeTone.solid,
                    ),
                    BrutalistBadge(
                      label: planPartLabel,
                      tone: BrutalistBadgeTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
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
                            style: AppTypography.bodyMd(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    MascotWidget(mascot: mascot, width: 72, height: 56),
                  ],
                ),
                if (highlights.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const Divider(),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'CAKUPAN MODUL',
                    style: AppTypography.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...highlights.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'â–  ',
                            style: AppTypography.bodySm(color: AppColors.primary),
                          ),
                          Expanded(
                            child: Text(
                              item,
                              style: AppTypography.bodyMd(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
