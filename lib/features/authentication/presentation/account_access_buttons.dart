import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/models.dart';

/// "or" divider plus a "Continue with Google" button. Hidden when the sign-in
/// service can't do Google sign-in (offline builds, tests).
class GoogleSignInSection extends StatelessWidget {
  const GoogleSignInSection({super.key, required this.role, this.hint});

  final UserRole role;

  /// A line under the button, e.g. who can use it.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (session.accountAccess == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text('or', style: textTheme.bodyMedium),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          icon: const _GoogleMark(),
          label: const Text('Continue with Google'),
          onPressed: session.isBusy ? null : () => session.signInWithGoogle(role),
        ),
        if (hint != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(hint!, style: textTheme.bodyMedium, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}

/// A plain "G" in a circle: no logo asset needed.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.border, width: 1.5)),
        child: Text('G', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.secondary)),
      );
}

/// "Forgot password?" link: asks for the email (pre-filled) and sends a
/// reset link to it.
class ForgotPasswordButton extends StatelessWidget {
  const ForgotPasswordButton({super.key, required this.emailController, this.label = 'Forgot password?'});

  final TextEditingController emailController;
  final String label;

  Future<void> _open(BuildContext context) async {
    final session = context.read<SessionController>();
    final messenger = ScaffoldMessenger.of(context);
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ResetEmailDialog(initial: emailController.text.trim()),
    );
    if (email == null) return;
    final problem = await session.sendPasswordReset(email);
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: Text(
        problem ??
            'If an account uses $email, a reset link is on its way. Check the inbox and the spam folder, '
                'then sign in with the new password.',
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<SessionController>().accountAccess == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(onPressed: () => _open(context), child: Text(label)),
    );
  }
}

class _ResetEmailDialog extends StatefulWidget {
  const _ResetEmailDialog({required this.initial});

  final String initial;

  @override
  State<_ResetEmailDialog> createState() => _ResetEmailDialogState();
}

class _ResetEmailDialogState extends State<_ResetEmailDialog> {
  late final TextEditingController _email = TextEditingController(text: widget.initial);
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _send() {
    if (_formKey.currentState!.validate()) Navigator.of(context).pop(_email.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Reset Password'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('We\'ll email a link to set a new password.'),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _email,
                autofocus: widget.initial.isEmpty,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Address', border: OutlineInputBorder()),
                validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email address.' : null,
                onFieldSubmitted: (_) => _send(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: _send, child: const Text('Send Reset Link')),
        ],
      );
}
