import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';

/// Sends an in-app notification to the patient's primary caregiver and shows a
/// calm confirmation. Returns true when the alert was written.
Future<bool> sendCaregiverHelpAlert(
  BuildContext context, {
  required String title,
  required String body,
  String type = 'assistance_request',
}) async {
  final session = context.read<SessionController>();
  final repository = context.read<PatientDataRepository?>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final patientId = session.activePatientId;
  final caregiverUid = session.activePatient?.primaryCaregiverUid ?? '';

  void show(String message) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  if (repository == null || patientId == null || caregiverUid.isEmpty) {
    show('Could not reach your caregiver from the app. Please use the Call button.');
    return false;
  }

  try {
    final confirmed = await confirmOrQueue(repository.sendAssistanceNotification(
      recipientUid: caregiverUid,
      patientId: patientId,
      title: title,
      body: body,
      type: type,
    ));
    show(confirmed
        ? 'Your caregiver has been told. Help is on the way.'
        : 'Your message will reach your caregiver once the phone is online. '
            'If it is urgent, please use the Call button.');
    return true;
  } catch (error) {
    debugPrint('Caregiver help alert failed: $error');
    show('Could not send the message right now. Please use the Call button.');
    return false;
  }
}
