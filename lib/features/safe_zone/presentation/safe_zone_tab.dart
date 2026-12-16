import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/core/theme/app_spacing.dart';
import 'package:dementia_care/features/safe_zone/data/location_source.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_repository.dart';
import 'package:dementia_care/features/safe_zone/domain/geofence.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/shared/widgets/hub_ui.dart';
import 'package:dementia_care/shared/widgets/text_controllers_scope.dart';

/// A check older than this, while sharing is on, is flagged as stale.
const Duration staleAfter = Duration(minutes: 45);

Uri mapsUri(double lat, double lng) =>
    Uri.parse('https://www.google.com/maps/search/?api=1&query=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}');

/// Caregiver view: set the safe zone, turn monitoring on/off, and see the
/// patient phone's latest check and boundary events.
class SafeZoneTab extends StatelessWidget {
  const SafeZoneTab({super.key, required this.patient, this.clock, this.openUrl});

  final PatientProfile patient;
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
          builder: (context, eventSnap) {
            if (zoneSnap.connectionState == ConnectionState.waiting && !zoneSnap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _ZoneCard(patient: patient, zone: zoneSnap.data, repo: repo, onOpenMap: (u) => _open(context, u)),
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
    );
  }
}

class _ZoneCard extends StatefulWidget {
  const _ZoneCard({required this.patient, required this.zone, required this.repo, required this.onOpenMap});

  final PatientProfile patient;
  final SafeZoneConfig? zone;
  final SafeZoneRepository repo;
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
    try {
      var access = await location.access();
      if (access == LocationAccess.denied || access == LocationAccess.unknown) access = await location.requestAccess();
      final fix = access == LocationAccess.denied ? null : await location.current();
      if (fix == null) {
        messenger.showSnackBar(const SnackBar(
          content: Text('Could not get this phone\'s location. Turn on Location, or enter the address coordinates.'),
        ));
        return;
      }
      if (!mounted) return;
      await _save(lat: fix.latitude, lng: fix.longitude);
      if (fix.accuracyMeters > 100) {
        messenger.showSnackBar(SnackBar(
          content: Text('Saved, but the location is only accurate to about ${formatDistance(fix.accuracyMeters)}. '
              'Try again outdoors or near a window.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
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
    final setButtons = Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        FilledButton.tonalIcon(
          icon: _locating
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location_rounded),
          label: Text(z == null ? 'Use My Current Location' : 'Move to My Location'),
          onPressed: _locating ? null : _useMyLocation,
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.edit_location_alt_rounded),
          label: const Text('Enter Coordinates'),
          onPressed: _enterCoordinates,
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
                icon: const Icon(Icons.map_rounded),
                label: const Text('Map'),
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
          setButtons,
        ],
      ),
    );
  }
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
      PatientLocationStatus(permission: 'denied') => ('Location is turned off on $name\'s phone.', AppColors.gentleCoral),
      PatientLocationStatus(permission: 'whileInUse') => (
          'Checks only while the app is open on $name\'s phone.',
          AppColors.warmAmber
        ),
      _ => ('Checks about every 15 minutes, even with the app closed (Android may delay this).', AppColors.calmSuccess),
    };

    final checked = s?.checkedAt;
    final stale = s != null && s.isActive && zone.isEnabled && (checked == null || now.difference(checked) > staleAfter);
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
        'This is not real-time tracking. The patient\'s phone checks its location about every 15 minutes, '
        'and Android can delay checks further when the phone is idle, in battery saver, switched off, or '
        'without signal. Alerts can arrive late or not at all. Do not rely on it in an emergency — '
        'call 112 and the patient directly.',
      ),
    );
  }
}
