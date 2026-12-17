import 'package:dementia_care/features/authentication/presentation/account_access_buttons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/authentication/presentation/auth_error_banner.dart';

/// Patient entry: one tap to open a paired phone, or caregiver-assisted
/// pairing (setup email + passcode) for a phone that isn't paired yet.
class PatientUnlockScreen extends StatefulWidget {
  const PatientUnlockScreen({super.key});

  @override
  State<PatientUnlockScreen> createState() => _PatientUnlockScreenState();
}

class _PatientUnlockScreenState extends State<PatientUnlockScreen> {
  final _pairFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPairingForm = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitPairing(SessionController session) async {
    if (!(_pairFormKey.currentState?.validate() ?? false)) return;
    final success = await session.pairPatientDevice(
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (success && mounted) setState(() => _showPairingForm = false);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final paired = session.pairedPatient;
    final showOpen = paired != null && !_showPairingForm;

    return Scaffold(
      appBar: AppBar(title: Text(showOpen ? 'Welcome' : 'Assisted Patient Setup')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: showOpen
                  ? _buildOpenHome(context, session, paired.displayName)
                  : _buildPairingForm(context, session, paired != null),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOpenHome(BuildContext context, SessionController session, String displayName) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: Column(
            children: [
              Icon(Icons.accessibility_new_rounded, size: 56, color: AppColors.primary),
              const SizedBox(height: AppSpacing.xs),
              Text('Hello, $displayName', style: textTheme.headlineMedium, textAlign: TextAlign.center),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (session.errorMessage != null) ...[
          AuthErrorBanner(message: session.errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],
        SizedBox(
          height: 96,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(textStyle: textTheme.headlineSmall),
            icon: session.isBusy
                ? SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.onPrimary),
                  )
                : const Icon(Icons.home_rounded, size: 36),
            label: const Text('Open My Home'),
            onPressed: session.isBusy
                ? null
                : () {
                    session.clearError();
                    session.openPairedPatientHome();
                  },
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        OutlinedButton.icon(
          icon: const Icon(Icons.admin_panel_settings_outlined),
          label: const Text('Caregiver: Pair Another Patient'),
          onPressed: session.isBusy
              ? null
              : () {
                  session.clearError();
                  setState(() => _showPairingForm = true);
                },
        ),
      ],
    );
  }

  Widget _buildPairingForm(BuildContext context, SessionController session, bool hasExistingPairing) {
    final textTheme = Theme.of(context).textTheme;
    return Form(
      key: _pairFormKey,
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
                Text('Caregiver-Assisted Setup', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'A caregiver creates the patient profile in the Caregiver Hub, then enters the setup '
                  'email and passcode here once. After that, this phone opens the patient\'s home with one tap.',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (session.errorMessage != null) ...[
            AuthErrorBanner(message: session.errorMessage!),
            const SizedBox(height: AppSpacing.md),
          ],
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Patient Login Email',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) =>
                value == null || !value.contains('@') ? 'Enter the patient login email from Caregiver Hub.' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitPairing(session),
            decoration: const InputDecoration(
              labelText: 'Assisted Passcode',
              prefixIcon: Icon(Icons.vpn_key_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) =>
                value == null || value.length < 6 ? 'Enter the assisted passcode from Caregiver Hub.' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            onPressed: session.isBusy ? null : () => _submitPairing(session),
            child: session.isBusy
                ? SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.onPrimary),
                  )
                : const Text('Pair This Phone & Open'),
          ),
          ForgotPasswordButton(emailController: _emailController, label: 'Forgot passcode?'),
          const GoogleSignInSection(
            role: UserRole.patient,
            hint: 'If your caregiver added you with your own Gmail, sign in with it here.',
          ),
          if (hasExistingPairing) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () {
                session.clearError();
                setState(() => _showPairingForm = false);
              },
              child: const Text('Back'),
            ),
          ],
        ],
      ),
    );
  }
}
