import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_device.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_repository.dart';
import 'package:dementia_care/features/nfc_tags/domain/nfc_tag.dart';
import 'package:dementia_care/features/nfc_tags/presentation/nfc_tag_screen.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// Profile → Add-ons → Tap tags: whether the phone can read tags, and the
/// tags the family has set up (tap one to try it).
class PatientNfcCard extends StatefulWidget {
  const PatientNfcCard({super.key});

  @override
  State<PatientNfcCard> createState() => _PatientNfcCardState();
}

class _PatientNfcCardState extends State<PatientNfcCard> {
  NfcState? _state;

  @override
  void initState() {
    super.initState();
    context.read<NfcDevice?>()?.state().then((s) {
      if (mounted) setState(() => _state = s);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final repo = context.watch<NfcRepository?>();
    final patientId = context.watch<SessionController>().activePatientId;
    final status = switch (_state) {
      NfcState.ready => (Icons.nfc_rounded, AppColors.calmSuccess, l.nfcReady),
      NfcState.off => (Icons.portable_wifi_off_rounded, AppColors.warmAmber, l.nfcOff),
      _ => (Icons.block_rounded, AppColors.textSecondary, l.nfcUnsupported),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.nfc_rounded, size: 30, color: AppColors.secondary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(l.addOnNfcTitle, style: textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 4),
            Text(l.addOnNfcDesc, style: textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.sm),
            if (_state != null)
              Row(
                children: [
                  Icon(status.$1, color: status.$2),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text(status.$3, style: textTheme.titleMedium)),
                ],
              ),
            if (repo != null && patientId != null)
              StreamBuilder<List<NfcTagConfig>>(
                stream: repo.watchTags(patientId),
                builder: (context, snap) {
                  final tags = snap.data ?? const <NfcTagConfig>[];
                  if (tags.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.sm),
                      Text(l.nfcTagsSetUp(tags.length), style: textTheme.bodyLarge),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final t in tags)
                            ActionChip(
                              avatar: Icon(t.category.icon, size: 20),
                              label: Text(t.label, style: const TextStyle(fontSize: 16)),
                              onPressed: () => openNfcTag(context, t.tagId),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Invisible: while the patient's home is open, a tapped cogne tag opens
/// straight away. Also handles a tag that opened the app from closed.
class NfcTapListener extends StatefulWidget {
  const NfcTapListener({super.key});

  @override
  State<NfcTapListener> createState() => _NfcTapListenerState();
}

class _NfcTapListenerState extends State<NfcTapListener> with WidgetsBindingObserver {
  NfcDevice? _device;
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    _device = context.read<NfcDevice?>();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _device?.stopListening();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.paused) {
      _device?.stopListening();
    }
  }

  Future<void> _start() async {
    final device = _device;
    if (device == null || !mounted) return;
    final launched = await device.takeLaunchTagId();
    if (launched != null) _open(launched);
    await device.startListening((id) {
      if (!mounted) return;
      if (id == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.nfcUnknownTag)));
      } else {
        _open(id);
      }
    });
  }

  Future<void> _open(String tagId) async {
    if (_showing || !mounted) return;
    _showing = true;
    await openNfcTag(context, tagId);
    _showing = false;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
