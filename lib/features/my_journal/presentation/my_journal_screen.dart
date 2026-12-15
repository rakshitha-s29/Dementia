import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/services/patient_media_service.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';
import 'package:dementia_care/shared/widgets/patient_empty_state.dart';
import 'package:dementia_care/shared/widgets/smriti_network_image.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';

/// Private chronological journal: text thoughts, photos, and voice notes.
///
/// Laid out as a calm timeline (newest at the bottom, like a diary), not a
/// chat: there is no other party replying in real time.
class MyJournalScreen extends StatefulWidget {
  const MyJournalScreen({super.key});

  @override
  State<MyJournalScreen> createState() => _MyJournalScreenState();
}

class _MyJournalScreenState extends State<MyJournalScreen> {
  final TextEditingController _textController = TextEditingController();

  PatientDataRepository? _repository;
  String? _patientId;
  Stream<List<JournalEntry>>? _stream;

  String? _pendingPhotoPath;
  String? _pendingVoicePath;
  int? _pendingVoiceSeconds;

  AudioRecorder? _recorder;
  bool _isRecording = false;
  DateTime? _recordingStartedAt;

  AudioPlayer? _player;
  StreamSubscription<void>? _playerCompleteSub;
  String? _playingEntryId;

  bool _isSaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = context.watch<PatientDataRepository?>();
    final patientId = context.watch<SessionController>().activePatientId;
    if (repository != _repository || patientId != _patientId) {
      _repository = repository;
      _patientId = patientId;
      _stream = (repository != null && patientId != null) ? repository.watchJournalEntries(patientId) : null;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _playerCompleteSub?.cancel();
    _player?.dispose();
    _recorder?.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------- photos

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.photo_camera_rounded),
              label: const Text('Take a Photo'),
              onPressed: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_rounded),
              label: const Text('Choose from My Photos'),
              onPressed: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (picked != null && mounted) {
        setState(() => _pendingPhotoPath = picked.path);
      }
    } catch (error) {
      debugPrint('Photo pick failed: $error');
      _showMessage('Could not open photos. Please check the app permissions.');
    }
  }

  // ----------------------------------------------------------- voice notes

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    try {
      final recorder = _recorder ??= AudioRecorder();
      if (!await recorder.hasPermission()) {
        _showMessage('Please allow the microphone to record a voice note.');
        return;
      }
      var path = '';
      if (!kIsWeb) {
        final dir = await getApplicationDocumentsDirectory();
        path = '${dir.path}${Platform.pathSeparator}'
            'journal_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }
      await recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
        path: path,
      );
      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _recordingStartedAt = DateTime.now();
      });
    } catch (error) {
      debugPrint('Recording start failed: $error');
      _showMessage('Could not start recording on this device.');
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _recorder?.stop();
      final started = _recordingStartedAt;
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordingStartedAt = null;
        if (path != null && path.isNotEmpty) {
          _pendingVoicePath = path;
          _pendingVoiceSeconds = started == null ? null : DateTime.now().difference(started).inSeconds.clamp(1, 3600);
        }
      });
    } catch (error) {
      debugPrint('Recording stop failed: $error');
      if (mounted) setState(() => _isRecording = false);
      _showMessage('Could not save the recording.');
    }
  }

  Future<void> _togglePlayback(JournalEntry entry) async {
    final source = entry.voiceNoteUrl;
    if (source == null || source.isEmpty) return;

    try {
      final player = _player ??= AudioPlayer();
      _playerCompleteSub ??= player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingEntryId = null);
      });

      if (_playingEntryId == entry.entryId) {
        await player.stop();
        if (mounted) setState(() => _playingEntryId = null);
        return;
      }

      await player.stop();
      final isRemote = source.startsWith('http://') || source.startsWith('https://') || source.startsWith('blob:');
      if (isRemote) {
        await player.play(UrlSource(source));
      } else if (!kIsWeb && File(source).existsSync()) {
        await player.play(DeviceFileSource(source));
      } else {
        _showMessage('This voice note is saved on another phone.');
        return;
      }
      if (mounted) setState(() => _playingEntryId = entry.entryId);
    } catch (error) {
      debugPrint('Voice note playback failed: $error');
      _showMessage('Could not play this voice note.');
    }
  }

  // ------------------------------------------------------------------ save

  Future<UploadedMediaResult> _upload({
    required String patientId,
    required String localPath,
    required String folder,
    required String contentType,
  }) async {
    final media = context.read<PatientMediaService?>();
    if (media == null) {
      return UploadedMediaResult(
        urlOrPath: localPath,
        uploadedToCloud: false,
        warningMessage: 'Saved on this phone.',
      );
    }
    return media.uploadJournalFile(
      patientId: patientId,
      localPath: localPath,
      folder: folder,
      contentType: contentType,
    );
  }

  String _photoContentType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }

  Future<void> _saveEntry() async {
    final repository = _repository;
    final patientId = _patientId;
    final uid = context.read<SessionController>().currentUser?.uid;
    final text = _textController.text.trim();
    if (repository == null || patientId == null || uid == null) return;
    if (_isRecording) await _stopRecording();
    if (text.isEmpty && _pendingPhotoPath == null && _pendingVoicePath == null) {
      _showMessage('Write something, add a photo, or record your voice first.');
      return;
    }

    setState(() => _isSaving = true);
    final warnings = <String>{};
    try {
      String? photoUrl;
      String? voiceUrl;
      if (_pendingPhotoPath != null) {
        final result = await _upload(
          patientId: patientId,
          localPath: _pendingPhotoPath!,
          folder: 'photos',
          contentType: _photoContentType(_pendingPhotoPath!),
        );
        photoUrl = result.urlOrPath;
        if (result.warningMessage != null) warnings.add(result.warningMessage!);
      }
      if (!mounted) return;
      if (_pendingVoicePath != null) {
        final result = await _upload(
          patientId: patientId,
          localPath: _pendingVoicePath!,
          folder: 'voice',
          contentType: 'audio/mp4',
        );
        voiceUrl = result.urlOrPath;
        if (result.warningMessage != null) warnings.add(result.warningMessage!);
      }

      final now = DateTime.now();
      final entryId = '${uid}_${now.microsecondsSinceEpoch}';
      await confirmOrQueue(repository.addJournalEntry(
        JournalEntry(
          entryId: entryId,
          patientId: patientId,
          authorUid: uid,
          createdAt: now,
          updatedAt: now,
          idempotencyKey: entryId,
          textContent: text.isEmpty ? null : text,
          photoUrl: photoUrl,
          voiceNoteUrl: voiceUrl,
          voiceDurationSeconds: voiceUrl == null ? null : _pendingVoiceSeconds,
        ),
      ));

      if (!mounted) return;
      _textController.clear();
      setState(() {
        _pendingPhotoPath = null;
        _pendingVoicePath = null;
        _pendingVoiceSeconds = null;
      });
      _showMessage(warnings.isEmpty ? 'Saved to your journal.' : warnings.join(' '));
    } catch (error) {
      debugPrint('Journal save failed: $error');
      _showMessage('Could not save this entry. Please try again.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ------------------------------------------------------------ edit/delete

  Future<void> _editEntry(JournalEntry entry) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (dialogContext) => TextControllersScope(
        initialValues: [entry.textContent ?? ''],
        builder: (dialogContext, c) => AlertDialog(
          title: const Text('Change Entry'),
          content: TextField(
            controller: c[0],
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            style: Theme.of(dialogContext).textTheme.bodyLarge,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(c[0].text.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final repository = _repository;
    if (updated == null || repository == null || updated == (entry.textContent ?? '')) return;
    try {
      await confirmOrQueue(
        repository.updateJournalEntryText(entryId: entry.entryId, textContent: updated),
      );
      _showMessage('Entry updated.');
    } catch (error) {
      debugPrint('Journal edit failed: $error');
      _showMessage('Could not change this entry.');
    }
  }

  Future<void> _deleteEntry(JournalEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove This Entry?'),
        content: const Text('It will be removed from your journal.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep It'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gentleCoral),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    final repository = _repository;
    if (confirmed != true || repository == null) return;
    try {
      if (_playingEntryId == entry.entryId) await _player?.stop();
      await confirmOrQueue(repository.deleteJournalEntry(entry.entryId));
      _showMessage('Entry removed.');
    } catch (error) {
      debugPrint('Journal delete failed: $error');
      _showMessage('Could not remove this entry.');
    }
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<SessionController>().currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Journal'),
        actions: [
          IconButton(
            tooltip: 'How to use My Journal',
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              'My Journal. Write a thought in the box at the bottom, add a photo with the picture button, '
              'or tap the microphone to record your voice. Then tap Save.',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _stream == null
            ? const PatientEmptyState(
                icon: Icons.book_rounded,
                title: 'Journal Not Ready Yet',
                message: 'Your journal will be available once your caregiver finishes setting up your profile.',
              )
            : Column(
                children: [
                  Expanded(
                    child: StreamBuilder<List<JournalEntry>>(
                      stream: _stream,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return const PatientEmptyState(
                            icon: Icons.cloud_off_rounded,
                            title: 'Could Not Load Your Journal',
                            message: 'Please check the internet connection and try again.',
                          );
                        }
                        final entries = snapshot.data ?? const <JournalEntry>[];
                        if (entries.isEmpty) {
                          return const PatientEmptyState(
                            icon: Icons.edit_note_rounded,
                            title: 'Your Journal Is Empty',
                            message: 'Write your first thought below. Only you and your caregiver can see it.',
                          );
                        }
                        return _Timeline(
                          entries: entries,
                          currentUid: uid,
                          playingEntryId: _playingEntryId,
                          onTogglePlay: _togglePlayback,
                          onEdit: _editEntry,
                          onDelete: _deleteEntry,
                        );
                      },
                    ),
                  ),
                  _Composer(
                    controller: _textController,
                    pendingPhotoPath: _pendingPhotoPath,
                    pendingVoiceSeconds: _pendingVoicePath == null ? null : (_pendingVoiceSeconds ?? 0),
                    isRecording: _isRecording,
                    isSaving: _isSaving,
                    onPickPhoto: _pickPhoto,
                    onToggleRecording: _toggleRecording,
                    onRemovePhoto: () => setState(() => _pendingPhotoPath = null),
                    onRemoveVoice: () => setState(() {
                      _pendingVoicePath = null;
                      _pendingVoiceSeconds = null;
                    }),
                    onSave: _saveEntry,
                  ),
                ],
              ),
      ),
    );
  }
}

String _formatDuration(int seconds) {
  final m = seconds ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.entries,
    required this.currentUid,
    required this.playingEntryId,
    required this.onTogglePlay,
    required this.onEdit,
    required this.onDelete,
  });

  final List<JournalEntry> entries;
  final String? currentUid;
  final String? playingEntryId;
  final ValueChanged<JournalEntry> onTogglePlay;
  final ValueChanged<JournalEntry> onEdit;
  final ValueChanged<JournalEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final children = <Widget>[];
    DateTime? lastDay;
    for (final entry in entries) {
      final day = DateTime(entry.createdAt.year, entry.createdAt.month, entry.createdAt.day);
      if (lastDay != day) {
        lastDay = day;
        final today = DateTime(now.year, now.month, now.day);
        final label = day == today
            ? 'Today'
            : day == today.subtract(const Duration(days: 1))
                ? 'Yesterday'
                : DateFormat('EEEE, d MMMM y').format(day);
        children.add(_DayDivider(label: label));
      }
      final isMine = entry.authorUid == currentUid;
      children.add(
        _EntryBubble(
          entry: entry,
          isMine: isMine,
          canEdit: isMine,
          canDelete: isMine && entry.canPatientDelete,
          isPlaying: playingEntryId == entry.entryId,
          onTogglePlay: () => onTogglePlay(entry),
          onEdit: () => onEdit(entry),
          onDelete: () => onDelete(entry),
        ),
      );
    }

    // Reverse so the list opens scrolled to the newest entry at the bottom.
    final reversed = children.reversed.toList();
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: reversed.length,
      itemBuilder: (_, i) => reversed[i],
    );
  }
}

