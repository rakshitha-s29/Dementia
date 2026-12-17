import 'package:go_router/go_router.dart';
import 'package:dementia_care/shared/widgets/dark_mode_toggle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_constants.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/user_role.dart';

/// Unified entry screen directing users to role-specific Firebase authentication.
class RoleEntryScreen extends StatelessWidget {
  const RoleEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final session = context.watch<SessionController>();

    return Scaffold(
      body: SafeArea(
        child: session.isInitializing
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: AppSpacing.md),
                    Text('Checking your session...'),
                  ],
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.cardRadius),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.favorite_rounded,
                                size: 48,
                                color: AppColors.primary,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                AppConstants.appName,
                                style: textTheme.headlineMedium,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                AppConstants.appTagline,
                                style: textTheme.bodyLarge,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Sign In by Role',
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          session.pairedPatient != null
                              ? 'Paired patient on this device: ${session.pairedPatient!.displayName}.'
                              : 'Select your role to sign in securely with Firebase Authentication.',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _RoleCard(
                          role: UserRole.patient,
                          icon: Icons.accessibility_new_rounded,
                          accentColor: AppColors.primary,
                          subtitleOverride: session.pairedPatient != null
                              ? 'Open ${session.pairedPatient!.displayName}\'s home'
                              : null,
                          onTap: () {
                            session.clearError();
                            context.push(AppRoutes.patientAuth);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _RoleCard(
                          role: UserRole.caregiver,
                          icon: Icons.family_restroom_rounded,
                          accentColor: AppColors.secondary,
                          onTap: () {
                            session.clearError();
                            context.push(AppRoutes.caregiverAuth);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _RoleCard(
                          role: UserRole.healthcare,
                          icon: Icons.medical_information_rounded,
                          accentColor: AppColors.warmAmber,
                          onTap: () {
                            session.clearError();
                            context.push(AppRoutes.healthcareAuth);
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Card(
                          child: SwitchListTile(
                            title: const Text('High-Contrast Mode'),
                            subtitle:
                                const Text('Stronger borders and dark text'),
                            value: session.highContrast,
                            onChanged: (_) => session.toggleHighContrast(),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        const Card(child: DarkModeSwitch()),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.role,
    required this.icon,
    required this.accentColor,
    required this.onTap,
    this.subtitleOverride,
  });

  final UserRole role;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;
  final String? subtitleOverride;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: accentColor.withValues(alpha: 0.14),
                child: Icon(icon, size: 30, color: accentColor),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(role.displayName, style: textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      subtitleOverride ?? role.subtitle,
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
