import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/features/health_data/domain/sleep_status.dart';

/// Colour and icon for each sleep level. Every place that shows a colour also
/// shows the icon and words, so it reads without colour vision.
extension SleepLevelStyle on SleepLevel {
  Color get color => switch (this) {
        SleepLevel.good => AppColors.sleepGreen,
        SleepLevel.slightlyLow => AppColors.sleepYellow,
        SleepLevel.low => AppColors.sleepOrange,
        SleepLevel.veryLow => AppColors.sleepRed,
      };

  IconData get icon => switch (this) {
        SleepLevel.good => Icons.check_circle_rounded,
        SleepLevel.slightlyLow => Icons.remove_circle_rounded,
        SleepLevel.low => Icons.error_rounded,
        SleepLevel.veryLow => Icons.warning_rounded,
      };
}

/// A rounded badge: coloured icon and label on a tint of the level colour.
class SleepLevelBadge extends StatelessWidget {
  const SleepLevelBadge({super.key, required this.level, this.text, this.large = false});

  final SleepLevel level;

  /// Defaults to the caregiver label.
  final String? text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final style = large ? Theme.of(context).textTheme.titleMedium : Theme.of(context).textTheme.bodyMedium;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 12 : 8, vertical: large ? 6 : 3),
      decoration: BoxDecoration(
        color: level.color.withValues(alpha: 0.16),
        border: Border.all(color: level.color, width: 1.5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(level.icon, size: large ? 22 : 16, color: level.color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text ?? level.label,
              style: style?.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// The four levels side by side, explaining the colours.
class SleepLevelLegend extends StatelessWidget {
  const SleepLevelLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final level in SleepLevel.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(level.icon, size: 16, color: level.color),
              const SizedBox(width: 4),
              Text(level.short, style: textTheme.bodySmall),
            ],
          ),
      ],
    );
  }
}
