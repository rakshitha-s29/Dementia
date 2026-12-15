import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/secure_pin_service.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/authentication/presentation/auth_error_banner.dart';
import 'package:dementia_care/shared/widgets/input_rules.dart';

/// Elderly-accessible 4-digit PIN unlock screen + caregiver-assisted device pairing.
class PatientPinUnlockScreen extends StatefulWidget {
  const PatientPinUnlockScreen({super.key});

  @override
  State<PatientPinUnlockScreen> createState() => _PatientPinUnlockScreenState();
}

class _PatientPinUnlockScreenState extends State<PatientPinUnlockScreen> {
  final _pairFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _pinSetupController = TextEditingController();

  String _enteredPin = '';
  bool _showPairingForm = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _pinSetupController.dispose();
    super.dispose();
  }

  Future<void> _onDigitPressed(String digit, SessionController session) async {
    if (session.isBusy || _enteredPin.length >= 4) return;
    session.clearError();

    final nextPin = '$_enteredPin$digit';
    setState(() => _enteredPin = nextPin);

    if (nextPin.length == 4) {
      final success = await session.unlockPatientWithPin(nextPin);
      if (!success && mounted) {
        setState(() => _enteredPin = '');
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    setState(
      () => _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1),
    );
  }

  Future<void> _submitPairing(SessionController session) async {
    if (!(_pairFormKey.currentState?.validate() ?? false)) return;

    final success = await session.pairPatientDevice(
      email: _emailController.text,
      password: _passwordController.text,
      pin: _pinSetupController.text,
    );
    if (success && mounted) {
      setState(() => _showPairingForm = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final paired = session.pairedPatient;
    final showPinPad = paired != null && !_showPairingForm;

    return Scaffold(
      appBar: AppBar(
        title: Text(showPinPad ? 'Patient Unlock' : 'Assisted Patient Setup'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: showPinPad
                  ? _buildPinPad(context, session, paired.displayName)
                  : _buildPairingForm(context, session, paired != null),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPinPad(
    BuildContext context,
    SessionController session,
    String displayName,
  ) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.accessibility_new_rounded,
                size: 44,
                color: AppColors.primary,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Hello, $displayName',
                style: textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Tap your 4-digit PIN to open your home',
                style: textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (index) {
            final filled = index < _enteredPin.length;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 10),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AppColors.primary : Colors.transparent,
                border: Border.all(
                  color: AppColors.primary,
                  width: 2.4,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: AppSpacing.md),
        if (session.errorMessage != null) ...[
          AuthErrorBanner(message: session.errorMessage!),
          const SizedBox(height: AppSpacing.md),
        ],
        if (session.isBusy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.6,
            children: [
              for (var d = 1; d <= 9; d++)
                _PinKeyButton(
                  label: '$d',
                  onTap: () => _onDigitPressed('$d', session),
                ),
              _PinKeyButton(
                label: 'Clear',
                isSecondary: true,
                onTap: () => setState(() => _enteredPin = ''),
              ),
              _PinKeyButton(
                label: '0',
                onTap: () => _onDigitPressed('0', session),
              ),
              _PinKeyButton(
                icon: Icons.backspace_outlined,
                isSecondary: true,
                onTap: _onBackspace,
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          icon: const Icon(Icons.admin_panel_settings_outlined),
          label: const Text('Caregiver: Pair Another Patient'),
          onPressed: session.isBusy
              ? null
              : () {
                  session.clearError();
                  setState(() {
                    _enteredPin = '';
                    _showPairingForm = true;
                  });
                },
        ),
      ],
    );
  }

  Widget _buildPairingForm(
    BuildContext context,
    SessionController session,
    bool hasExistingPairing,
  ) {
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
                  'A caregiver creates the patient profile from the Caregiver Hub, '
                  'then enters those credentials once on this phone to enable '
                  'simple 4-digit PIN unlock.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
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
            validator: (value) {
              if (value == null || !value.contains('@')) {
                return 'Enter the patient login email from Caregiver Hub.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Assisted Passcode',
              prefixIcon: Icon(Icons.vpn_key_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.length < 6) {
                return 'Enter the assisted passcode from Caregiver Hub.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _pinSetupController,
            keyboardType: TextInputType.number,
            inputFormatters: InputRules.pin,
            maxLength: 4,
            decoration: const InputDecoration(
              labelText: '4-Digit Patient PIN',
              prefixIcon: Icon(Icons.pin_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || !SecurePinService.isValidPin(value)) {
                return 'Enter the exact 4-digit PIN.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            onPressed: session.isBusy ? null : () => _submitPairing(session),
            child: session.isBusy
                ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.onPrimary,
                    ),
                  )
                : const Text('Pair Device & Unlock'),
          ),
          if (hasExistingPairing) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () {
                session.clearError();
                setState(() => _showPairingForm = false);
              },
              child: const Text('Back to 4-Digit PIN Pad'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PinKeyButton extends StatelessWidget {
  const _PinKeyButton({
    this.label,
    this.icon,
    this.isSecondary = false,
    required this.onTap,
  });

  final String? label;
  final IconData? icon;
  final bool isSecondary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: isSecondary ? AppColors.primarySoft : AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.border, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
        ),
      ),
      onPressed: onTap,
      child: icon != null
          ? Icon(icon, size: 28)
          : Text(
              label ?? '',
              style: TextStyle(
                fontSize: isSecondary ? 17 : 26,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
