import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:dementia_care/core/services/patient_media_service.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/shared/widgets/smriti_network_image.dart';

/// A photo or audio value being edited: an existing cloud URL and/or a newly
/// picked local file that still needs uploading.
class MediaValue {
  const MediaValue({this.url, this.localPath});

  final String? url;
  final String? localPath;

  bool get isEmpty => (url == null || url!.isEmpty) && localPath == null;
  String? get displaySource => localPath ?? url;
}

/// Uploads [value] if it has a new local file; returns the URL to store.
/// Throws when a new file can't be uploaded (curated media must be in the cloud).
Future<String?> resolveCuratedMedia(
  BuildContext context, {
  required MediaValue value,
  required String patientId,
  required String area,
  required String contentType,
}) async {
  if (value.localPath == null) return (value.url?.isEmpty ?? true) ? null : value.url;
  final media = context.read<PatientMediaService?>();
  if (media == null) {
    throw StateError('Photo and audio upload needs Firebase Storage to be set up.');
  }
  return media.uploadCuratedFile(
    patientId: patientId,
    localPath: value.localPath!,
    area: area,
    contentType: contentType,
  );
}

String imageContentType(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

class PhotoField extends StatelessWidget {
  const PhotoField({super.key, required this.value, required this.onChanged, this.label = 'Photo'});

  final MediaValue value;
  final ValueChanged<MediaValue> onChanged;
  final String label;

  Future<void> _pick(BuildContext context, ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 82);
      if (picked != null) onChanged(MediaValue(url: value.url, localPath: picked.path));
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open photos. Please check app permissions.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        if (!value.isEmpty) ...[
          SmritiImage(imageUrl: value.displaySource, height: 180),
          const SizedBox(height: AppSpacing.xs),
        ],
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_rounded),
              label: Text(value.isEmpty ? 'Choose Photo' : 'Change Photo'),
              onPressed: () => _pick(context, ImageSource.gallery),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_camera_rounded),
              label: const Text('Take Photo'),
              onPressed: () => _pick(context, ImageSource.camera),
            ),
            if (!value.isEmpty)
              TextButton.icon(
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Remove'),
                onPressed: () => onChanged(const MediaValue()),
              ),
          ],
        ),
      ],
    );
  }
}

/// Records, previews, and removes a short voice introduction.
class AudioIntroField extends StatefulWidget {
  const AudioIntroField({super.key, required this.value, required this.onChanged});

  final MediaValue value;
  final ValueChanged<MediaValue> onChanged;

  @override
  State<AudioIntroField> createState() => _AudioIntroFieldState();
}

class _AudioIntroFieldState extends State<AudioIntroField> {
  AudioRecorder? _recorder;
  AudioPlayer? _player;
  bool _recording = false;
  bool _playing = false;
  StreamSubscription<void>? _completeSub;

  @override
  void dispose() {
    _completeSub?.cancel();
    _player?.dispose();
    _recorder?.dispose();
    super.dispose();
  }

  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _toggleRecord() async {
    try {
      final recorder = _recorder ??= AudioRecorder();
      if (_recording) {
        final path = await recorder.stop();
        setState(() => _recording = false);
        if (path != null && path.isNotEmpty) {
          widget.onChanged(MediaValue(url: widget.value.url, localPath: path));
        }
        return;
      }
      if (kIsWeb) {
        _message('Recording voice introductions is available in the phone app.');
        return;
      }
      if (!await recorder.hasPermission()) {
        _message('Please allow the microphone to record.');
        return;
      }
      final dir = await getApplicationDocumentsDirectory();
      final path = '${dir.path}${Platform.pathSeparator}intro_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1), path: path);
      setState(() => _recording = true);
    } catch (error) {
      debugPrint('Intro recording failed: $error');
      setState(() => _recording = false);
      _message('Could not record on this device.');
    }
  }

  Future<void> _togglePlay() async {
    final source = widget.value.displaySource;
    if (source == null) return;
    try {
      final player = _player ??= AudioPlayer();
      _completeSub ??= player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playing = false);
      });
      if (_playing) {
        await player.stop();
        setState(() => _playing = false);
        return;
      }
      await player.play(source.startsWith('http') ? UrlSource(source) : DeviceFileSource(source));
      setState(() => _playing = true);
    } catch (error) {
      debugPrint('Intro playback failed: $error');
      _message('Could not play this recording.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAudio = !widget.value.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Voice Introduction (optional)', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Record a short message such as "This is Asha, your daughter." '
          'Without one, the app reads the name and relationship aloud.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            FilledButton.tonalIcon(
              icon: Icon(_recording ? Icons.stop_rounded : Icons.mic_rounded),
              label: Text(_recording
                  ? 'Stop Recording'
                  : hasAudio
                      ? 'Record Again'
                      : 'Record'),
              onPressed: _toggleRecord,
            ),
            if (hasAudio && !_recording)
              OutlinedButton.icon(
                icon: Icon(_playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
                label: Text(_playing ? 'Stop' : 'Play'),
                onPressed: _togglePlay,
              ),
            if (hasAudio && !_recording)
              TextButton.icon(
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Remove'),
                onPressed: () => widget.onChanged(const MediaValue()),
              ),
          ],
        ),
      ],
    );
  }
}
