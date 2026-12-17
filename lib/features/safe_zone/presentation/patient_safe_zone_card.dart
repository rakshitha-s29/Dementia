import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/core/services/patient_speech.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/safe_zone/data/background_checks.dart';
import 'package:dementia_care/features/safe_zone/data/location_source.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_monitor.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_repository.dart';
import 'package:dementia_care/features/safe_zone/domain/geofence.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// How often to check while the patient has the app open (a fallback: the
/// live position stream below reports movement as it happens).
const Duration foregroundCheckInterval = Duration(minutes: 5);

/// While the app is open, a live position is sent when the patient has moved
/// this far, or after [liveMaxGap] if they've stayed put.
const double liveMinMoveMeters = 25;
const Duration liveMaxGap = Duration(minutes: 2);

/// Shown on the patient's home screen when a caregiver has switched on
/// safe-zone monitoring. Asks the patient for consent in plain words, guides
/// them through the location permission, and runs checks while the app is open.
class PatientSafeZoneCard extends StatefulWidget {
  const PatientSafeZoneCard({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  State<PatientSafeZoneCard> createState() => _PatientSafeZoneCardState();
}

class _PatientSafeZoneCardState extends State<PatientSafeZoneCard> with WidgetsBindingObserver {
  Timer? _timer;
  StreamSubscription<LocationReading>? _live;
  LocationReading? _lastSent;
  bool _checking = false;
  bool _dismissed = false;
  bool _working = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(foregroundCheckInterval, (_) => _checkNow());
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkNow());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _stopLive();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from Settings (permission change) or from the background.
    if (state == AppLifecycleState.resumed) _refreshPermissionThenCheck();
    // The background task takes over while the app is not in front.
    if (state == AppLifecycleState.paused) _stopLive();
  }

  void _stopLive() {
    _live?.cancel();
    _live = null;
  }

  /// Follows the phone's position while the app is open, so caregivers see
  /// movement within a minute or two instead of every 15 minutes.
  void _startLive() {
    if (_live != null || !mounted) return;
    _live = context.read<LocationSource>().watch().listen(
      (reading) {
        final last = _lastSent;
        final due = last == null ||
            reading.at.difference(last.at) >= liveMaxGap ||
            distanceMeters(last.latitude, last.longitude, reading.latitude, reading.longitude) >= liveMinMoveMeters;
        if (due) _checkNow(reading: reading);
      },
      onError: (Object error) {
        debugPrint('Live location stopped: $error');
        _stopLive();
      },
      cancelOnError: true,
    );
  }

  PatientProfile? get _patient => context.read<SessionController>().activePatient;

  Future<void> _checkNow({LocationReading? reading}) async {
    if (!mounted || _checking) return;
    final patient = _patient;
    final repo = context.read<SafeZoneRepository?>();
    if (patient == null || repo == null) return;
    _checking = true;
    try {
      final outcome = await SafeZoneMonitor(repo: repo, location: context.read<LocationSource>(), clock: widget.clock)
          .checkOnce(patient, liveReading: reading);
      if (outcome == CheckOutcome.checked) {
        if (reading != null) _lastSent = reading;
        _startLive();
      } else {
        _stopLive();
      }
    } catch (error) {
      debugPrint('Safe-zone check failed: $error');
    } finally {
      _checking = false;
    }
  }

  Future<void> _refreshPermissionThenCheck() async {
    final patient = _patient;
    final repo = context.read<SafeZoneRepository?>();
    if (patient == null || repo == null) return;
    final location = context.read<LocationSource>();
    final scheduler = context.read<BackgroundCheckScheduler>();
    try {
      final status = await repo.getStatus(patient.patientId);
      if (status == null || !status.consentGiven) return;
      final access = await location.access();
      if (access.name != status.permission) {
        await confirmOrQueue(repo.saveStatus(status.copyWith(permission: access.name, updatedAt: _now())));
      }
      if (status.sharingEnabled && access == LocationAccess.always) await scheduler.enable();
    } catch (error) {
      debugPrint('Permission refresh failed: $error');
    }
    await _checkNow();
  }

