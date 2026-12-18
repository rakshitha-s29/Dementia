import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/profile/domain/about_me.dart';
import 'package:dementia_care/l10n/l10n.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Shows a patient's gender and "About me" answers, with an Edit button.
class AboutMeCard extends StatelessWidget {
  const AboutMeCard({super.key, required this.patient, required this.onSave, this.title});

  final PatientProfile patient;

  /// Saves (gender, answers); throws on failure.
  final Future<void> Function(String? gender, Map<String, String> aboutMe) onSave;

  /// Heading override (caregivers see "About Ramesh").
  final String? title;

  Future<void> _edit(BuildContext context) async {
    final result = await Navigator.of(context).push<(String?, Map<String, String>)>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => AboutMeEditor(patient: patient)),
    );
    if (result == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    try {
      await onSave(result.$1, cleanAboutMe(result.$2));
      messenger.showSnackBar(SnackBar(content: Text(l.aboutMeSaved)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final filled = [
      for (final t in aboutMeTopics)
        if ((patient.aboutMe[t.key] ?? '').isNotEmpty) t
    ];
    final gender = genderLabel(l, patient.gender);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.badge_rounded, size: 28, color: AppColors.secondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(title ?? l.aboutMeTitle, style: textTheme.titleLarge)),
                TextButton.icon(
                  icon: const Icon(Icons.edit_rounded),
                  label: Text(l.aboutMeEdit),
                  onPressed: () => _edit(context),
                ),
              ],
            ),
            if (gender.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text('${l.genderLabel}: $gender', style: textTheme.bodyLarge),
              ),
            const SizedBox(height: AppSpacing.xs),
            if (filled.isEmpty && gender.isEmpty)
              Text(l.aboutMeEmpty, style: textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary)),
            for (final t in filled)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(t.icon, size: 24, color: AppColors.primary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.label(l), style: textTheme.titleMedium),
                          Text(patient.aboutMe[t.key]!, style: textTheme.bodyLarge),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen form: gender chips and one box per topic. Pops (gender, answers).
class AboutMeEditor extends StatefulWidget {
  const AboutMeEditor({super.key, required this.patient});

  final PatientProfile patient;

  @override
  State<AboutMeEditor> createState() => _AboutMeEditorState();
}

class _AboutMeEditorState extends State<AboutMeEditor> {
  late String? _gender = widget.patient.gender;
  late final Map<String, TextEditingController> _boxes = {
    for (final t in aboutMeTopics) t.key: TextEditingController(text: widget.patient.aboutMe[t.key] ?? ''),
  };

  @override
  void dispose() {
    for (final c in _boxes.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.aboutMeTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop((
                _gender,
                {for (final e in _boxes.entries) e.key: e.value.text},
              )),
              child: Text(l.aboutMeSave),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(l.aboutMeIntro, style: textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.md),
                Text(l.genderLabel, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final g in genderValues)
                      ChoiceChip(
                        label: Text(genderLabel(l, g), style: const TextStyle(fontSize: 17)),
                        selected: _gender == g,
                        onSelected: (on) => setState(() => _gender = on ? g : null),
                      ),
                  ],
                ),
                for (final t in aboutMeTopics) ...[
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _boxes[t.key],
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 18),
                    decoration: InputDecoration(
                      labelText: t.label(l),
                      prefixIcon: Icon(t.icon),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
