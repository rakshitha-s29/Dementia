import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/constants/app_constants.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';

/// Displays the non-diagnostic scope reminder across games and clinical views.
class NonDiagnosticNotice extends StatelessWidget {
  const NonDiagnosticNotice({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.warmAmberSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warmAmber.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.warmAmber,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message ?? AppConstants.nonDiagnosticDisclaimer,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
