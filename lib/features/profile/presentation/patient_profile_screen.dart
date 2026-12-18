import 'package:dementia_care/shared/widgets/dark_mode_toggle.dart';
import 'package:dementia_care/features/health_data/presentation/patient_health_card.dart';
import 'package:dementia_care/features/nfc_tags/presentation/patient_nfc_card.dart';
import 'package:dementia_care/features/profile/data/profile_repository.dart';
import 'package:dementia_care/features/profile/domain/about_me.dart';
import 'package:dementia_care/features/profile/presentation/about_me_card.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/safe_zone/presentation/patient_safe_zone_card.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// Patient profile with text size, high contrast, read-aloud, and language.
class PatientProfileScreen extends StatelessWidget {
  const PatientProfileScreen({super.key});

  static const _textSizes = <(String, double)>[
    ('Normal', 1.0),
    ('Large', 1.25), // matches the dashboard's quick text-size toggle
    ('Largest', 1.35),
  ];

  Future<void> _changeLanguage(BuildContext context, String code) async {
    final session = context.read<SessionController>();
    final repository = context.read<PatientDataRepository?>();
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    if (session.languageCode == code) return;
    session.setLanguageCode(code);

    final uid = session.currentUser?.uid;
    if (repository == null || uid == null) return;
    try {
      await confirmOrQueue(repository.updateLanguagePreference(
        uid: uid,
        patientId: session.activePatientId ?? '',
        languageCode: code,
      ));
    } catch (error) {
      debugPrint('Language preference sync failed: $error');
      messenger.showSnackBar(
        SnackBar(content: Text(l.languageSyncLater)),
      );
    }
  }

  void _toggleReadAloud(BuildContext context) {
    final session = context.read<SessionController>();
    if (session.ttsEnabled) {
      context.read<TtsService>().stop();
    }
    session.toggleTts();
    if (session.ttsEnabled) {
      context.speakAloud(context.l10n.readAloudOn, announceWhenOff: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final profiles = context.watch<ProfileRepository?>();
    final patientId = session.activePatientId;
    // Live profile, so About Me edits (here or by a caregiver) show at once.
    return StreamBuilder<PatientProfile?>(
      stream: profiles == null || patientId == null ? null : profiles.watchPatient(patientId),
      builder: (context, snap) => _build(context, session, snap.data ?? session.activePatient, profiles),
    );
  }

  Widget _build(BuildContext context, SessionController session, PatientProfile? patient, ProfileRepository? profiles) {
    final textTheme = Theme.of(context).textTheme;
    final l = context.l10n;
    final name = patient?.preferredName ?? session.currentUser?.displayName ?? context.l10n.friend;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.profileTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.readScreenAloud,
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              context.l10n.profileSpeech(name),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.primarySoft,
                      child: Icon(Icons.person_rounded, size: 40, color: AppColors.primary),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: textTheme.headlineSmall),
                          if (patient != null && patient.fullName != patient.preferredName)
                            Text(patient.fullName, style: textTheme.bodyLarge),
                          if (patient?.age != null)
                            Text(context.l10n.ageValue(patient!.age!), style: textTheme.bodyLarge),
                          if (genderLabel(l, patient?.gender).isNotEmpty)
                            Text(genderLabel(l, patient?.gender), style: textTheme.bodyLarge),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (patient != null && profiles != null) ...[
              const SizedBox(height: AppSpacing.md),
              AboutMeCard(
                patient: patient,
                onSave: (gender, about) => profiles.saveAboutMe(patient.patientId, gender: gender, aboutMe: about),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            _SectionHeading(icon: Icons.extension_rounded, title: l.addOnsTitle, intro: l.addOnsIntro),
            const PatientHealthCard(),
            const SizedBox(height: AppSpacing.sm),
            const PatientNfcCard(),
            const SizedBox(height: AppSpacing.lg),
            _SectionHeading(icon: Icons.settings_rounded, title: l.settingsTitle),
            Text(context.l10n.textSize, style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            SegmentedButton<double>(
              showSelectedIcon: false,
              segments: [
                for (final (label, scale) in _textSizes)
                  ButtonSegment(
                    value: scale,
                    label: Text(switch (label) {
                      'Normal' => context.l10n.textSizeNormal,
                      'Large' => context.l10n.textSizeLarge,
                      _ => context.l10n.textSizeLargest,
                    }),
                  ),
              ],
              selected: {
                _textSizes
                    .map((e) => e.$2)
                    .reduce((a, b) => (session.textScale - a).abs() <= (session.textScale - b).abs() ? a : b),
              },
              onSelectionChanged: (selection) => session.setTextScale(selection.first),
            ),
            const SizedBox(height: AppSpacing.md),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.contrast_rounded, size: 30),
                    title: Text(context.l10n.strongerColours, style: textTheme.titleMedium),
                    subtitle: Text(context.l10n.strongerColoursHint),
                    value: session.highContrast,
                    onChanged: (_) => session.toggleHighContrast(),
                  ),
                  const Divider(height: 1),
                  DarkModeSwitch(titleStyle: textTheme.titleMedium),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.record_voice_over_rounded, size: 30),
                    title: Text(context.l10n.readAloud, style: textTheme.titleMedium),
                    subtitle: Text(context.l10n.readAloudHint),
                    value: session.ttsEnabled,
                    onChanged: (_) => _toggleReadAloud(context),
                  ),
                  // Only shown once the patient has agreed to share location.
                  const ShareLocationSwitch(),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(context.l10n.language, style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'kn', label: Text('ಕನ್ನಡ')),
              ],
              selected: {session.languageCode},
              onSelectionChanged: (selection) => _changeLanguage(context, selection.first),
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              icon: const Icon(Icons.lock_rounded),
              label: Text(context.l10n.lockScreenButton),
              onPressed: () => session.signOut(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.icon, required this.title, this.intro});

  final IconData icon;
  final String title;
  final String? intro;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 28, color: AppColors.primary),
              const SizedBox(width: AppSpacing.xs),
              Text(title, style: textTheme.headlineSmall),
            ],
          ),
          if (intro != null) Text(intro!, style: textTheme.bodyLarge),
        ],
      ),
    );
  }
}
