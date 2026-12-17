import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/patient_login_service.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';

/// The patient's sign-in email for the patient list, or nothing if unknown.
class PatientLoginEmailLine extends StatelessWidget {
  const PatientLoginEmailLine({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final service = context.watch<PatientLoginService?>();
    if (service == null) return const SizedBox.shrink();
    return StreamBuilder<PatientLogin?>(
      stream: service.watch(patientId),
      builder: (context, snap) {
        final email = snap.data?.email ?? '';
        if (email.isEmpty) return const SizedBox.shrink();
        return Text('Login: $email', style: Theme.of(context).textTheme.bodySmall);
      },
    );
  }
}

/// Sign-in email and passcode for the selected patient, with a passcode reset.
class PatientLoginCard extends StatefulWidget {
  const PatientLoginCard({super.key, required this.patient});

  final PatientProfile patient;

  @override
  State<PatientLoginCard> createState() => _PatientLoginCardState();
}

class _PatientLoginCardState extends State<PatientLoginCard> {
  bool _showPasscode = false;
  bool _resetting = false;
  Stream<PatientLogin?>? _stream;
  String? _streamFor;

  Stream<PatientLogin?>? _loginStream(PatientLoginService? service) {
    if (service == null) return null;
    if (_streamFor != widget.patient.patientId) {
      _streamFor = widget.patient.patientId;
      _stream = service.watch(widget.patient.patientId);
      _showPasscode = false;
    }
    return _stream;
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$label copied.')));
  }

  Future<void> _reset(PatientLoginService service) async {
    final name = widget.patient.preferredName;
    final choice = await showDialog<String?>(
      context: context,
      builder: (_) => _ResetDialog(name: name),
    );
    if (choice == null || !mounted) return;

    final session = context.read<SessionController>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _resetting = true);
    try {
      final login = await service.resetPasscode(widget.patient.patientId, passcode: choice.isEmpty ? null : choice);
      await session.updatePairedLogin(
        patientId: widget.patient.patientId,
        email: login.email,
        passcode: login.passcode,
      );
      if (!mounted) return;
      setState(() => _showPasscode = true);
      messenger.showSnackBar(SnackBar(content: Text('New passcode for $name: ${login.passcode}')));
    } on PatientLoginFailure catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not reset the passcode: $e')));
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<PatientLoginService?>();
    final stream = _loginStream(service);
    if (service == null || stream == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;

    return SectionCard(
      title: 'Login Details',
      icon: Icons.key_rounded,
      child: StreamBuilder<PatientLogin?>(
        stream: stream,
        builder: (context, snap) {
          final login = snap.data;
          final resetButton = OutlinedButton.icon(
            icon: _resetting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.lock_reset_rounded),
            label: Text(_resetting ? 'Resetting…' : 'Reset Passcode'),
            onPressed: _resetting ? null : () => _reset(service),
          );
          if (snap.connectionState == ConnectionState.waiting && login == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Text('Could not load the login details: ${snap.error}', style: textTheme.bodyMedium);
          }
          if (login == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No login details were saved for ${widget.patient.preferredName} '
                  '(this profile was made before they were kept). Reset the passcode to see the email and a new passcode.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                resetButton,
              ],
            );
          }
          final hidden = '•' * 10;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DetailRow(
                label: 'Email',
                value: login.email,
                actions: [
                  IconButton(
                    tooltip: 'Copy email',
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () => _copy('Email', login.email),
                  ),
                ],
              ),
              _DetailRow(
                label: 'Passcode',
                value: _showPasscode ? login.passcode : hidden,
                actions: [
                  IconButton(
                    tooltip: _showPasscode ? 'Hide passcode' : 'Show passcode',
                    icon: Icon(_showPasscode ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                    onPressed: () => setState(() => _showPasscode = !_showPasscode),
                  ),
                  IconButton(
                    tooltip: 'Copy passcode',
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () => _copy('Passcode', login.passcode),
                  ),
                ],
              ),
              if (login.updatedAt.year > 1970)
                Text(
                  'Last changed ${DateFormat('d MMM y, h:mm a').format(login.updatedAt)}',
                  style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
              if (!login.email.trim().toLowerCase().endsWith('@smriticare.local')) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${widget.patient.preferredName} can also sign in with Google using this Gmail. '
                  'If the passcode stops working (after a Google sign-in or a password-reset email), '
                  'tap Reset Passcode to set one you can both see again.',
                  style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Align(alignment: Alignment.centerLeft, child: resetButton),
            ],
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, required this.actions});

  final String label;
  final String value;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        SizedBox(width: 90, child: Text(label, style: textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary))),
        Expanded(child: SelectableText(value, style: textTheme.titleMedium)),
        ...actions,
      ],
    );
  }
}

/// Asks for a new passcode; returns '' for a made-up one, null when cancelled.
class _ResetDialog extends StatefulWidget {
  const _ResetDialog({required this.name});

  final String name;

  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  final _typed = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reset ${widget.name}\'s passcode?'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Leave the box empty to get an easy passcode like "Mango-River-42", or type your own.'),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _typed,
                decoration: const InputDecoration(labelText: 'New passcode (optional)'),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return null;
                  return t.length < 6 || t.length > 64 ? 'Use 6 to 64 characters.' : null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'The old passcode stops working. A phone already paired with ${widget.name} must be paired again '
                'with the new passcode (this device is updated for you).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) Navigator.of(context).pop(_typed.text.trim());
          },
          child: const Text('Reset Passcode'),
        ),
      ],
    );
  }
}
