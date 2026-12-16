import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/safe_zone/presentation/patient_safe_zone_card.dart';
import 'package:dementia_care/shared/widgets/accessible_action_card.dart';

/// Simplified, high-contrast home screen for elderly patients.
class PatientDashboardScreen extends StatelessWidget {
  const PatientDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final textTheme = Theme.of(context).textTheme;
    final formattedDate = DateFormat('EEEE, d MMMM y').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Home'),
        actions: [
          IconButton(
            tooltip: 'Read screen aloud',
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              '${session.activePatient != null ? 'Good day, ${session.activePatient!.preferredName}. ' : 'Good day. '}'
              'Today is $formattedDate. '
              'Tap a large button to open Memory Lane, My People, My Journal, Cognitive Games, '
              'Daily Schedule, Reminders, Profile, or Help and Emergency.',
            ),
          ),
          IconButton(
            tooltip: 'Toggle larger text',
            icon: const Icon(Icons.text_fields_rounded, size: 28),
            onPressed: () {
              final nextScale = session.textScale >= 1.25 ? 1.0 : 1.25;
              session.setTextScale(nextScale);
            },
          ),
          IconButton(
            tooltip: 'Lock screen',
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
                          ? 'Good Day, ${session.activePatient!.preferredName}'
                          : session.currentUser != null
                              ? 'Good Day, ${session.currentUser!.displayName}'
                              : 'Good Day',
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
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 600 ? 3 : 2;
                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: AppSpacing.sm,
                    mainAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 0.95,
                    children: [
                      AccessibleActionCard(
                        title: 'Memory Lane',
                        subtitle: 'Family photos & stories',
                        icon: Icons.photo_album_rounded,
                        onTap: () => context.push(AppRoutes.memoryLane),
                      ),
                      AccessibleActionCard(
                        title: 'My People',
                        subtitle: 'Familiar faces',
                        icon: Icons.people_alt_rounded,
                        accentColor: AppColors.secondary,
                        iconBackgroundColor: AppColors.secondarySoft,
                        onTap: () => context.push(AppRoutes.myPeople),
                      ),
                      AccessibleActionCard(
                        title: 'My Journal',
                        subtitle: 'Notes & voice thoughts',
                        icon: Icons.book_rounded,
                        onTap: () => context.push(AppRoutes.myJournal),
                      ),
                      AccessibleActionCard(
                        title: 'Cognitive Games',
                        subtitle: 'Gentle daily puzzles',
                        icon: Icons.extension_rounded,
                        accentColor: AppColors.calmSuccess,
                        iconBackgroundColor: AppColors.calmSuccessSoft,
                        onTap: () => context.push(AppRoutes.cognitiveGames),
                      ),
                      AccessibleActionCard(
                        title: 'Daily Schedule',
                        subtitle: 'Today’s activities',
                        icon: Icons.calendar_today_rounded,
                        accentColor: AppColors.secondary,
                        iconBackgroundColor: AppColors.secondarySoft,
                        onTap: () => context.push(AppRoutes.patientSchedule),
                      ),
                      AccessibleActionCard(
                        title: 'Reminders',
                        subtitle: 'Upcoming alerts',
                        icon: Icons.notifications_active_rounded,
                        accentColor: AppColors.warmAmber,
                        iconBackgroundColor: AppColors.warmAmberSoft,
                        onTap: () => context.push(AppRoutes.patientReminders),
                      ),
                      AccessibleActionCard(
                        title: 'Profile',
                        subtitle: 'Text size & language',
                        icon: Icons.person_rounded,
                        onTap: () => context.push(AppRoutes.patientProfile),
                      ),
                      AccessibleActionCard(
                        title: 'Help & Emergency',
                        subtitle: 'Call caregiver or doctor',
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
