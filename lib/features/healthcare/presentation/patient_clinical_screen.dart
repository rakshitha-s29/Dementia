import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/constants/app_routes.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/features/health_data/presentation/caregiver_health_card.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/non_diagnostic_notice.dart';

/// Opens the phone dialer; injectable for tests.
typedef Dialer = Future<bool> Function(String phone);

Future<bool> _dial(String phone) async {
  final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return false;
  try {
    return await launchUrl(Uri(scheme: 'tel', path: digits));
  } catch (_) {
    return false;
  }
}

/// An assigned patient as seen by a healthcare professional.
class PatientClinicalScreen extends StatelessWidget {
  const PatientClinicalScreen({super.key, required this.patientId, this.dialer, this.clock});

  final String patientId;
  final Dialer? dialer;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<HealthcareRepository?>();
    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Patient')),
        body: const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice()),
      );
    }
    return KeyedStreamBuilder<PatientProfile?>(
      streamKey: patientId,
      create: () => repo.watchPatient(patientId),
      builder: (context, snap) {
        final p = snap.data;
        return Scaffold(
          appBar: AppBar(title: Text(p?.fullName ?? 'Patient')),
          body: p == null
              ? Center(
                  child: snap.hasError
                      ? const Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: Text('You do not have access to this patient, or it no longer exists.'),
                        )
                      : const CircularProgressIndicator(),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    _Summary(patient: p),
                    _EmergencyContactCard(patient: p, dialer: dialer ?? _dial),
                    _ClinicalCard(patient: p, repo: repo),
                    CaregiverHealthCard(patient: p, clock: clock, forDoctor: true),
                    _EngagementCard(patientId: p.patientId, now: (clock ?? DateTime.now)()),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.description_rounded),
                          label: const Text('Medical Reports'),
                          onPressed: () => context.push(AppRoutes.healthcareReportsPath(p.patientId)),
                        ),
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.event_rounded),
                          label: const Text('Appointments'),
                          onPressed: () => context.push(AppRoutes.healthcareAppointmentsPath(p.patientId)),
                        ),
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.summarize_rounded),
                          label: const Text('Weekly Reports'),
                          onPressed: () =>
                              context.push(AppRoutes.healthcareWeeklyReportsPath(p.patientId, p.preferredName)),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const NonDiagnosticNotice(),
                  ],
                ),
        );
      },
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.patient});

  final PatientProfile patient;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SectionCard(
      title: patient.preferredName,
      icon: Icons.person_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(patient.fullName, style: textTheme.titleMedium),
          if (patient.age != null) Text('Age ${patient.age}'),
          Text('Language: ${patient.preferredLanguage == 'kn' ? 'Kannada' : 'English'}'),
        ],
      ),
    );
  }
}

class _EmergencyContactCard extends StatelessWidget {
  const _EmergencyContactCard({required this.patient, required this.dialer});

  final PatientProfile patient;
  final Dialer dialer;

  @override
  Widget build(BuildContext context) {
    final name = patient.emergencyContactName?.trim();
    final phone = patient.emergencyContactPhone?.trim();
    final hasPhone = phone != null && phone.isNotEmpty;
    return SectionCard(
      title: 'Emergency Contact',
      icon: Icons.contact_phone_rounded,
      child: hasPhone
          ? Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (name?.isNotEmpty ?? false) Text(name!, style: Theme.of(context).textTheme.titleMedium),
                      Text(phone),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.calmSuccess),
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Call'),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    if (!await dialer(phone)) {
                      messenger.showSnackBar(SnackBar(content: Text('Could not open the phone. Please dial $phone.')));
                    }
                  },
                ),
              ],
            )
          : const EmptyHint('No emergency contact has been saved by the caregiver.'),
    );
  }
}

class _ClinicalCard extends StatelessWidget {
  const _ClinicalCard({required this.patient, required this.repo});

  final PatientProfile patient;
  final HealthcareRepository repo;