class _DayDivider extends StatelessWidget {
  const _DayDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(label, style: Theme.of(context).textTheme.titleMedium),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class _EntryBubble extends StatelessWidget {
  const _EntryBubble({
    required this.entry,
    required this.isMine,
    required this.canEdit,
    required this.canDelete,
    required this.isPlaying,
    required this.onTogglePlay,
    required this.onEdit,
    required this.onDelete,
  });

  final JournalEntry entry;
  final bool isMine;
  final bool canEdit;
  final bool canDelete;
  final bool isPlaying;
  final VoidCallback onTogglePlay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasText = entry.textContent?.isNotEmpty ?? false;
    final hasVoice = entry.voiceNoteUrl?.isNotEmpty ?? false;
    final hasPhoto = entry.photoUrl?.isNotEmpty ?? false;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.85),
        child: Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: isMine ? AppColors.primarySoft : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isMine)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'From your caregiver',
                    style: textTheme.labelLarge?.copyWith(color: AppColors.secondary),
                  ),
                ),
              if (hasPhoto) ...[
                SmritiImage(imageUrl: entry.photoUrl, height: 200),
                const SizedBox(height: AppSpacing.xs),
              ],
              if (hasText) Text(entry.textContent!, style: textTheme.bodyLarge),
              if (hasVoice) ...[
                if (hasText) const SizedBox(height: AppSpacing.xs),
                OutlinedButton.icon(
                  icon: Icon(isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 28),
                  label: Text(
                    isPlaying
                        ? 'Stop'
                        : entry.voiceDurationSeconds != null
                            ? 'Play Voice Note (${_formatDuration(entry.voiceDurationSeconds!)})'
                            : 'Play Voice Note',
                  ),
                  onPressed: onTogglePlay,
                ),
              ],
              Row(
                children: [
                  Text(
                    DateFormat.jm().format(entry.createdAt),
                    style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                  ),
                  const Spacer(),
                  if (canEdit || canDelete)
                    PopupMenuButton<String>(
                      tooltip: 'Entry options',
                      icon: const Icon(Icons.more_horiz_rounded, size: 28),
                      onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
                      itemBuilder: (_) => [
                        if (canEdit)
                          const PopupMenuItem(
                            value: 'edit',
                            child: ListTile(leading: Icon(Icons.edit_rounded), title: Text('Change')),
                          ),
                        if (canDelete)
                          const PopupMenuItem(
                            value: 'delete',
                            child: ListTile(leading: Icon(Icons.delete_outline_rounded), title: Text('Remove')),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.pendingPhotoPath,
    required this.pendingVoiceSeconds,
    required this.isRecording,
    required this.isSaving,
    required this.onPickPhoto,
    required this.onToggleRecording,
    required this.onRemovePhoto,
    required this.onRemoveVoice,
    required this.onSave,
  });

  final TextEditingController controller;
  final String? pendingPhotoPath;
  final int? pendingVoiceSeconds;
  final bool isRecording;
  final bool isSaving;
  final VoidCallback onPickPhoto;
  final VoidCallback onToggleRecording;
  final VoidCallback onRemovePhoto;
  final VoidCallback onRemoveVoice;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pendingPhotoPath != null || pendingVoiceSeconds != null || isRecording)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (pendingPhotoPath != null)
                      InputChip(
                        avatar: const Icon(Icons.photo_rounded),
                        label: const Text('Photo added'),
                        onDeleted: isSaving ? null : onRemovePhoto,
                        deleteButtonTooltipMessage: 'Remove photo',
                      ),
                    if (pendingVoiceSeconds != null)
                      InputChip(
                        avatar: const Icon(Icons.mic_rounded),
                        label: Text('Voice note ${_formatDuration(pendingVoiceSeconds!)}'),
                        onDeleted: isSaving ? null : onRemoveVoice,
                        deleteButtonTooltipMessage: 'Remove voice note',
                      ),
                    if (isRecording)
                      const Chip(
                        avatar: Icon(Icons.fiber_manual_record_rounded, color: AppColors.gentleCoral),
                        label: Text('Recording… tap the red button to stop'),
                        backgroundColor: AppColors.gentleCoralSoft,
                      ),
                  ],
                ),
              ),
            TextField(
              controller: controller,
              enabled: !isSaving,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(
                hintText: 'Write a thought…',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'Add a photo',
                  iconSize: 30,
                  constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                  icon: const Icon(Icons.add_photo_alternate_rounded),
                  onPressed: isSaving || isRecording ? null : onPickPhoto,
                ),
                const SizedBox(width: AppSpacing.xs),
                IconButton.filledTonal(
                  tooltip: isRecording ? 'Stop recording' : 'Record your voice',
                  iconSize: 30,
                  constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                  style: isRecording
                      ? IconButton.styleFrom(
                          backgroundColor: AppColors.gentleCoral,
                          foregroundColor: AppColors.onPrimary,
                        )
                      : null,
                  icon: Icon(isRecording ? Icons.stop_rounded : Icons.mic_rounded),
                  onPressed: isSaving ? null : onToggleRecording,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      icon: isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(isSaving ? 'Saving…' : 'Save'),
                      onPressed: isSaving ? null : onSave,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
