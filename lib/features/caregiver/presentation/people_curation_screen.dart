import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/caregiver/presentation/caregiver_ui.dart';
import 'package:dementia_care/features/caregiver/presentation/media_fields.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/smriti_network_image.dart';

const _categories = ['family', 'friend', 'neighbour', 'carer', 'doctor', 'other'];

String _categoryLabel(String c) => c.isEmpty ? 'Other' : '${c[0].toUpperCase()}${c.substring(1)}';

/// Caregiver curation of the patient's familiar people.
class PeopleCurationScreen extends StatelessWidget {
  const PeopleCurationScreen({super.key, required this.patientId});

  final String patientId;

  void _openForm(BuildContext context, [FamiliarPerson? person]) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _PersonFormPage(patientId: patientId, person: person),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<CaregiverRepository?>();
    return Scaffold(
      appBar: AppBar(title: const Text('My People')),
      floatingActionButton: repo == null
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add Person'),
              onPressed: () => _openForm(context),
            ),
      body: repo == null
          ? const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice())
          : KeyedStreamBuilder<List<FamiliarPerson>>(
              streamKey: patientId,
              create: () => repo.watchPeople(patientId),
              builder: (context, snapshot) {
                if (snapshot.hasError) return Center(child: Text('Could not load people: ${snapshot.error}'));
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final people = snapshot.data!;
                if (people.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: EmptyHint('No familiar people yet. Add family and friends with a clear face photo.'),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 96),
                  children: [
                    for (final person in people)
                      Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(AppSpacing.sm),
                          leading: SmritiImage(
                            imageUrl: person.photoUrl,
                            height: 64,
                            width: 64,
                            borderRadius: 32,
                            fallbackIcon: Icons.person_rounded,
                          ),
                          title: Text(person.name, style: Theme.of(context).textTheme.titleMedium),
                          subtitle: Text(
                            '${person.relationship} · ${_categoryLabel(person.category)}'
                            '${(person.audioIntroUrl?.isNotEmpty ?? false) ? ' · voice intro' : ''}',
                          ),
                          onTap: () => _openForm(context, person),
                          trailing: IconButton(
                            tooltip: 'Delete ${person.name}',
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () async {
                              final ok = await confirmDelete(
                                context,
                                title: 'Remove ${person.name}?',
                                message: 'They will no longer appear in the patient\'s My People.',
                              );
                              if (ok && context.mounted) {
                                await runCaregiverWrite(context, repo.deletePerson(person.personId),
                                    success: 'Person removed.');
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _PersonFormPage extends StatefulWidget {
  const _PersonFormPage({required this.patientId, this.person});

  final String patientId;
  final FamiliarPerson? person;

  @override
  State<_PersonFormPage> createState() => _PersonFormPageState();
}

class _PersonFormPageState extends State<_PersonFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.person?.name);
  late final _relationship = TextEditingController(text: widget.person?.relationship);
  late final _notes = TextEditingController(text: widget.person?.notes);
  late String _category = _categories.contains(widget.person?.category) ? widget.person!.category : _categories.first;
  late MediaValue _photo = MediaValue(url: widget.person?.photoUrl);
  late MediaValue _audio = MediaValue(url: widget.person?.audioIntroUrl);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = context.read<CaregiverRepository?>();
    if (repo == null || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final photoUrl = await resolveCuratedMedia(
        context,
        value: _photo,
        patientId: widget.patientId,
        area: 'people',
        contentType: imageContentType(_photo.localPath ?? ''),
      );
      if (!mounted) return;
      final audioUrl = await resolveCuratedMedia(
        context,
        value: _audio,
        patientId: widget.patientId,
        area: 'people',
        contentType: 'audio/mp4',
      );
      if (!mounted) return;
      final uid = context.read<SessionController>().currentUser?.uid ?? '';
      final saved = await runCaregiverWrite(
        context,
        repo.savePerson(FamiliarPerson(
          personId: widget.person?.personId ?? repo.newId(FirestoreCollections.familiarPeople),
          patientId: widget.patientId,
          name: _name.text.trim(),
          relationship: _relationship.text.trim(),
          category: _category,
          photoUrl: photoUrl,
          audioIntroUrl: audioUrl,
          notes: trimmedOrNull(_notes.text),
          createdByUid: widget.person?.createdByUid ?? uid,
          updatedAt: DateTime.now(),
        )),
        success: 'Saved.',
      );
      if (saved && mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      final message = error is FirebaseException ? error.message ?? error.code : '$error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed, nothing was saved. $message')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.person == null ? 'Add Person' : 'Edit ${widget.person!.name}')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name', hintText: 'As the patient knows them'),
              validator: requiredText,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _relationship,
              decoration: const InputDecoration(labelText: 'Relationship', hintText: 'e.g. daughter, old friend'),
              validator: requiredText,
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Group'),
              items: [for (final c in _categories) DropdownMenuItem(value: c, child: Text(_categoryLabel(c)))],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _notes,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'A short note (optional)',
                hintText: 'e.g. She visits every Sunday with sweets.',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            PhotoField(value: _photo, onChanged: (v) => setState(() => _photo = v), label: 'Face Photo'),
            const SizedBox(height: AppSpacing.md),
            AudioIntroField(value: _audio, onChanged: (v) => setState(() => _audio = v)),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_rounded),
              label: Text(_saving ? 'Saving…' : 'Save'),
              onPressed: _saving ? null : _save,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Photos and voice recordings are stored privately for this patient.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
