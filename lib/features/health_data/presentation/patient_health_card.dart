import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/health_data/data/health_source.dart';
import 'package:dementia_care/features/health_data/data/health_sync.dart';
import 'package:dementia_care/l10n/l10n.dart';

String formatSleep(int minutes) => '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')} min';

/// Patient Profile: connect the phone's Health Connect so sleep and steps
/// from their watch reach the caregiver.
class PatientHealthCard extends StatefulWidget {
  const PatientHealthCard({super.key, this.patientId});

  /// Defaults to the signed-in patient.
  final String? patientId;

  @override
  State<PatientHealthCard> createState() => _PatientHealthCardState();
}

class _PatientHealthCardState extends State<PatientHealthCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HealthSync?>()?.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<HealthSync?>();
    final patientId = widget.patientId ?? context.watch<SessionController>().activePatientId;
    if (sync == null || patientId == null || sync.status == null) return const SizedBox.shrink();
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final messenger = ScaffoldMessenger.of(context);

    final List<Widget> body;
    switch (sync.status!) {
      case HealthStoreStatus.unsupported:
        body = [Text(l.healthUnsupported, style: textTheme.bodyLarge)];
      case HealthStoreStatus.needsInstall:
        body = [
          Text(l.healthIntro, style: textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.sm),
          ElevatedButton.icon(
            icon: const Icon(Icons.download_rounded),
            label: Text(l.healthInstall),
            onPressed: sync.install,
          ),
        ];
      case HealthStoreStatus.available when !sync.sharing:
        body = [
          Text(l.healthIntro, style: textTheme.bodyLarge),
          if (sync.error == 'notAllowed') ...[
            const SizedBox(height: AppSpacing.xs),
            Text(l.healthNotAllowed, style: textTheme.bodyLarge?.copyWith(color: AppColors.gentleCoral)),
          ],
          const SizedBox(height: AppSpacing.sm),
          ElevatedButton.icon(
            icon: const Icon(Icons.watch_rounded),
            label: Text(l.healthConnect),
            onPressed: sync.busy ? null : () => sync.connect(patientId),
          ),
        ];
      case HealthStoreStatus.available:
        final night = sync.lastNight;
        final today = sync.today;
        final last = sync.lastSync;
        body = [
          if (sync.offerMoreReadings)
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.healthMoreTitle, style: textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(l.healthMoreBody, style: textTheme.bodyLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      ElevatedButton.icon(
                        icon: const Icon(Icons.favorite_rounded),
                        label: Text(l.healthMoreAllow),
                        onPressed: sync.busy ? null : () => sync.allowMoreReadings(patientId),
                      ),
                      TextButton(onPressed: sync.dismissMoreReadings, child: Text(l.healthMoreLater)),
                    ],
                  ),
                ],
              ),
            ),
          if (night != null) Text(l.healthLastNight(formatSleep(night.sleepMinutes)), style: textTheme.titleMedium),
          if (today != null && today.steps > 0)
            Text(l.healthStepsToday(NumberFormat.decimalPattern().format(today.steps)), style: textTheme.titleMedium),
          if (last != null && night == null && (today == null || today.steps == 0))
            Text(l.healthNoDataYet, style: textTheme.bodyLarge),
          if (sync.error == 'syncFailed') Text(l.healthSyncFailed, style: textTheme.bodyLarge),
          if (last != null) Text(l.healthLastUpdated(DateFormat.jm().format(last)), style: textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              ElevatedButton.icon(
                icon: sync.busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync_rounded),
                label: Text(l.healthUpdateNow),
                onPressed: sync.busy ? null : () => sync.syncNow(patientId),
              ),
              OutlinedButton(
                onPressed: () async {
                  await sync.stop();
                  messenger.showSnackBar(SnackBar(content: Text(l.healthStopped)));
                },
                child: Text(l.healthStop),
              ),
            ],
          ),
        ];
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bedtime_rounded, size: 30, color: AppColors.secondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(l.healthTitle, style: textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ...body,
          ],
        ),
      ),
    );
  }
}

/// Invisible: copies new sleep and activity when the patient's home opens or
/// the app comes back to the front.
class HealthAutoSync extends StatefulWidget {
  const HealthAutoSync({super.key});

  @override
  State<HealthAutoSync> createState() => _HealthAutoSyncState();
}

class _HealthAutoSyncState extends State<HealthAutoSync> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  void _sync() {
    if (!mounted) return;
    final patientId = context.read<SessionController>().activePatientId;
    if (patientId != null) context.read<HealthSync?>()?.maybeSync(patientId);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
