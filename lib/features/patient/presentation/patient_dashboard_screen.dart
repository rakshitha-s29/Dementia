import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:dementia_care/features/health_data/presentation/patient_health_card.dart';
import 'package:dementia_care/features/health_data/presentation/patient_sleep_card.dart';
import 'package:dementia_care/features/nfc_tags/presentation/patient_nfc_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/safe_zone/presentation/patient_safe_zone_card.dart';
import 'package:dementia_care/shared/widgets/accessible_action_card.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// Simplified, high-contrast home screen for elderly patients.
class PatientDashboardScreen extends StatelessWidget {
  const PatientDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final textTheme = Theme.of(context).textTheme;
    final l = context.l10n;
    final formattedDate = DateFormat.yMMMMEEEEd(Localizations.localeOf(context).toLanguageTag()).format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text(l.homeTitle),
        actions: [
          IconButton(
            tooltip: l.readScreenAloud,
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              l.homeSpeech(
                session.activePatient != null
                    ? '${l.greetingNamed(session.activePatient!.preferredName)}.'
                    : '${l.greeting}.',
                formattedDate,
              ),
            ),
          ),
          IconButton(
            tooltip: l.toggleLargerText,
            icon: const Icon(Icons.text_fields_rounded, size: 28),
            onPressed: () {
              final nextScale = session.textScale >= 1.25 ? 1.0 : 1.25;
              session.setTextScale(nextScale);
            },
          ),
          IconButton(
            tooltip: l.lockScreen,
            icon: const Icon(Icons.logout_rounded, size: 26),
            onPressed: () => session.signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.activePatient != null
                          ? l.greetingNamed(session.activePatient!.preferredName)
                          : session.currentUser != null
                              ? l.greetingNamed(session.currentUser!.displayName)
                              : l.greeting,
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formattedDate,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const PatientSafeZoneCard(),
              const HealthAutoSync(),
              const NfcTapListener(),
              const PatientSleepCard(),
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 600 ? 3 : 2;
                  // Rows of equal-height tiles that grow with their text, so
                  // longer labels (Kannada, large system font) are never cut off.
                  return _TileRows(
                    columns: crossAxisCount,
                    children: [
                      AccessibleActionCard(
                        title: l.memoryLaneTitle,
                        subtitle: l.memoryLaneSubtitle,
                        icon: Icons.photo_album_rounded,
                        onTap: () => context.push(AppRoutes.memoryLane),
                      ),
                      AccessibleActionCard(
                        title: l.myPeopleTitle,
                        subtitle: l.myPeopleSubtitle,
                        icon: Icons.people_alt_rounded,
                        accentColor: AppColors.secondary,
                        iconBackgroundColor: AppColors.secondarySoft,
                        onTap: () => context.push(AppRoutes.myPeople),
                      ),
                      AccessibleActionCard(
                        title: l.myJournalTitle,
                        subtitle: l.myJournalSubtitle,
                        icon: Icons.book_rounded,
                        onTap: () => context.push(AppRoutes.myJournal),
                      ),
                      AccessibleActionCard(
                        title: l.gamesTitle,
                        subtitle: l.gamesSubtitle,
                        icon: Icons.extension_rounded,
                        accentColor: AppColors.calmSuccess,
                        iconBackgroundColor: AppColors.calmSuccessSoft,
                        onTap: () => context.push(AppRoutes.cognitiveGames),
                      ),
                      AccessibleActionCard(
                        title: l.scheduleTitle,
                        subtitle: l.scheduleSubtitle,
                        icon: Icons.calendar_today_rounded,
                        accentColor: AppColors.secondary,
                        iconBackgroundColor: AppColors.secondarySoft,
                        onTap: () => context.push(AppRoutes.patientSchedule),
                      ),
                      AccessibleActionCard(
                        title: l.remindersTitle,
                        subtitle: l.remindersSubtitle,
                        icon: Icons.notifications_active_rounded,
                        accentColor: AppColors.warmAmber,
                        iconBackgroundColor: AppColors.warmAmberSoft,
                        onTap: () => context.push(AppRoutes.patientReminders),
                      ),
                      AccessibleActionCard(
                        title: l.profileTitle,
                        subtitle: l.profileSubtitle,
                        icon: Icons.person_rounded,
                        onTap: () => context.push(AppRoutes.patientProfile),
                      ),
                      AccessibleActionCard(
                        title: l.helpTitle,
                        subtitle: l.helpSubtitle,
                        icon: Icons.phone_in_talk_rounded,
                        accentColor: AppColors.gentleCoral,
                        iconBackgroundColor: AppColors.gentleCoralSoft,
                        onTap: () => context.push(AppRoutes.emergencyHelp),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TileRows extends StatelessWidget {
  const _TileRows({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpacing.sm));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var j = i; j < i + columns; j++) ...[
              if (j > i) const SizedBox(width: AppSpacing.sm),
              Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
            ],
          ],
        ),
      ));
    }
    return Column(children: rows);
  }
}
