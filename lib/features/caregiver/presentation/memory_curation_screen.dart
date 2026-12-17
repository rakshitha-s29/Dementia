import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/features/caregiver/presentation/media_fields.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';
import 'package:dementia_care/shared/widgets/smriti_network_image.dart';

/// Caregiver curation of Memory Lane albums and memories, with approval.
class MemoryCurationScreen extends StatefulWidget {
  const MemoryCurationScreen({super.key, required this.patientId});

  final String patientId;

  @override
  State<MemoryCurationScreen> createState() => _MemoryCurationScreenState();
}

class _MemoryCurationScreenState extends State<MemoryCurationScreen> {
  String? _albumFilter;

  CaregiverRepository? get _repo => context.read<CaregiverRepository?>();
  String get _uid => context.read<SessionController>().currentUser?.uid ?? '';

  Future<void> _editAlbum([MemoryAlbum? album]) async {
    final repo = _repo;
    if (repo == null) return;
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (dialogContext) => TextControllersScope(
        initialValues: [album?.title ?? '', album?.description ?? ''],
        builder: (dialogContext, c) => AlertDialog(
          title: Text(album == null ? 'New Album' : 'Edit Album'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: c[0],
                  decoration: const InputDecoration(labelText: 'Album name (e.g. Wedding, Village Home)'),
                  validator: requiredText,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(controller: c[1], decoration: const InputDecoration(labelText: 'Description (optional)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(dialogContext).pop((c[0].text.trim(), trimmedOrNull(c[1].text)));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    final (title, description) = result;

    await runWrite(
      context,
      repo.saveAlbum(MemoryAlbum(
        albumId: album?.albumId ?? repo.newId(FirestoreCollections.memoryAlbums),
        patientId: widget.patientId,
        title: title,
        description: description,
        coverPhotoUrl: album?.coverPhotoUrl,
        category: album?.category ?? 'family',
        isApproved: album?.isApproved ?? true,
        createdByUid: album?.createdByUid ?? _uid,
        updatedAt: DateTime.now(),
      )),
      success: 'Album saved.',
    );
  }

  Future<void> _deleteAlbum(MemoryAlbum album, int memoryCount) async {
    final repo = _repo;
    if (repo == null) return;
    final ok = await confirmDelete(
      context,
      title: 'Delete "${album.title}"?',
      message: memoryCount == 0
          ? 'This album is empty.'
          : 'This also deletes the $memoryCount ${memoryCount == 1 ? 'memory' : 'memories'} inside it.',
    );
    if (!ok || !mounted) return;
    if (_albumFilter == album.albumId) setState(() => _albumFilter = null);
    await runWrite(
      context,
      repo.deleteAlbum(patientId: widget.patientId, albumId: album.albumId),
      success: 'Album deleted.',
    );
  }

  Future<void> _openMemoryForm(List<MemoryAlbum> albums, [MemoryItem? memory]) async {
    if (albums.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create an album first, then add memories to it.')),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _MemoryFormPage(
        patientId: widget.patientId,
        albums: albums,
        memory: memory,
        initialAlbumId: memory?.albumId ?? _albumFilter ?? albums.first.albumId,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<CaregiverRepository?>();
    final appBar = AppBar(title: const Text('Memory Lane'));
    if (repo == null) {
      return Scaffold(
        appBar: appBar,
        body: const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice()),
      );
    }
    // Streams sit above the Scaffold so the Add button can be a real
    // floating action button, which moves clear of snackbars.
    return KeyedStreamBuilder<List<MemoryAlbum>>(
      streamKey: widget.patientId,
      create: () => repo.watchAlbums(widget.patientId),
      builder: (context, albumSnap) => KeyedStreamBuilder<List<MemoryItem>>(
        streamKey: widget.patientId,
        create: () => repo.watchMemories(widget.patientId),
        builder: (context, memorySnap) {
          if (!albumSnap.hasData || !memorySnap.hasData) {
            return Scaffold(
              appBar: appBar,
              body: Center(
                child: albumSnap.hasError || memorySnap.hasError
                    ? Text('Could not load memories: ${albumSnap.error ?? memorySnap.error}')
                    : const CircularProgressIndicator(),
              ),
            );
          }
          final albums = albumSnap.data!;
          final memories = memorySnap.data!;
          final shown = _albumFilter == null ? memories : memories.where((m) => m.albumId == _albumFilter).toList();
          final albumTitles = {for (final a in albums) a.albumId: a.title};

          return Scaffold(
            appBar: appBar,
            floatingActionButton: FloatingActionButton.extended(
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: const Text('Add Memory'),
              onPressed: () => _openMemoryForm(albums),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 96),
              children: [
                SectionCard(
                  title: 'Albums',
                  icon: Icons.photo_album_rounded,
                  trailing: TextButton.icon(
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New Album'),
                    onPressed: () => _editAlbum(),
                  ),
                  child: albums.isEmpty
                      ? const EmptyHint('No albums yet. Create one such as "Family" or "Our Wedding".')
                      : Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            ChoiceChip(
                              label: Text('All (${memories.length})'),
                              selected: _albumFilter == null,
                              onSelected: (_) => setState(() => _albumFilter = null),
                            ),
                            for (final album in albums)
                              _AlbumChip(
                                album: album,
                                count: memories.where((m) => m.albumId == album.albumId).length,
                                selected: _albumFilter == album.albumId,
                                onSelected: () => setState(() => _albumFilter = album.albumId),
                                onEdit: () => _editAlbum(album),
                                onDelete: () => _deleteAlbum(
                                  album,
                                  memories.where((m) => m.albumId == album.albumId).length,
                                ),
                              ),
                          ],
                        ),
                ),
                if (shown.isEmpty)
                  const EmptyHint('No memories here yet. Tap "Add Memory" to add a photo and story.')
                else
                  for (final memory in shown)
                    _MemoryTile(
                      memory: memory,
                      albumTitle: albumTitles[memory.albumId] ?? 'Unknown album',
                      onEdit: () => _openMemoryForm(albums, memory),
                      onToggleApproved: (value) => runWrite(
                        context,
                        repo.setMemoryApproved(memory.memoryId, value),
                        success: value ? 'Now visible to the patient.' : 'Hidden from the patient.',
                      ),
                      onDelete: () async {
                        final ok = await confirmDelete(
                          context,
                          title: 'Delete "${memory.title}"?',
                          message: 'The patient will no longer see this memory.',
                        );
                        if (ok && context.mounted) {
                          await runWrite(context, repo.deleteMemory(memory.memoryId), success: 'Memory deleted.');
                        }
                      },
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AlbumChip extends StatelessWidget {
  const _AlbumChip({
    required this.album,
    required this.count,
    required this.selected,
    required this.onSelected,
    required this.onEdit,
    required this.onDelete,
  });

  final MemoryAlbum album;
  final int count;
  final bool selected;
  final VoidCallback onSelected;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChoiceChip(label: Text('${album.title} ($count)'), selected: selected, onSelected: (_) => onSelected()),
        PopupMenuButton<String>(
          tooltip: 'Album options for ${album.title}',
          icon: const Icon(Icons.more_vert_rounded, size: 20),
          onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Rename')),
            PopupMenuItem(value: 'delete', child: Text('Delete album')),
          ],
        ),
      ],
    );
  }
}

class _MemoryTile extends StatelessWidget {
  const _MemoryTile({
    required this.memory,
    required this.albumTitle,
    required this.onEdit,
    required this.onToggleApproved,
    required this.onDelete,
  });

  final MemoryItem memory;
  final String albumTitle;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleApproved;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SmritiImage(
              imageUrl: memory.photoUrl,
              height: 120,
              width: 120,
              borderRadius: 12,
              viewable: true,
              viewerTitle: memory.title,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(memory.title, style: textTheme.titleMedium),
                  Text(albumTitle, style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: 4),
                  Text(memory.story, maxLines: 2, overflow: TextOverflow.ellipsis),
                  Row(
                    children: [
                      Switch(value: memory.isApproved, onChanged: onToggleApproved),
                      Expanded(
                        child: Text(
                          memory.isApproved ? 'Approved — patient can see' : 'Hidden from patient',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(tooltip: 'Edit memory', icon: const Icon(Icons.edit_rounded), onPressed: onEdit),
                IconButton(
                    tooltip: 'Delete memory', icon: const Icon(Icons.delete_outline_rounded), onPressed: onDelete),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MemoryFormPage extends StatefulWidget {
  const _MemoryFormPage({
    required this.patientId,
    required this.albums,
    required this.initialAlbumId,
    this.memory,
  });

  final String patientId;
  final List<MemoryAlbum> albums;
  final String initialAlbumId;
  final MemoryItem? memory;

  @override
  State<_MemoryFormPage> createState() => _MemoryFormPageState();
}

class _MemoryFormPageState extends State<_MemoryFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.memory?.title);
  late final _story = TextEditingController(text: widget.memory?.story);
  late final _person = TextEditingController(text: widget.memory?.personName);
  late final _relationship = TextEditingController(text: widget.memory?.relationship);
  late final _lifeEvent = TextEditingController(text: widget.memory?.lifeEvent);
  late final _place = TextEditingController(text: widget.memory?.placeName);
  late final _prompt = TextEditingController(text: widget.memory?.gentlePrompt);
  late String _albumId = widget.albums.any((a) => a.albumId == widget.initialAlbumId)
      ? widget.initialAlbumId
      : widget.albums.first.albumId;
  late MediaValue _photo = MediaValue(url: widget.memory?.photoUrl);
  late bool _approved = widget.memory?.isApproved ?? true;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _story, _person, _relationship, _lifeEvent, _place, _prompt]) {
      c.dispose();
    }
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
        area: 'memories',
        contentType: imageContentType(_photo.localPath ?? ''),
      );
      if (!mounted) return;
      final uid = context.read<SessionController>().currentUser?.uid ?? '';
      final saved = await runWrite(
        context,
        repo.saveMemory(MemoryItem(
          memoryId: widget.memory?.memoryId ?? repo.newId(FirestoreCollections.memories),
          albumId: _albumId,
          patientId: widget.patientId,
          title: _title.text.trim(),
          story: _story.text.trim(),
          photoUrl: photoUrl,
          personName: trimmedOrNull(_person.text),
          relationship: trimmedOrNull(_relationship.text),
          lifeEvent: trimmedOrNull(_lifeEvent.text),
          placeName: trimmedOrNull(_place.text),
          gentlePrompt: trimmedOrNull(_prompt.text),
          isApproved: _approved,
          createdByUid: widget.memory?.createdByUid ?? uid,
          updatedAt: DateTime.now(),
        )),
        success: 'Memory saved.',
      );
      if (saved && mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      final message = error is FirebaseException ? error.message ?? error.code : '$error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Photo upload failed, nothing was saved. $message')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label, {bool required = false, int lines = 1, String? hint}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: TextFormField(
            controller: c,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: label, hintText: hint),
            validator: required ? requiredText : null,
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(widget.memory == null ? 'Add Memory' : 'Edit Memory')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _albumId,
              decoration: const InputDecoration(labelText: 'Album'),
              items: [
                for (final a in widget.albums) DropdownMenuItem(value: a.albumId, child: Text(a.title)),
              ],
              onChanged: (v) => setState(() => _albumId = v ?? _albumId),
            ),
            const SizedBox(height: AppSpacing.sm),
            field(_title, 'Title', required: true, hint: 'e.g. Our wedding day'),
            field(_story, 'Story', required: true, lines: 3, hint: 'A short, warm description'),
            field(_person, 'Person in the photo (optional)'),
            field(_relationship, 'Their relationship to the patient (optional)', hint: 'e.g. wife, grandson'),
            field(_lifeEvent, 'Life event (optional)', hint: 'e.g. Wedding, 1972'),
            field(_place, 'Place (optional)', hint: 'e.g. Mysuru Palace'),
            field(_prompt, 'Gentle prompt (optional)', hint: 'e.g. What music played that day?'),
            PhotoField(value: _photo, onChanged: (v) => setState(() => _photo = v)),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Approved for the patient'),
              subtitle: const Text('Only approved memories appear in the patient\'s Memory Lane.'),
              value: _approved,
              onChanged: (v) => setState(() => _approved = v),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save_rounded),
              label: Text(_saving ? 'Saving…' : 'Save Memory'),
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