  @override
  Widget build(BuildContext context) {
    final info = patient.clinicalInfo;
    final textTheme = Theme.of(context).textTheme;
    Widget row(String label, String? value) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.labelLarge?.copyWith(color: AppColors.textSecondary)),
              Text((value?.isNotEmpty ?? false) ? value! : '—', style: textTheme.bodyLarge),
            ],
          ),
        );
    final cap = DifficultyLevel.fromValue(patient.maxAllowedDifficulty);
    return SectionCard(
      title: 'Clinical Record',
      icon: Icons.medical_information_rounded,
      trailing: TextButton.icon(
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Edit'),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ClinicalRecordForm(patient: patient, repo: repo),
        )),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row('Severity category (clinician-recorded)', SeverityCategories.label(patient.clinicianSeverityCategory)),
          row('Diagnosis note', patient.clinicianDiagnosisNote),
          row('Conditions', info?.conditions),
          row('Medications', info?.medications),
          row('Allergies', info?.allergies),
          row('Care notes', info?.careNotes),
          row('Highest game level allowed', cap.label),
          if (info?.reviewedAt != null)
            Text(
              'Last updated ${DateFormat('d MMM y, h:mm a').format(info!.reviewedAt!)}',
              style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _EngagementCard extends StatelessWidget {
  const _EngagementCard({required this.patientId, required this.now});

  final String patientId;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final games = context.watch<GameRepository?>();
    if (games == null) return const SizedBox.shrink();
    return KeyedStreamBuilder<List<GameSession>>(
      streamKey: patientId,
      create: () => games.watchSessions(patientId),
      builder: (context, snap) {
        final weekAgo = now.subtract(const Duration(days: 7));
        final recent = (snap.data ?? const <GameSession>[]).where((s) => s.completedAt.isAfter(weekAgo)).toList();
        final avg = recent.isEmpty ? null : recent.map((s) => s.accuracy).reduce((a, b) => a + b) / recent.length;
        final byGame = <String, int>{};
        for (final s in recent) {
          byGame[s.gameId] = (byGame[s.gameId] ?? 0) + 1;
        }
        return SectionCard(
          title: 'Game Activity (last 7 days)',
          icon: Icons.extension_rounded,
          child: recent.isEmpty
              ? const EmptyHint('No games played in the last 7 days.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${recent.length} games · average accuracy ${(avg! * 100).round()}%'),
                    for (final MapEntry(:key, :value) in byGame.entries)
                      Text('${GameCatalog.byId(key)?.title ?? key}: $value'),
                    const SizedBox(height: 4),
                    Text(
                      'Engagement only. Game results are not a clinical or cognitive assessment.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

/// Edits the clinician-owned fields of a patient profile.
class ClinicalRecordForm extends StatefulWidget {
  const ClinicalRecordForm({super.key, required this.patient, required this.repo});

  final PatientProfile patient;
  final HealthcareRepository repo;

  @override
  State<ClinicalRecordForm> createState() => _ClinicalRecordFormState();
}

class _ClinicalRecordFormState extends State<ClinicalRecordForm> {
  late final _diagnosis = TextEditingController(text: widget.patient.clinicianDiagnosisNote);
  late final _conditions = TextEditingController(text: widget.patient.clinicalInfo?.conditions);
  late final _medications = TextEditingController(text: widget.patient.clinicalInfo?.medications);
  late final _allergies = TextEditingController(text: widget.patient.clinicalInfo?.allergies);
  late final _careNotes = TextEditingController(text: widget.patient.clinicalInfo?.careNotes);
  late String _severity = SeverityCategories.values.contains(widget.patient.clinicianSeverityCategory)
      ? widget.patient.clinicianSeverityCategory!
      : SeverityCategories.values.first;
  late DifficultyLevel _cap = DifficultyLevel.fromValue(widget.patient.maxAllowedDifficulty);
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_diagnosis, _conditions, _medications, _allergies, _careNotes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final saved = await runWrite(
      context,
      widget.repo.updateClinicalRecord(
        widget.patient.patientId,
        diagnosisNote: trimmedOrNull(_diagnosis.text),
        severityCategory: _severity,
        maxAllowedDifficulty: _cap.name,
        clinicalInfo: ClinicalInfo(
          conditions: trimmedOrNull(_conditions.text),
          medications: trimmedOrNull(_medications.text),
          allergies: trimmedOrNull(_allergies.text),
          careNotes: trimmedOrNull(_careNotes.text),
          reviewedByUid: context.read<SessionController>().currentUser?.uid,
          reviewedAt: DateTime.now(),
        ),
      ),
      success: 'Clinical record saved.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label, {String? hint}) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: TextField(
            controller: c,
            minLines: 2,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: label, hintText: hint, alignLabelWithHint: true),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text('Clinical Record · ${widget.patient.preferredName}')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _severity,
            decoration: const InputDecoration(labelText: 'Severity category (clinician-recorded)'),
            items: [
              for (final v in SeverityCategories.values)
                DropdownMenuItem(value: v, child: Text(SeverityCategories.label(v))),
            ],
            onChanged: (v) => setState(() => _severity = v ?? _severity),
          ),
          const SizedBox(height: AppSpacing.sm),
          field(_diagnosis, 'Diagnosis note'),
          field(_conditions, 'Conditions', hint: 'e.g. Hypertension, Type 2 diabetes'),
          field(_medications, 'Medications', hint: 'Name, dose, and timing'),
          field(_allergies, 'Allergies'),
          field(_careNotes, 'Care notes', hint: 'Guidance for caregivers'),
          DropdownButtonFormField<DifficultyLevel>(
            isExpanded: true,
            initialValue: _cap,
            decoration: const InputDecoration(labelText: 'Highest game level allowed'),
            items: [
              for (final l in DifficultyLevel.values) DropdownMenuItem(value: l, child: Text(l.label)),
            ],
            onChanged: (v) => setState(() => _cap = v ?? _cap),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'The patient will only be offered game levels up to this one.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_rounded),
            label: Text(_saving ? 'Saving…' : 'Save Clinical Record'),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
