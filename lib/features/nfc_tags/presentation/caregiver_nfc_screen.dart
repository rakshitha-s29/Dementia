import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/presentation/media_fields.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_device.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_repository.dart';
import 'package:dementia_care/features/nfc_tags/domain/nfc_tag.dart';
import 'package:dementia_care/features/nfc_tags/presentation/nfc_tag_screen.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Caregiver: set up, write, test and remove a patient's NFC tags, and see
/// when they were tapped (medicine doses included).
class CaregiverNfcScreen extends StatelessWidget {
  const CaregiverNfcScreen({super.key, required this.patient, this.clock});

  final PatientProfile patient;
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<NfcRepository?>();
    final textTheme = Theme.of(context).textTheme;
    final now = (clock ?? DateTime.now)();
    return Scaffold(
      appBar: AppBar(title: Text('Tap Tags · ${patient.preferredName}')),
      floatingActionButton: repo == null
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Tag'),
              onPressed: () => _add(context, repo),
            ),
      body: repo == null
          ? const Center(child: Text('Tags need Firebase to be set up.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 96),
              children: [
                const _HowItWorks(),
                const SizedBox(height: AppSpacing.md),
                StreamBuilder<List<NfcTagConfig>>(
                  stream: repo.watchTags(patient.patientId),
                  builder: (context, snap) {
                    final tags = snap.data ?? const <NfcTagConfig>[];
                    if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (tags.isEmpty) {
                      return Text('No tags yet. Tap Add Tag to make the first one.', style: textTheme.bodyLarge);
                    }
                    return Column(children: [for (final t in tags) _TagTile(tag: t, patient: patient, repo: repo)]);
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Taps in the last 7 days', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                StreamBuilder<List<NfcScan>>(
                  stream: repo.watchScans(patient.patientId, now.subtract(const Duration(days: 7))),
                  builder: (context, snap) {
                    final scans = snap.data ?? const <NfcScan>[];
                    if (scans.isEmpty) return Text('No taps yet.', style: textTheme.bodyLarge);
                    return Column(
                      children: [
                        for (final s in scans.take(40))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(s.category.icon, color: _actionColor(s.action)),
                            title: Text('${s.label} · ${_actionText(s.action, s.category)}'),
                            subtitle: Text(DateFormat('EEE d MMM, h:mm a').format(s.scannedAt)),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }

  static String _actionText(String action, NfcCategory c) => switch (action) {
        'taken' => 'taken',
        'skipped' => 'not taken',
        _ => c == NfcCategory.medicine ? 'opened' : 'played / opened',
      };

  static Color _actionColor(String action) => switch (action) {
        'taken' => AppColors.calmSuccess,
        'skipped' => AppColors.warmAmber,
        _ => AppColors.secondary,
      };

  Future<void> _add(BuildContext context, NfcRepository repo) async {
    final category = await showModalBottomSheet<NfcCategory>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text('What should this tag do?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            for (final c in NfcCategory.values)
              ListTile(
                leading: Icon(c.icon, size: 30, color: AppColors.primary),
                title: Text(c.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                subtitle: Text(c.hint),
                onTap: () => Navigator.of(sheet).pop(c),
              ),
          ],
        ),
      ),
    );
    if (category == null || !context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NfcTagForm(patient: patient, category: category, tagId: repo.newTagId()),
    ));
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.secondarySoft, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How tap tags work', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '1. Buy NFC stickers or cards (NTAG213 or NTAG215; about ₹20–40 each).\n'
            '2. Add a tag here, then tap "Write to Tag" and hold your Android phone on it.\n'
            '3. Stick it where it helps: pill box, fridge, door, bedside, keychain.\n'
            '4. When the patient touches their phone to it, cogne opens it.',
            style: textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class _TagTile extends StatelessWidget {
  const _TagTile({required this.tag, required this.patient, required this.repo});

  final NfcTagConfig tag;
  final PatientProfile patient;
  final NfcRepository repo;

  String get _summary => switch (tag.category) {
        NfcCategory.medicine => '${tag.medicineName}${tag.dose.isEmpty ? '' : ' · ${tag.dose}'}',
        NfcCategory.voice => tag.audioUrl == null ? 'No recording yet' : 'Voice recording',
        NfcCategory.text => tag.message,
        NfcCategory.music => tag.musicTitle.isEmpty ? tag.musicLink : tag.musicTitle,
        NfcCategory.emergency => 'Calls ${patient.emergencyContactName ?? 'the emergency contact'}',
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final written = tag.writtenAt;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(tag.category.icon, size: 32, color: AppColors.primary),
              title: Text(tag.label, style: textTheme.titleMedium),
              subtitle: Text('${tag.category.label} · $_summary', maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            Row(
              children: [
                Icon(
                  written == null ? Icons.info_outline_rounded : Icons.check_circle_rounded,
                  size: 18,
                  color: written == null ? AppColors.warmAmber : AppColors.calmSuccess,
                ),
                const SizedBox(width: 4),
                Text(
                  written == null ? 'Not written to a tag yet' : 'Written ${DateFormat('d MMM').format(written)}',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.nfc_rounded),
                  label: const Text('Write to Tag'),
                  onPressed: () => writeTagFlow(context, tag, patient),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Try It'),
                  onPressed: () => openNfcTag(context, tag.tagId, preview: true),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) =>
                        NfcTagForm(patient: patient, category: tag.category, tagId: tag.tagId, existing: tag),
                  )),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.gentleCoral),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Remove'),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: Text('Remove "${tag.label}"?'),
                        content: const Text('The sticker will stop working. You can write a new set-up to it later.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Remove')),
                        ],
                      ),
                    );
                    if (ok == true) await repo.deleteTag(tag.tagId);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Hold your phone on the tag" → writes, then marks it written.
Future<void> writeTagFlow(BuildContext context, NfcTagConfig tag, PatientProfile patient) async {
  final device = context.read<NfcDevice?>();
  final repo = context.read<NfcRepository?>();
  final messenger = ScaffoldMessenger.of(context);
  if (device == null || repo == null) return;
  final emergencyText = tag.category == NfcCategory.emergency
      ? emergencyTagText(
          name: patient.fullName,
          contactName: patient.emergencyContactName ?? '',
          contactPhone: patient.emergencyContactPhone ?? '',
          notes: tag.message,
        )
      : null;
  final records = tagRecords(tag, emergencyText: emergencyText);
  final future = device.writeNextTag(records);
  final error = await showDialog<String?>(
    context: context,
    barrierDismissible: false,
    builder: (d) {
      future.then((e) {
        if (d.mounted) Navigator.of(d).pop(e ?? '');
      });
      return AlertDialog(
        title: const Text('Hold your phone on the tag'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.nfc_rounded, size: 64),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Touch the middle of the phone\'s back to the sticker and keep still.\n'
              'Needs about ${tagBytes(records)} bytes (NTAG213 holds 144).',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.of(d).pop('Cancelled.'), child: const Text('Cancel'))],
      );
    },
  );
  if (error == null) return;
  if (error.isEmpty) {
    await repo.saveTag(tag.copyWritten(DateTime.now()));
    messenger.showSnackBar(SnackBar(content: Text('"${tag.label}" is ready. Stick it in place.')));
  } else {
    messenger.showSnackBar(SnackBar(content: Text(error)));
  }
}

extension on NfcTagConfig {
  NfcTagConfig copyWritten(DateTime at) => NfcTagConfig(
        tagId: tagId,
        patientId: patientId,
        category: category,
        label: label,
        createdByUid: createdByUid,
        updatedAt: updatedAt,
        message: message,
        medicineName: medicineName,
        dose: dose,
        minGapHours: minGapHours,
        audioUrl: audioUrl,
        musicTitle: musicTitle,
        musicLink: musicLink,
        writtenAt: at,
      );
}

/// Add or edit a tag's set-up. Saving offers to write it to a tag straight away.
class NfcTagForm extends StatefulWidget {
  const NfcTagForm({super.key, required this.patient, required this.category, required this.tagId, this.existing});

