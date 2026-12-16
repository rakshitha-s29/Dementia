import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/sync/sync_service.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// App-wide sync indicator above every screen: offline / syncing / saved.
/// Hidden when online with nothing waiting.
class SyncStatusScope extends StatelessWidget {
  const SyncStatusScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService?>();
    if (sync == null) return child;
    final waiting = sync.pendingUploads;
    final (String? text, Color? color, IconData? icon) = switch (sync.state) {
      SyncState.offline => (
          '${context.l10n.syncOffline}${waiting > 0 ? ' (${context.l10n.syncFilesWaiting(waiting)})' : ''}',
          AppColors.warmAmberSoft,
          Icons.cloud_off_rounded,
        ),
      SyncState.syncing => (context.l10n.syncSyncing, AppColors.secondarySoft, Icons.sync_rounded),
      SyncState.synced => (context.l10n.syncSaved, AppColors.calmSuccessSoft, Icons.cloud_done_rounded),
      SyncState.online when waiting > 0 => (
          context.l10n.syncStillWaiting(waiting),
          AppColors.warmAmberSoft,
          Icons.cloud_upload_rounded,
        ),
      _ => (null, null, null),
    };
    if (text == null) return child;
    return Column(
      children: [
        Material(
          color: color,
          child: SafeArea(
            bottom: false,
            child: Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: AppColors.textPrimary),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
                  ],
                ),
              ),
            ),
          ),
        ),
        // The banner already took the status-bar space.
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
      ],
    );
  }
}
