import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/widgets/caregiver_help_action.dart';

/// Signature for opening the phone dialer; injectable for tests.
typedef PhoneDialer = Future<bool> Function(String phoneNumber);

Future<bool> _openDialer(String phoneNumber) async {
  final sanitized = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
  if (sanitized.isEmpty) return false;
  try {
    return await launchUrl(Uri(scheme: 'tel', path: sanitized));
  } catch (error) {
    debugPrint('Dialer launch failed: $error');
    return false;
  }
}

/// One-tap call to the patient's emergency contact plus a caregiver help alert.
class EmergencyHelpScreen extends StatelessWidget {
  const EmergencyHelpScreen({super.key, this.dialer});

  /// India's national emergency number.
  static const String emergencyServicesNumber = '112';

  final PhoneDialer? dialer;

  Future<void> _call(BuildContext context, String number) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await (dialer ?? _openDialer)(number);
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not open the phone. Please dial $number.')),
      );
    }
  }

  Future<void> _confirmEmergencyCall(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Call Emergency Services?'),
        content: const Text('This will call $emergencyServicesNumber for an ambulance, police, or fire help.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('No, Go Back'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gentleCoral),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Yes, Call $emergencyServicesNumber'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _call(context, emergencyServicesNumber);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final textTheme = Theme.of(context).textTheme;
    final patient = session.activePatient;
    final contactName = patient?.emergencyContactName?.trim();
    final contactPhone = patient?.emergencyContactPhone?.trim();
    final hasContact = contactPhone != null && contactPhone.isNotEmpty;
    final displayName = (contactName?.isNotEmpty ?? false) ? contactName! : 'My Contact';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Emergency'),
        actions: [
          IconButton(
            tooltip: 'Read screen aloud',
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              hasContact
                  ? 'You are safe. Tap the big green button to call $displayName. '
                      'Or tap Tell My Caregiver to send a message for help.'
                  : 'You are safe. Tap Tell My Caregiver to send a message for help.',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              ),
              child: Text(
                'Stay calm. Help is one tap away.',
                style: textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (hasContact)
              SizedBox(
                height: 96,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.calmSuccess,
                    foregroundColor: AppColors.onPrimary,
                    textStyle: textTheme.headlineSmall,
                  ),
                  icon: const Icon(Icons.phone_rounded, size: 36),
                  label: Text('Call $displayName'),
                  onPressed: () => _call(context, contactPhone),
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'No emergency phone number has been saved yet. '
                    'Ask your caregiver to add one.',
                    style: textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            if (hasContact) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(contactPhone, style: textTheme.titleMedium, textAlign: TextAlign.center),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 72,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.support_agent_rounded, size: 30),
                label: const Text('Tell My Caregiver I Need Help'),
                onPressed: () => sendCaregiverHelpAlert(
                  context,
                  title: 'Help needed now',
                  body: '${patient?.preferredName ?? 'Your patient'} pressed the Help button.',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              height: 64,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.gentleCoral,
                  side: const BorderSide(color: AppColors.gentleCoral, width: 1.6),
                ),
                icon: const Icon(Icons.local_hospital_rounded),
                label: const Text('Emergency Services ($emergencyServicesNumber)'),
                onPressed: () => _confirmEmergencyCall(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
