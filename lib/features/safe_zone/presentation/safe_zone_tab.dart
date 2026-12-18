import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/constants/app_constants.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/safe_zone/data/location_source.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_repository.dart';
import 'package:dementia_care/features/safe_zone/domain/geofence.dart';
import 'package:dementia_care/features/safe_zone/domain/movement.dart';
import 'package:dementia_care/features/safe_zone/presentation/safe_zone_map.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';

/// How much movement history the map and analysis show.
const Duration trailWindow = Duration(hours: 24);

/// A check older than this, while sharing is on, is flagged as stale.
const Duration staleAfter = Duration(minutes: 45);

Uri mapsUri(double lat, double lng) =>
    Uri.parse('https://www.google.com/maps/search/?api=1&query=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}');

/// Caregiver view: set the safe zone, turn monitoring on/off, and see the
/// patient phone's latest check and boundary events.
class SafeZoneTab extends StatelessWidget {
  const SafeZoneTab({super.key, required this.patient, this.clock, this.openUrl, this.mapTileUrl = osmTileUrl});

  final PatientProfile patient;

  /// Street-map tiles; null draws the map without them (tests).
  final String? mapTileUrl;
  final DateTime Function()? clock;
  final Future<bool> Function(Uri uri)? openUrl;

  Future<void> _open(BuildContext context, Uri uri) async {
    final ok = await (openUrl ?? (u) => launchUrl(u, mode: LaunchMode.externalApplication))(uri);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the map.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<SafeZoneRepository?>();
    if (repo == null) {
      return const Padding(padding: EdgeInsets.all(AppSpacing.md), child: OfflineSetupNotice());
    }
    final pid = patient.patientId;
    final now = (clock ?? DateTime.now)();
    return KeyedStreamBuilder<SafeZoneConfig?>(
      streamKey: pid,
      create: () => repo.watchZone(pid),
      builder: (context, zoneSnap) => KeyedStreamBuilder<PatientLocationStatus?>(
        streamKey: pid,
        create: () => repo.watchStatus(pid),
        builder: (context, statusSnap) => KeyedStreamBuilder<List<LocationEvent>>(
          streamKey: pid,
          create: () => repo.watchEvents(pid),
          builder: (context, eventSnap) => KeyedStreamBuilder<List<TrailPoint>>(
            streamKey: pid,
            create: () => repo.watchTrail(pid, now.subtract(trailWindow)),
            builder: (context, trailSnap) {
              if (zoneSnap.connectionState == ConnectionState.waiting && !zoneSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  _ZoneCard(
                    patient: patient,
                    zone: zoneSnap.data,
                    repo: repo,
                    status: statusSnap.data,
                    trail: trailSnap.data ?? const [],
                    tileUrl: mapTileUrl,
                    now: now,
                    onOpenMap: (u) => _open(context, u),
                  ),
                  if (zoneSnap.data != null && statusSnap.data?.consentGiven == true)
                    _MovementCard(
                      patient: patient,
                      zone: zoneSnap.data!,
                      trail: trailSnap.data ?? const [],
                      now: now,
                    ),
                  if (zoneSnap.data != null)
                    _PhoneStatusCard(
                      patient: patient,
                      zone: zoneSnap.data!,
                      status: statusSnap.data,
                      now: now,
                      onOpenMap: (u) => _open(context, u),
                    ),
                  if (zoneSnap.data != null)
                    _EventsCard(events: eventSnap.data ?? const [], onOpenMap: (u) => _open(context, u)),
                  const _LimitsNotice(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ZoneCard extends StatefulWidget {
  const _ZoneCard({
    required this.patient,
    required this.zone,
    required this.repo,
    required this.onOpenMap,
    required this.now,
    this.status,
    this.trail = const [],
    this.tileUrl,
  });

  final DateTime now;

  final PatientProfile patient;
  final SafeZoneConfig? zone;
  final SafeZoneRepository repo;
  final PatientLocationStatus? status;
  final List<TrailPoint> trail;
  final String? tileUrl;
  final ValueChanged<Uri> onOpenMap;

  @override
  State<_ZoneCard> createState() => _ZoneCardState();
}

class _ZoneCardState extends State<_ZoneCard> {
  double? _draftRadius;
  bool _locating = false;

  Future<void> _save({double? lat, double? lng, double? radius, bool? enabled, String? label}) async {
    final z = widget.zone;
    final config = SafeZoneConfig(
      patientId: widget.patient.patientId,
      configuredByCaregiverUid: context.read<SessionController>().currentUser?.uid ?? '',
      centerLatitude: lat ?? z!.centerLatitude,
      centerLongitude: lng ?? z!.centerLongitude,
      radiusMeters: radius ?? z?.radiusMeters ?? 300,
      isEnabled: enabled ?? z?.isEnabled ?? false,
      label: label ?? z?.label ?? 'Home',
      updatedAt: DateTime.now(),
    );
    await runWrite(context, widget.repo.saveZone(config), success: 'Safe zone saved.');
  }

  Future<void> _useMyLocation() async {
    final location = context.read<LocationSource>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _locating = true);
    LocationReading? fix;
    try {
      var access = await location.access();
      if (access == LocationAccess.denied || access == LocationAccess.unknown) access = await location.requestAccess();
      fix = access == LocationAccess.denied ? null : await location.current(precise: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
    if (fix == null) {
      messenger.showSnackBar(const SnackBar(
        duration: Duration(seconds: 8),
        content: Text(kIsWeb
            ? 'The browser did not share a location. Click the location icon in the address bar and choose Allow, '
                'or use "Enter Coordinates".'
            : 'Could not get this phone\'s location. Turn on Location, or use "Enter Coordinates".'),
      ));
      return;
    }
    if (!mounted) return;
    final reading = fix;
    final rough = reading.accuracyMeters > maxUsableAccuracyMeters;
    final label = widget.zone?.label ?? 'Home';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Set $label Here?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your location: ${reading.latitude.toStringAsFixed(5)}, ${reading.longitude.toStringAsFixed(5)}'),
            Text('Accurate to about ${formatDistance(reading.accuracyMeters)}.'),
            if (rough) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                kIsWeb
                    ? 'This is only a rough guess. A computer\'s browser has no GPS, so it estimates its position '
                        'from the internet connection, which can be kilometres off. Set Home from a phone standing '
                        'at the home, or use "Enter Coordinates".'
                    : 'This is only a rough fix. Step outdoors or near a window and try again, '
                        'or use "Enter Coordinates".',
                style: TextStyle(color: AppColors.gentleCoral, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(rough ? 'Use It Anyway' : 'Set $label Here'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _save(lat: reading.latitude, lng: reading.longitude);
  }

  Future<void> _enterCoordinates() async {
    final z = widget.zone;
    final formKey = GlobalKey<FormState>();
    String? validateCoord(String? v, double limit) {
      final n = double.tryParse(v?.trim() ?? '');
      return n == null || n.abs() > limit ? 'Enter a number between -$limit and $limit' : null;
    }

    final result = await showDialog<(double, double, String)>(
      context: context,
      builder: (_) => TextControllersScope(
        initialValues: [
          z?.centerLatitude.toStringAsFixed(6) ?? '',
          z?.centerLongitude.toStringAsFixed(6) ?? '',
          z?.label ?? 'Home',
        ],
        builder: (dialogContext, c) => AlertDialog(
          title: const Text('Safe Zone Centre'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tip: in Google Maps, long-press the home to copy its coordinates.'),
                TextFormField(
                  controller: c[0],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Latitude (e.g. 12.971599)'),
                  validator: (v) => validateCoord(v, 90),
                ),
                TextFormField(
                  controller: c[1],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Longitude (e.g. 77.594566)'),
                  validator: (v) => validateCoord(v, 180),
                ),
                TextFormField(
                  controller: c[2],
                  decoration: const InputDecoration(labelText: 'Name (e.g. Home)'),
                  validator: requiredText,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(dialogContext).pop(
                    (double.parse(c[0].text.trim()), double.parse(c[1].text.trim()), c[2].text.trim()),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    final (lat, lng, label) = result;
    await _save(lat: lat, lng: lng, label: label);
  }

  @override
  Widget build(BuildContext context) {
    final z = widget.zone;
    final textTheme = Theme.of(context).textTheme;
    final radius = _draftRadius ?? z?.radiusMeters ?? 300;
    final name = widget.patient.preferredName;
    final lock = homeLock(z, widget.status, widget.now);
    final locked = lock == HomeLock.patientOutside || lock == HomeLock.noRecentFix;
    final setButtons = Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        FilledButton.tonalIcon(
          icon: _locating
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location_rounded),
          label: Text(
            _locating ? 'Finding Your Location…' : (z == null ? 'Use My Current Location' : 'Move to My Location'),
          ),
          onPressed: _locating || locked ? null : _useMyLocation,
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.edit_location_alt_rounded),
          label: const Text('Enter Coordinates'),
          onPressed: locked ? null : _enterCoordinates,
        ),
      ],
    );

    if (z == null) {
      return SectionCard(
        title: 'Set Up a Safe Zone',
        icon: Icons.location_on_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Stand at ${widget.patient.preferredName}\'s home and tap "Use My Current Location", '
              'or enter the home\'s coordinates.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            setButtons,
          ],
        ),
      );
    }

    return SectionCard(
      title: 'Safe Zone · ${z.label}',
      icon: Icons.location_on_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Monitoring', style: textTheme.titleMedium),
            subtitle: Text(z.isEnabled ? 'On — alerts when ${widget.patient.preferredName} leaves the area' : 'Off'),
            value: z.isEnabled,
            onChanged: (on) => _save(enabled: on),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Centre: ${z.centerLatitude.toStringAsFixed(5)}, ${z.centerLongitude.toStringAsFixed(5)}',
                  style: textTheme.bodyMedium,
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Google Maps'),
                onPressed: () => widget.onOpenMap(mapsUri(z.centerLatitude, z.centerLongitude)),
              ),
            ],
          ),
          Text('Radius: ${formatDistance(radius)}', style: textTheme.titleMedium),
          Slider(
            value: radius.clamp(100, 2000).toDouble(),
            min: 100,
            max: 2000,
            divisions: 38,
            label: formatDistance(radius),
            onChanged: (v) => setState(() => _draftRadius = v),
            onChangeEnd: (v) async {
              await _save(radius: v);
              if (mounted) setState(() => _draftRadius = null);
            },
          ),
          SafeZoneMap(
            zone: z,
            radiusMeters: radius,
            patientName: widget.patient.preferredName,
            status: widget.status,
            trail: widget.trail,
            tileUrl: widget.tileUrl,
          ),
          const SizedBox(height: 4),
          Text(
            'Drag to pan; scroll or pinch to zoom.',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          _HomeLockNote(lock: lock, name: name, label: z.label, status: widget.status, now: widget.now),
          const SizedBox(height: AppSpacing.xs),
          setButtons,
        ],
      ),
    );
  }
}

/// Explains when Home can be moved: only while the patient is inside the zone.
class _HomeLockNote extends StatelessWidget {
  const _HomeLockNote({required this.lock, required this.name, required this.label, required this.now, this.status});

  final HomeLock lock;
  final String name;
  final String label;
  final PatientLocationStatus? status;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final at = status?.checkedAt;
    final (IconData icon, Color color, String text) = switch (lock) {
      HomeLock.setup => (
          Icons.lock_open_rounded,
          AppColors.textSecondary,
          '$label can be set now. Once $name\'s phone shares its location, $label can only be changed '
              'while $name is inside the safe zone.',
        ),
      HomeLock.open => (
          Icons.lock_open_rounded,
          AppColors.calmSuccess,
          '$name is inside the safe zone, so $label can be changed.',
        ),
      HomeLock.patientOutside => (
          Icons.lock_rounded,
          AppColors.gentleCoral,
          '$label is locked: $name is outside the safe zone. It can be changed once $name is back inside.',
        ),
      HomeLock.noRecentFix => (
          Icons.lock_rounded,
          AppColors.warmAmber,
          '$label is locked until $name\'s phone sends a clear location from inside the safe zone'
              '${at == null ? '' : ' (last one ${_ago(now.difference(at))})'}.',
        ),
    };
    return Semantics(
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color))),
        ],
      ),
    );
  }

  static String _ago(Duration d) =>
      d.inHours >= 1 ? '${d.inHours} h ago' : (d.inMinutes >= 1 ? '${d.inMinutes} min ago' : 'just now');
}

class _PhoneStatusCard extends StatelessWidget {
  const _PhoneStatusCard({
    required this.patient,
    required this.zone,
    required this.status,
    required this.now,
    required this.onOpenMap,
  });

  final PatientProfile patient;
  final SafeZoneConfig zone;
  final PatientLocationStatus? status;
  final DateTime now;
  final ValueChanged<Uri> onOpenMap;

  String _ago(DateTime t) {
    final d = now.difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    return DateFormat('d MMM, h:mm a').format(t);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final s = status;
    final name = patient.preferredName;

    final (String sharing, Color color) = switch (s) {
      null || PatientLocationStatus(consentGiven: false) => (
          'Waiting for $name to agree. A "Staying Safe" message appears on their home screen.',
          AppColors.warmAmber
        ),
      PatientLocationStatus(sharingEnabled: false) => ('Paused by $name from their Profile.', AppColors.warmAmber),
      PatientLocationStatus(permission: 'denied') => (
          'Location is turned off on $name\'s phone.',
          AppColors.gentleCoral
        ),
      PatientLocationStatus(permission: 'whileInUse') => (
          'Checks only while the app is open on $name\'s phone.',
          AppColors.warmAmber
        ),
      _ => ('Checks about every 15 minutes, even with the app closed (Android may delay this).', AppColors.calmSuccess),
    };

    final checked = s?.checkedAt;
    final stale =
        s != null && s.isActive && zone.isEnabled && (checked == null || now.difference(checked) > staleAfter);
    final zs = zoneStatusFromName(s?.zoneStatus);
    final (String place, Color placeColor) = switch (zs) {
      ZoneStatus.inside => ('Inside the safe zone', AppColors.calmSuccess),
      ZoneStatus.outside => ('OUTSIDE the safe zone', AppColors.gentleCoral),
      ZoneStatus.uncertain => ('Location too imprecise to tell', AppColors.warmAmber),
      ZoneStatus.unknown => ('No location yet', AppColors.textSecondary),
    };

    return SectionCard(
      title: '$name\'s Phone',
      icon: Icons.phone_android_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(sharing, style: textTheme.bodyLarge?.copyWith(color: color)),
          if (s != null && s.consentGiven) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(place, style: textTheme.titleLarge?.copyWith(color: placeColor)),
            if (checked != null)
              Text([
                'Last checked ${_ago(checked)}',
                if (s.distanceMeters != null) '${formatDistance(s.distanceMeters!)} from ${zone.label}',
                if (s.accuracyMeters != null) '± ${formatDistance(s.accuracyMeters!)}',
              ].join(' · ')),
            if (stale)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  'No recent check. The phone may be off, out of battery, without signal, or in battery saver.',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.warmAmber),
                ),
              ),
            if (s.latitude != null && s.longitude != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.map_rounded),
                  label: const Text('Open Last Location in Maps'),
                  onPressed: () => onOpenMap(mapsUri(s.latitude!, s.longitude!)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _EventsCard extends StatelessWidget {
  const _EventsCard({required this.events, required this.onOpenMap});

  final List<LocationEvent> events;
  final ValueChanged<Uri> onOpenMap;

  @override
  Widget build(BuildContext context) {
    final boundary = events.where((e) => e.eventType == 'exit' || e.eventType == 'return').take(10).toList();
    return SectionCard(
      title: 'Recent Events',
      icon: Icons.history_rounded,
      child: boundary.isEmpty
          ? const EmptyHint('No exits recorded.')
          : Column(
              children: [
                for (final e in boundary)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      e.eventType == 'exit' ? Icons.logout_rounded : Icons.login_rounded,
                      color: e.eventType == 'exit' ? AppColors.gentleCoral : AppColors.calmSuccess,
                    ),
                    title: Text(e.eventType == 'exit' ? 'Left the safe zone' : 'Came back'),
                    subtitle: Text(
                      '${DateFormat('EEE d MMM, h:mm a').format(e.recordedAt)} · ${formatDistance(e.distanceMeters)} from centre',
                    ),
                    trailing: IconButton(
                      tooltip: 'Open in Maps',
                      icon: const Icon(Icons.map_rounded),
                      onPressed: () => onOpenMap(mapsUri(e.latitude, e.longitude)),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _LimitsNotice extends StatelessWidget {
  const _LimitsNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.warmAmberSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warmAmber.withValues(alpha: 0.35)),
      ),
      child: const Text(
        'While ${AppConstants.appName} is open on the patient\'s phone, the map updates within a minute or two as they move. '
        'With the app closed, the phone checks about every 15 minutes, and Android can delay checks further when '
        'the phone is idle, in battery saver, switched off, or without signal. Alerts can arrive late or not at all. '
        'Do not rely on it in an emergency — call 112 and the patient directly.',
      ),
    );
  }
}

/// What the recent trail says: moving or still, towards or away from home,
/// how far, how long outside, and how urgent it looks.
class _MovementCard extends StatelessWidget {
  const _MovementCard({required this.patient, required this.zone, required this.trail, required this.now});

  final PatientProfile patient;
  final SafeZoneConfig zone;
  final List<TrailPoint> trail;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final m = const MovementAnalyzer().analyze(trail, zone, now, name: patient.preferredName);
    final (Color color, Color soft, IconData icon) = switch (m.alert) {
      MovementAlert.act => (AppColors.gentleCoral, AppColors.gentleCoralSoft, Icons.warning_rounded),
      MovementAlert.watch => (AppColors.warmAmber, AppColors.warmAmberSoft, Icons.visibility_rounded),
      MovementAlert.calm => (AppColors.calmSuccess, AppColors.calmSuccessSoft, Icons.check_circle_rounded),
    };
    final stateText = switch (m.state) {
      MovementState.still => 'Staying put',
      MovementState.walking => 'Walking',
      MovementState.travelling => 'Moving fast',
      MovementState.unknown => 'Not known',
    };
    final directionText = switch (m.direction) {
      MovementDirection.awayFromHome => 'Away from ${zone.label}',
      MovementDirection.towardsHome => 'Towards ${zone.label}',
      MovementDirection.steady => 'Same distance',
      MovementDirection.unknown => 'Not known',
    };
    String duration(Duration d) =>
        d.inHours >= 1 ? '${d.inHours} h ${d.inMinutes.remainder(60)} min' : '${d.inMinutes} min';

    return SectionCard(
      title: 'Live Movement',
      icon: Icons.directions_walk_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text(m.headline, style: textTheme.titleMedium?.copyWith(color: color))),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              _Fact('Now', stateText),
              if (m.speedMetersPerSecond != null && m.state != MovementState.unknown)
                _Fact('Speed', '${(m.speedMetersPerSecond! * 3.6).toStringAsFixed(1)} km/h'),
              _Fact('Direction', directionText),
              _Fact('Moved (24 h)', formatDistance(m.distanceTravelledMeters)),
              _Fact('Farthest from ${zone.label}', formatDistance(m.farthestMeters)),
              _Fact('Outside the zone (24 h)', duration(m.timeOutside)),
              if (m.lastSeen != null) _Fact('Last update', DateFormat('h:mm a').format(m.lastSeen!)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
        Text(value, style: textTheme.titleMedium),
      ],
    );
  }
}
