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
import 'package:dementia_care/core/sync/sync_service.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';
import 'package:dementia_care/shared/widgets/patient_empty_state.dart';
import 'package:dementia_care/shared/widgets/smriti_network_image.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';
import 'package:dementia_care/l10n/l10n.dart';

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

  /// Looks the text up only once it's safe to use [context] (after awaits).
  void _say(String Function(AppLocalizations l) message) {
    if (mounted) _showMessage(message(context.l10n));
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
              label: Text(context.l10n.journalTakePhoto),
              onPressed: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_rounded),
              label: Text(context.l10n.journalChoosePhoto),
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
      _say((l) => l.journalPhotoError);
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
        _say((l) => l.journalMicPermission);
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
      _say((l) => l.journalRecordStartError);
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
      _say((l) => l.journalRecordSaveError);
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
        _say((l) => l.journalVoiceElsewhere);
        return;
      }
      if (mounted) setState(() => _playingEntryId = entry.entryId);
    } catch (error) {
      debugPrint('Voice note playback failed: $error');
      _say((l) => l.journalPlayError);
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
        warningMessage: context.l10n.journalSavedOnPhone,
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
    final sync = context.read<SyncService?>();
    final l = context.l10n;
    final text = _textController.text.trim();
    if (repository == null || patientId == null || uid == null) return;
    if (_isRecording) await _stopRecording();
    if (text.isEmpty && _pendingPhotoPath == null && _pendingVoicePath == null) {
      _say((l) => l.journalNothingToSave);
      return;
    }

    setState(() => _isSaving = true);
    final warnings = <String>{};
    // Files that stayed on the phone, to upload later: (field, path, folder, type).
    final queued = <(String, String, String, String)>[];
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
        if (!result.uploadedToCloud && !kIsWeb && sync != null) {
          queued.add(('photoUrl', _pendingPhotoPath!, 'photos', _photoContentType(_pendingPhotoPath!)));
        } else if (!result.uploadedToCloud) {
          warnings.add(l.journalSavedOnPhone);
        }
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
        if (!result.uploadedToCloud && !kIsWeb && sync != null) {
          queued.add(('voiceNoteUrl', _pendingVoicePath!, 'voice', 'audio/mp4'));
        } else if (!result.uploadedToCloud) {
          warnings.add(l.journalSavedOnPhone);
        }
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
      for (final (field, path, folder, type) in queued) {
        await sync!.enqueueJournalMedia(
          entryId: entryId,
          patientId: patientId,
          field: field,
          localPath: path,
          folder: folder,
          contentType: type,
        );
      }
      if (queued.isNotEmpty) warnings.add(l.journalQueuedUpload);

      if (!mounted) return;
      _textController.clear();
      setState(() {
        _pendingPhotoPath = null;
        _pendingVoicePath = null;
        _pendingVoiceSeconds = null;
      });
      _showMessage(warnings.isEmpty ? l.journalSaved : warnings.join(' '));
    } catch (error) {
      debugPrint('Journal save failed: $error');
      _showMessage(l.journalSaveError);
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
          title: Text(context.l10n.journalChangeEntry),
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
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(c[0].text.trim()),
              child: Text(context.l10n.save),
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
      _say((l) => l.journalUpdated);
    } catch (error) {
      debugPrint('Journal edit failed: $error');
      _say((l) => l.journalUpdateError);
    }
  }

  Future<void> _deleteEntry(JournalEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.journalRemoveTitle),
        content: Text(context.l10n.journalRemoveMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.keepIt),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.gentleCoral),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.l10n.remove),
          ),
        ],
      ),
    );
    final repository = _repository;
    if (confirmed != true || repository == null) return;
    try {
      if (_playingEntryId == entry.entryId) await _player?.stop();
      await confirmOrQueue(repository.deleteJournalEntry(entry.entryId));
      _say((l) => l.journalRemoved);
    } catch (error) {
      debugPrint('Journal delete failed: $error');
      _say((l) => l.journalRemoveError);
    }
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<SessionController>().currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.myJournalTitle),
        actions: [
          IconButton(
            tooltip: context.l10n.journalHowTo,
            icon: const Icon(Icons.volume_up_rounded, size: 28),
            onPressed: () => context.speakAloud(
              context.l10n.journalSpeech,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _stream == null
            ? PatientEmptyState(
                icon: Icons.book_rounded,
                title: context.l10n.journalNotReadyTitle,
                message: context.l10n.journalNotReadyMessage,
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
                          return PatientEmptyState(
                            icon: Icons.cloud_off_rounded,
                            title: context.l10n.journalLoadErrorTitle,
                            message: context.l10n.checkConnection,
                          );
                        }
                        final entries = snapshot.data ?? const <JournalEntry>[];
                        if (entries.isEmpty) {
                          return PatientEmptyState(
                            icon: Icons.edit_note_rounded,
                            title: context.l10n.journalEmptyTitle,
                            message: context.l10n.journalEmptyMessage,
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
            ? context.l10n.today
            : day == today.subtract(const Duration(days: 1))
                ? context.l10n.yesterday
                : DateFormat.yMMMMEEEEd(Localizations.localeOf(context).toLanguageTag()).format(day);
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
          // Long dates (or large text) wrap instead of running off screen.
          Flexible(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(label, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            ),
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
                    context.l10n.journalFromCaregiver,
                    style: textTheme.labelLarge?.copyWith(color: AppColors.secondary),
                  ),
                ),
              if (hasPhoto) ...[
                SmritiImage(imageUrl: entry.photoUrl, height: 200, viewable: true),
                const SizedBox(height: AppSpacing.xs),
              ],
              if (hasText) Text(entry.textContent!, style: textTheme.bodyLarge),
              if (hasVoice) ...[
                if (hasText) const SizedBox(height: AppSpacing.xs),
                OutlinedButton.icon(
                  icon: Icon(isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 28),
                  label: Text(
                    isPlaying
                        ? context.l10n.stop
                        : entry.voiceDurationSeconds != null
                            ? context.l10n.journalPlayVoiceDuration(_formatDuration(entry.voiceDurationSeconds!))
                            : context.l10n.journalPlayVoice,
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
                      tooltip: context.l10n.journalEntryOptions,
                      icon: const Icon(Icons.more_horiz_rounded, size: 28),
                      onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
                      itemBuilder: (_) => [
                        if (canEdit)
                          PopupMenuItem(
                            value: 'edit',
                            child: ListTile(leading: const Icon(Icons.edit_rounded), title: Text(context.l10n.change)),
                          ),
                        if (canDelete)
                          PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                                leading: const Icon(Icons.delete_outline_rounded), title: Text(context.l10n.remove)),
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
                        label: Text(context.l10n.journalPhotoAdded),
                        onDeleted: isSaving ? null : onRemovePhoto,
                        deleteButtonTooltipMessage: context.l10n.journalRemovePhoto,
                      ),
                    if (pendingVoiceSeconds != null)
                      InputChip(
                        avatar: const Icon(Icons.mic_rounded),
                        label: Text(context.l10n.journalVoiceChip(_formatDuration(pendingVoiceSeconds!))),
                        onDeleted: isSaving ? null : onRemoveVoice,
                        deleteButtonTooltipMessage: context.l10n.journalRemoveVoice,
                      ),
                    if (isRecording)
                      Chip(
                        avatar: Icon(Icons.fiber_manual_record_rounded, color: AppColors.gentleCoral),
                        label: Text(context.l10n.journalRecording),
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
              decoration: InputDecoration(
                hintText: context.l10n.journalHint,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: context.l10n.journalAddPhoto,
                  iconSize: 30,
                  constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                  icon: const Icon(Icons.add_photo_alternate_rounded),
                  onPressed: isSaving || isRecording ? null : onPickPhoto,
                ),
                const SizedBox(width: AppSpacing.xs),
                IconButton.filledTonal(
                  tooltip: isRecording ? context.l10n.journalStopRecording : context.l10n.journalRecordVoice,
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
                      label: Text(isSaving ? context.l10n.saving : context.l10n.save),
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
