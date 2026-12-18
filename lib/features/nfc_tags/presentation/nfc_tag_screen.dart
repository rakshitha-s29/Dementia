import 'package:audioplayers/audioplayers.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_repository.dart';
import 'package:dementia_care/features/nfc_tags/domain/nfc_tag.dart';
import 'package:dementia_care/features/profile/data/profile_repository.dart';
import 'package:dementia_care/l10n/l10n.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Opens what a tapped tag holds.
Future<void> openNfcTag(BuildContext context, String tagId, {bool preview = false}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NfcTagScreen(tagId: tagId, preview: preview),
    ));

/// Big, simple screen for one tag: medicine, voice, text, music or help.
class NfcTagScreen extends StatefulWidget {
  const NfcTagScreen({super.key, required this.tagId, this.preview = false, this.clock});

  final String tagId;

  /// Opened by a caregiver to check it: nothing is logged.
  final bool preview;
  final DateTime Function()? clock;

  @override
  State<NfcTagScreen> createState() => _NfcTagScreenState();
}

class _NfcTagScreenState extends State<NfcTagScreen> {
  NfcTagConfig? _tag;
  PatientProfile? _patient;
  NfcScan? _recentDose;
  bool _loading = true;
  bool _logged = false;
  AudioPlayer? _player;
  TtsService? _tts;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _tts = context.read<TtsService?>();
    _load();
  }

  @override
  void dispose() {
    _player?.dispose();
    _tts?.stop();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = context.read<NfcRepository?>();
    final profiles = context.read<ProfileRepository?>();
    final tts = context.read<TtsService?>();
    final lang = context.read<SessionController>().languageCode;
    NfcTagConfig? tag;
    try {
      tag = await repo?.getTag(widget.tagId);
      if (tag != null) {
        _patient = await profiles?.watchPatient(tag.patientId).first;
        if (tag.category == NfcCategory.medicine) {
          final since = _now.subtract(Duration(hours: tag.minGapHours));
          _recentDose = recentDose(await repo!.scansOf(tag.patientId, tag.tagId, since), tag, _now);
        } else if (!widget.preview) {
          await _log(repo!, tag, 'opened');
        }
      }
    } catch (e) {
      debugPrint('Tag load failed: $e');
    }
    if (!mounted) return;
    setState(() {
      _tag = tag;
      _loading = false;
    });
    if (tag == null) return;
    // Start straight away: the person shouldn't need another step.
    switch (tag.category) {
      case NfcCategory.voice:
        _playVoice();
      case NfcCategory.text:
        tts?.speak(tag.message, languageCode: lang);
      default:
        break;
    }
  }

  Future<void> _log(NfcRepository repo, NfcTagConfig tag, String action) => repo.logScan(NfcScan(
        scanId: repo.newScanId(),
        patientId: tag.patientId,
        tagId: tag.tagId,
        category: tag.category,
        label: tag.label,
        scannedAt: _now,
        action: action,
      ));

  Future<void> _playVoice() async {
    final url = _tag?.audioUrl;
    if (url == null || url.isEmpty) return;
    try {
      _player ??= AudioPlayer();
      await _player!.stop();
      await _player!.play(UrlSource(url));
    } catch (e) {
      debugPrint('Voice play failed: $e');
    }
  }

  Future<void> _medicine(bool taken) async {
    final repo = context.read<NfcRepository?>();
    final tag = _tag!;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final tts = context.read<TtsService?>();
    final lang = context.read<SessionController>().languageCode;
    if (!widget.preview && repo != null) {
      try {
        await _log(repo, tag, taken ? 'taken' : 'skipped');
      } catch (e) {
        debugPrint('Dose log failed: $e');
      }
    }
    setState(() => _logged = true);
    if (taken) {
      messenger.showSnackBar(SnackBar(content: Text(l.nfcMedLogged)));
      tts?.speak(l.nfcMedLogged, languageCode: lang);
    }
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) nav.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final tag = _tag;
    return Scaffold(
      appBar: AppBar(title: Text(tag == null ? '' : _title(l, tag))),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : tag == null
                ? Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Center(
                        child: Text(l.nfcUnknownTag, style: textTheme.headlineSmall, textAlign: TextAlign.center)),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: ListView(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        children: [
                          Icon(tag.category.icon, size: 72, color: AppColors.primary),
                          const SizedBox(height: AppSpacing.md),
                          ..._body(context, tag),
                          const SizedBox(height: AppSpacing.lg),
                          OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l.nfcClose)),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }

  String _title(AppLocalizations l, NfcTagConfig tag) => switch (tag.category) {
        NfcCategory.medicine => l.nfcMedTitle,
        NfcCategory.voice => l.nfcVoiceTitle,
        NfcCategory.text => l.nfcTextTitle,
        NfcCategory.music => l.nfcMusicTitle,
        NfcCategory.emergency => l.nfcEmergencyTitle,
      };

  List<Widget> _body(BuildContext context, NfcTagConfig tag) {
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final big = textTheme.headlineMedium;
    final lang = context.read<SessionController>().languageCode;
    switch (tag.category) {
      case NfcCategory.medicine:
        final dose = _recentDose;
        return [
          Text(l.nfcMedTake(tag.medicineName), style: big, textAlign: TextAlign.center),
          if (tag.dose.isNotEmpty) Text(tag.dose, style: textTheme.titleLarge, textAlign: TextAlign.center),
          if (tag.message.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(tag.message, style: textTheme.bodyLarge, textAlign: TextAlign.center),
          ],
          const SizedBox(height: AppSpacing.md),
          if (dose != null)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.warmAmberSoft,
                border: Border.all(color: AppColors.warmAmber, width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, size: 36, color: AppColors.warmAmber),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l.nfcMedAlreadyTaken(DateFormat.jm().format(dose.scannedAt)),
                      style: textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
          if (dose == null && !_logged) ...[
            ElevatedButton.icon(
              icon: const Icon(Icons.check_circle_rounded, size: 30),
              label: Text(l.nfcMedTookIt),
              onPressed: () => _medicine(true),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(onPressed: () => _medicine(false), child: Text(l.nfcMedNotNow)),
          ],
        ];
      case NfcCategory.voice:
        return [
          Text(tag.label, style: big, textAlign: TextAlign.center),
          if (tag.message.isNotEmpty) Text(tag.message, style: textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton.icon(
              icon: const Icon(Icons.replay_rounded, size: 30), label: Text(l.nfcPlay), onPressed: _playVoice),
        ];
      case NfcCategory.text:
        return [
          Text(tag.message, style: big, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton.icon(
            icon: const Icon(Icons.volume_up_rounded, size: 30),
            label: Text(l.nfcReadAloud),
            onPressed: () => context.read<TtsService?>()?.speak(tag.message, languageCode: lang),
          ),
        ];
      case NfcCategory.music:
        return [
          Text(tag.musicTitle.isEmpty ? tag.label : tag.musicTitle, style: big, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton.icon(
            icon: const Icon(Icons.play_circle_fill_rounded, size: 30),
            label: Text(l.nfcOpenMusic),
            onPressed: tag.musicLink.isEmpty
                ? null
                : () => launchUrl(Uri.parse(tag.musicLink), mode: LaunchMode.externalApplication),
          ),
        ];
      case NfcCategory.emergency:
        final p = _patient;
        final contact = p?.emergencyContactName ?? '';
        final phone = p?.emergencyContactPhone ?? '';
        return [
          if (p != null) Text(p.fullName, style: big, textAlign: TextAlign.center),
          if (tag.message.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(tag.message, style: textTheme.titleLarge, textAlign: TextAlign.center),
          ],
          const SizedBox(height: AppSpacing.md),
          if (phone.isNotEmpty) ...[
            ElevatedButton.icon(
              icon: const Icon(Icons.call_rounded, size: 30),
              label: Text(l.nfcCallName(contact.isEmpty ? phone : contact)),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gentleCoral,
              foregroundColor: AppColors.onPrimary,
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.emergency_rounded, size: 30),
            label: Text(l.nfcCall112),
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: '112')),
          ),
        ];
    }
  }
}
