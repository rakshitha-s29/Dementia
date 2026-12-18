import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/schedule/domain/patient_task_status.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';

/// Alerts inbox plus today's and this week's activity for the selected patient.
class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key, required this.caregiverUid, required this.patient, this.clock});

  final String caregiverUid;
  final PatientProfile? patient;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<CaregiverRepository?>();
    if (repo == null) {
      return const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice());
    }
    final now = (clock ?? DateTime.now)();
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AlertsCard(caregiverUid: caregiverUid, repo: repo),
        if (patient != null) _ActivitySummary(patient: patient!, repo: repo, now: now),
        const NonDiagnosticNotice(),
      ],
    );
  }
}

class AlertsCard extends StatelessWidget {
  const AlertsCard({super.key, required this.caregiverUid, required this.repo});

  final String caregiverUid;
  final CaregiverRepository repo;

  static IconData iconFor(String type) => switch (type) {
        'missed_activity' => Icons.event_busy_rounded,
        'assistance_request' => Icons.support_agent_rounded,
        'safe_zone_exit' => Icons.location_off_rounded,
        'safe_zone_return' => Icons.where_to_vote_rounded,
        'appointment' => Icons.medical_services_rounded,
        _ => Icons.notifications_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return KeyedStreamBuilder<List<AppNotification>>(
      streamKey: caregiverUid,
      create: () => repo.watchNotifications(caregiverUid),
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <AppNotification>[];
        final unread = all.where((n) => !n.isRead).toList();
        final shown = [...unread, ...all.where((n) => n.isRead)].take(8).toList();
        return SectionCard(
          title: unread.isEmpty ? 'Alerts' : 'Alerts (${unread.length} new)',
          icon: Icons.notifications_active_rounded,
          trailing: unread.isEmpty
              ? null
              : TextButton(
                  onPressed: () => runWrite(
                    context,
                    Future.wait([for (final n in unread) repo.markNotificationRead(n.notificationId)]),
                    success: 'All alerts marked as read.',
                  ),
                  child: const Text('Mark all read'),
                ),
          child: shown.isEmpty
              ? EmptyHint(snapshot.hasError ? 'Could not load alerts: ${snapshot.error}' : 'No alerts. All is calm.')
              : Column(
                  children: [
                    for (final n in shown)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          iconFor(n.type),
                          color: n.isRead ? AppColors.textSecondary : AppColors.gentleCoral,
                        ),
                        title: Text(
                          n.title,
                          style: TextStyle(fontWeight: n.isRead ? FontWeight.w400 : FontWeight.w700),
                        ),
                        subtitle: Text('${n.body}\n${DateFormat('d MMM, h:mm a').format(n.createdAt)}'),
                        isThreeLine: true,
                        trailing: n.isRead
                            ? null
                            : IconButton(
                                tooltip: 'Mark as read',
                                icon: const Icon(Icons.done_rounded),
                                onPressed: () => runWrite(
                                  context,
                                  repo.markNotificationRead(n.notificationId),
                                  success: 'Marked as read.',
                                ),
                              ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _ActivitySummary extends StatelessWidget {
  const _ActivitySummary({required this.patient, required this.repo, required this.now});

  final PatientProfile patient;
  final CaregiverRepository repo;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return KeyedStreamBuilder<List<ScheduleActivity>>(
      streamKey: patient.patientId,
      create: () => repo.watchSchedules(patient.patientId),
      builder: (context, scheduleSnap) => KeyedStreamBuilder<List<GameSession>>(
        streamKey: patient.patientId,
        create: () => repo.watchGameSessions(patient.patientId),
        builder: (context, gameSnap) {
          final schedules = scheduleSnap.data ?? const <ScheduleActivity>[];
          final games = gameSnap.data ?? const <GameSession>[];

          (int done, int missed, int total) dayStats(DateTime day) {
            final items = PatientTaskStatus.todaysActivities(schedules, day);
            final statuses = items.map((a) => PatientTaskStatus.effectiveScheduleStatus(a, now));
            return (
              statuses.where((s) => s == 'completed').length,
              statuses.where((s) => s == 'missed').length,
              items.length,
            );
          }

          final (done, missed, total) = dayStats(now);
          final gamesToday = sessionsPlayedOn(games, now);

          return Column(
            children: [
              SectionCard(
                title: 'Today for ${patient.preferredName}',
                icon: Icons.today_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Two separate things: tasks from the daily schedule, and games.
                    Text(
                      total == 0
                          ? 'Daily schedule: nothing planned'
                          : 'Daily schedule: $done of $total tasks done${missed > 0 ? ' · $missed missed' : ''}',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text('Games played: $gamesToday of ${patient.dailyActivityLimit}', style: textTheme.titleMedium),
                    for (final s in games.where((s) => PatientTaskStatus.isSameDay(s.completedAt, now)))
                      Padding(
                        padding: const EdgeInsets.only(left: AppSpacing.sm, top: 2),
                        child: Text(
                          '• ${DateFormat.jm().format(s.completedAt)}  ${GameCatalog.byId(s.gameId)?.title ?? s.gameId}'
                          ' (${s.difficulty.label}) · ${(s.accuracy * 100).round()}%'
                          '${s.tirednessReported ? ' · felt tired' : s.stoppedEarly ? ' · stopped early' : ''}',
                        ),
                      ),
                  ],
                ),
              ),
              SectionCard(
                title: 'Last 7 Days',
                icon: Icons.date_range_rounded,
                trailing: TextButton.icon(
                  icon: const Icon(Icons.insights_rounded),
                  label: const Text('Full Reports'),
                  onPressed: () =>
                      context.push(AppRoutes.caregiverActivityReportsPath(patient.patientId, patient.preferredName)),
                ),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        icon: const Icon(Icons.summarize_rounded),
                        label: const Text('Prepare Weekly Report'),
                        onPressed: () =>
                            context.push(AppRoutes.caregiverWeeklyReportsPath(patient.patientId, patient.preferredName)),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (var i = 0; i < 7; i++)
                      Builder(builder: (context) {
                        final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
                        final (d, m, t) = dayStats(day);
                        final g = sessionsPlayedOn(games, day);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 96,
                                child: Text(i == 0 ? 'Today' : DateFormat('EEE d MMM').format(day)),
                              ),
                              Expanded(
                                child: Text(
                                  t == 0 ? 'No tasks scheduled' : '$d/$t tasks done${m > 0 ? ', $m missed' : ''}',
                                  style: TextStyle(color: m > 0 ? AppColors.warmAmber : null),
                                ),
                              ),
                              Text('$g ${g == 1 ? 'game' : 'games'}'),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
