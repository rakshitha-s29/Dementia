import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/app_constants.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/user_role.dart';

/// Phase 1 entry screen allowing role-based shell preview before Phase 2
/// integrates Firebase Authentication (PIN-assisted patient, caregiver, and
/// healthcare logins).
class RoleEntryScreen extends StatelessWidget {
  const RoleEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final session = context.watch<SessionController>();

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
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
                      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                    ),
                    child: Column(
                      children: [
                        const Icon(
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
                    'Choose Your Role',
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Phase 1 Foundation Preview: Firebase Authentication will replace this selector in Phase 2.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _RoleCard(
                    role: UserRole.patient,
                    icon: Icons.accessibility_new_rounded,
                    accentColor: AppColors.primary,
                    onTap: () => session.enterRolePreview(UserRole.patient),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _RoleCard(
                    role: UserRole.caregiver,
                    icon: Icons.family_restroom_rounded,
                    accentColor: AppColors.secondary,
                    onTap: () => session.enterRolePreview(UserRole.caregiver),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _RoleCard(
                    role: UserRole.healthcare,
                    icon: Icons.medical_information_rounded,
                    accentColor: AppColors.warmAmber,
                    onTap: () => session.enterRolePreview(UserRole.healthcare),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: SwitchListTile(
                      title: const Text('High-Contrast Mode'),
                      subtitle: const Text('Stronger borders and dark text'),
                      value: session.highContrast,
                      onChanged: (_) => session.toggleHighContrast(),
                    ),
                  ),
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
  });

  final UserRole role;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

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
                    Text(role.subtitle, style: textTheme.bodyMedium),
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