  final PatientProfile patient;
  final NfcCategory category;
  final String tagId;
  final NfcTagConfig? existing;

  @override
  State<NfcTagForm> createState() => _NfcTagFormState();
}

class _NfcTagFormState extends State<NfcTagForm> {
  final _form = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.existing?.label ?? _defaultLabel);
  late final _message = TextEditingController(text: widget.existing?.message ?? '');
  late final _medicine = TextEditingController(text: widget.existing?.medicineName ?? '');
  late final _dose = TextEditingController(text: widget.existing?.dose ?? '');
  late final _musicTitle = TextEditingController(text: widget.existing?.musicTitle ?? '');
  late final _musicLink = TextEditingController(text: widget.existing?.musicLink ?? '');
  late int _gap = widget.existing?.minGapHours ?? 4;
  late MediaValue _audio = MediaValue(url: widget.existing?.audioUrl);
  bool _saving = false;

  String get _defaultLabel => switch (widget.category) {
        NfcCategory.medicine => 'Pill box',
        NfcCategory.voice => 'Fridge',
        NfcCategory.text => 'Kitchen',
        NfcCategory.music => 'Bedside',
        NfcCategory.emergency => 'Keychain',
      };

  @override
  void dispose() {
    for (final c in [_label, _message, _medicine, _dose, _musicTitle, _musicLink]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final repo = context.read<NfcRepository?>();
    if (repo == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final uid = context.read<SessionController>().currentUser?.uid ?? '';
    setState(() => _saving = true);
    try {
      String? audioUrl = _audio.url;
      if (widget.category == NfcCategory.voice) {
        audioUrl = await resolveCuratedMedia(
          context,
          value: _audio,
          patientId: widget.patient.patientId,
          area: 'nfc',
          contentType: 'audio/mp4',
        );
      }
      final tag = NfcTagConfig(
        tagId: widget.tagId,
        patientId: widget.patient.patientId,
        category: widget.category,
        label: _label.text.trim(),
        createdByUid: widget.existing?.createdByUid ?? uid,
        updatedAt: DateTime.now(),
        message: _message.text.trim(),
        medicineName: _medicine.text.trim(),
        dose: _dose.text.trim(),
        minGapHours: _gap,
        audioUrl: audioUrl,
        musicTitle: _musicTitle.text.trim(),
        musicLink: _musicLink.text.trim(),
        writtenAt: widget.existing?.writtenAt,
      );
      await repo.saveTag(tag);
      if (!mounted) return;
      // Only emergency tags carry details on the tag itself; others just need writing once.
      final needsWrite = widget.existing == null ||
          (widget.category == NfcCategory.emergency && widget.existing!.message != tag.message);
      nav.pop();
      if (needsWrite && context.mounted) {
        messenger.showSnackBar(SnackBar(
          content: const Text('Saved. Now write it to a sticker.'),
          action: SnackBarAction(label: 'Write Now', onPressed: () => writeTagFlow(nav.context, tag, widget.patient)),
        ));
      } else {
        messenger.showSnackBar(const SnackBar(content: Text('Saved. The tag already shows the new details.')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final textTheme = Theme.of(context).textTheme;
    final p = widget.patient;
    InputDecoration dec(String label, {String? hint, IconData? icon}) => InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon),
        border: const OutlineInputBorder());
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'New ${c.label} Tag' : 'Edit ${c.label} Tag')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(c.hint, style: textTheme.bodyLarge),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _label,
                decoration: dec('Name for this tag', hint: 'Where it goes, e.g. "Fridge"', icon: Icons.label_rounded),
                validator: _required,
              ),
              const SizedBox(height: AppSpacing.md),
              if (c == NfcCategory.medicine) ...[
                TextFormField(
                  controller: _medicine,
                  decoration: dec('Medicine', hint: 'e.g. Donepezil', icon: Icons.medication_rounded),
                  validator: _required,
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(controller: _dose, decoration: dec('Dose', hint: 'e.g. 1 tablet')),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _message,
                  maxLines: 3,
                  decoration: dec('How to take it', hint: 'e.g. After breakfast, with a full glass of water'),
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Warn if tapped again within', style: textTheme.titleMedium),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final h in const [2, 4, 6, 8, 12, 20])
                      ChoiceChip(
                          label: Text('$h hours'), selected: _gap == h, onSelected: (_) => setState(() => _gap = h)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Ask the doctor or pharmacist for the right gap. A once-a-day medicine: 20 hours.',
                  style: textTheme.bodyMedium,
                ),
              ],
              if (c == NfcCategory.voice) ...[
                Text('Record your message', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Keep it short and warm. Use ${p.preferredName}\'s name and say who you are.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                AudioIntroField(value: _audio, onChanged: (v) => setState(() => _audio = v)),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _message,
                  maxLines: 2,
                  decoration: dec('Words to show while it plays (optional)'),
                ),
              ],
              if (c == NfcCategory.text)
                TextFormField(
                  controller: _message,
                  maxLines: 6,
                  decoration: dec('The note', hint: 'Short steps, e.g. "1. Fill the kettle. 2. Press the switch."'),
                  validator: _required,
                ),
              if (c == NfcCategory.music) ...[
                TextFormField(
                    controller: _musicTitle, decoration: dec('Song or playlist name', icon: Icons.music_note_rounded)),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _musicLink,
                  keyboardType: TextInputType.url,
                  decoration: dec('Link', hint: 'YouTube, Spotify, JioSaavn…', icon: Icons.link_rounded),
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    final uri = Uri.tryParse(t);
                    return (uri == null || !(uri.isScheme('https') || uri.isScheme('http')))
                        ? 'Paste a link starting with https://'
                        : null;
                  },
                ),
                const SizedBox(height: 4),
                Text('Songs from their younger years often mean the most.', style: textTheme.bodyMedium),
              ],
              if (c == NfcCategory.emergency) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(color: AppColors.warmAmberSoft, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    'This tag also stores plain text that ANY phone can read, even without cogne:\n\n'
                    '${emergencyTagText(name: p.fullName, contactName: p.emergencyContactName ?? '', contactPhone: p.emergencyContactPhone ?? '', notes: _message.text)}'
                    '${(p.emergencyContactPhone ?? '').isEmpty ? '\n\nAdd an emergency contact in the patient\'s details first.' : ''}',
                    style: textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _message,
                  maxLines: 3,
                  maxLength: 160,
                  onChanged: (_) => setState(() {}),
                  decoration: dec(
                    'Extra details (optional)',
                    hint: 'e.g. Diabetic. Lives at 12 MG Road. Speaks Kannada.',
                  ),
                ),
                Text(
                  'Only add what you\'re happy for a stranger to read.',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