  Future<void> _agree(PatientLocationStatus? existing) async {
    final patient = _patient;
    final repo = context.read<SafeZoneRepository?>();
    if (patient == null || repo == null) return;
    final location = context.read<LocationSource>();
    final scheduler = context.read<BackgroundCheckScheduler>();
    setState(() => _working = true);
    try {
      var access = await location.access();
      if (access != LocationAccess.always && access != LocationAccess.whileInUse) {
        access = await location.requestAccess();
      }
      final now = _now();
      final base = existing ??
          PatientLocationStatus(
            patientId: patient.patientId,
            consentGiven: false,
            sharingEnabled: false,
            permission: 'unknown',
            updatedAt: now,
          );
      await confirmOrQueue(repo.saveStatus(base.copyWith(
        consentGiven: true,
        consentAt: now,
        sharingEnabled: true,
        permission: access.name,
        updatedAt: now,
      )));
      if (access == LocationAccess.always) await scheduler.enable();
      if (!mounted) return;
      if (access == LocationAccess.denied) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.l10n.safeLocationOff),
        ));
      }
      await _checkNow();
    } catch (error) {
      debugPrint('Consent save failed: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<SafeZoneRepository?>();
    final patientId = context.watch<SessionController>().activePatientId;
    if (repo == null || patientId == null) return const SizedBox.shrink();

    return KeyedStreamBuilder<SafeZoneConfig?>(
      streamKey: patientId,
      create: () => repo.watchZone(patientId),
      builder: (context, zoneSnap) => KeyedStreamBuilder<PatientLocationStatus?>(
        streamKey: patientId,
        create: () => repo.watchStatus(patientId),
        builder: (context, statusSnap) {
          final zone = zoneSnap.data;
          final status = statusSnap.data;
          if (zone == null || !zone.isEnabled) return const SizedBox.shrink();
          final textTheme = Theme.of(context).textTheme;

          // 1. Ask for consent.
          if (status == null || !status.consentGiven) {
            if (_dismissed) return const SizedBox.shrink();
            final message = context.l10n.safeConsentMessage;
            return _Panel(
              color: AppColors.secondarySoft,
              icon: Icons.location_on_rounded,
              title: context.l10n.safeStayingSafe,
              children: [
                Text(context.l10n.safeConsentQuestion(message), style: textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.sm),
                ElevatedButton.icon(
                  icon: const Icon(Icons.check_rounded),
                  label: Text(context.l10n.safeYesShare),
                  onPressed: _working ? null : () => _agree(status),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    TextButton(onPressed: () => setState(() => _dismissed = true), child: Text(context.l10n.notNow)),
                    const Spacer(),
                    IconButton(
                      tooltip: context.l10n.readAloudTooltip,
                      icon: const Icon(Icons.volume_up_rounded),
                      onPressed: () => context.speakAloud(message),
                    ),
                  ],
                ),
              ],
            );
          }

          // 2. Paused by the patient: nothing to show here (Profile has the switch).
          if (!status.sharingEnabled) return const SizedBox.shrink();

          // 3. Only "while using the app" on Android: offer background access.
          if (backgroundChecksSupported && status.permission == LocationAccess.whileInUse.name) {
            return _Panel(
              color: AppColors.warmAmberSoft,
              icon: Icons.location_searching_rounded,
              title: context.l10n.safeOneMoreStep,
              children: [
                Text(
                  context.l10n.safeAllowAllTheTime,
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.settings_rounded),
                  label: Text(context.l10n.openSettings),
                  onPressed: () => context.read<LocationSource>().openSettings(),
                ),
              ],
            );
          }

          // 4. Active: a quiet reassurance, so sharing is never hidden.
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                Icon(Icons.location_on_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    context.l10n.safeSharingActive,
                    style: textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.color, required this.icon, required this.title, required this.children});

  final Color color;
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.secondary),
                const SizedBox(width: AppSpacing.xs),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Profile switch letting the patient pause or resume sharing at any time.
class ShareLocationSwitch extends StatelessWidget {
  const ShareLocationSwitch({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<SafeZoneRepository?>();
    final patientId = context.watch<SessionController>().activePatientId;
    if (repo == null || patientId == null) return const SizedBox.shrink();
    return KeyedStreamBuilder<PatientLocationStatus?>(
      streamKey: patientId,
      create: () => repo.watchStatus(patientId),
      builder: (context, snap) {
        final status = snap.data;
        if (status == null || !status.consentGiven) return const SizedBox.shrink();
        return SwitchListTile(
          secondary: const Icon(Icons.location_on_rounded, size: 30),
          title: Text(context.l10n.safeShareSwitch, style: Theme.of(context).textTheme.titleMedium),
          subtitle: Text(context.l10n.safeShareSwitchHint),
          value: status.sharingEnabled,
          onChanged: (on) async {
            final scheduler = context.read<BackgroundCheckScheduler>();
            final now = (clock ?? DateTime.now)();
            await confirmOrQueue(repo.saveStatus(status.copyWith(sharingEnabled: on, updatedAt: now)));
            if (on && status.permission == LocationAccess.always.name) {
              await scheduler.enable();
            } else if (!on) {
              await scheduler.disable();
            }
          },
        );
      },
    );
  }
}
