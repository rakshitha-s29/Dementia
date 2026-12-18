import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_repository.dart';
import 'package:dementia_care/features/nfc_tags/domain/nfc_tag.dart';
import 'package:dementia_care/features/nfc_tags/presentation/caregiver_nfc_screen.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// Features that need extra hardware, in one place: the watch or band
/// (Health Connect) and NFC tap tags.
class CaregiverAddOnsCard extends StatelessWidget {
  const CaregiverAddOnsCard({super.key, required this.patient, this.clock});

  final PatientProfile patient;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final health = context.watch<HealthRepository?>();
    final nfc = context.watch<NfcRepository?>();
    final now = (clock ?? DateTime.now)();
    return SectionCard(
      title: 'Add-ons',
      icon: Icons.extension_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Extra features that use a device. Set up only what ${patient.preferredName} has.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (health != null)
            StreamBuilder<List<DailyHealth>>(
              stream: health.watchDays(patient.patientId, startOfDay(now).subtract(const Duration(days: 6))),
              builder: (context, snap) {
                final days = (snap.data ?? const <DailyHealth>[]).where((d) => !d.isEmpty).toList();
                final last = days.isEmpty ? null : days.map((d) => d.syncedAt).reduce((a, b) => a.isAfter(b) ? a : b);
                return _AddOnTile(
                  icon: Icons.watch_rounded,
                  title: 'Watch or band',
                  status: last == null
                      ? 'Not connected. On ${patient.preferredName}\'s phone: Profile → Add-ons → Watch or band.'
                      : 'Connected · last update ${DateFormat('d MMM, h:mm a').format(last)}. See the Activities tab.',
                  ok: last != null,
                );
              },
            ),
          if (nfc != null)
            StreamBuilder<List<NfcTagConfig>>(
              stream: nfc.watchTags(patient.patientId),
              builder: (context, snap) {
                final tags = snap.data ?? const <NfcTagConfig>[];
                final unwritten = tags.where((t) => t.writtenAt == null).length;
                return _AddOnTile(
                  icon: Icons.nfc_rounded,
                  title: 'Tap tags (NFC)',
                  status: tags.isEmpty
                      ? 'Medicine, voice messages, notes, music and emergency info on NFC stickers.'
                      : '${tags.length} tag${tags.length == 1 ? '' : 's'} set up'
                          '${unwritten > 0 ? ' · $unwritten not written yet' : ''}',
                  ok: tags.isNotEmpty && unwritten == 0,
                  action: FilledButton.tonalIcon(
                    icon: const Icon(Icons.tune_rounded),
                    label: Text(tags.isEmpty ? 'Set Up Tags' : 'Manage Tags'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => CaregiverNfcScreen(patient: patient),
                    )),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _AddOnTile extends StatelessWidget {
  const _AddOnTile({required this.icon, required this.title, required this.status, required this.ok, this.action});

  final IconData icon;
  final String title;
  final String status;
  final bool ok;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, size: 32, color: ok ? AppColors.calmSuccess : AppColors.secondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleMedium),
                Text(status, style: textTheme.bodyMedium),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: AppSpacing.xs), action!],
        ],
      ),
    );
  }
}
