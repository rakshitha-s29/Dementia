import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dementia_care/core/theme/app_colors.dart';
import 'package:dementia_care/features/safe_zone/domain/geofence.dart';
import 'package:dementia_care/shared/models/models.dart';

/// OpenStreetMap street tiles: free, no API key. See the tile usage policy at
/// https://operations.osmfoundation.org/policies/tiles/.
const String osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// A street map of the safe zone: the zone circle, home, the patient's last
/// position (with its accuracy), and the movement trail. Tapping the map
/// offers to move the zone centre there.
class SafeZoneMap extends StatefulWidget {
  const SafeZoneMap({
    super.key,
    required this.zone,
    required this.radiusMeters,
    required this.patientName,
    this.status,
    this.trail = const [],
    this.onPickCentre,
    this.tileUrl = osmTileUrl,
    this.height = 380,
  });

  final SafeZoneConfig zone;

  /// Drawn radius (follows the slider while it is being dragged).
  final double radiusMeters;
  final String patientName;
  final PatientLocationStatus? status;
  final List<TrailPoint> trail;
  final ValueChanged<LatLng>? onPickCentre;

  /// Null draws no street tiles (tests, or offline).
  final String? tileUrl;
  final double height;

  @override
  State<SafeZoneMap> createState() => _SafeZoneMapState();
}

class _SafeZoneMapState extends State<SafeZoneMap> {
  final _controller = MapController();
  bool _ready = false;

  LatLng get _home => LatLng(widget.zone.centerLatitude, widget.zone.centerLongitude);

  LatLng? get _patient {
    final s = widget.status;
    if (s == null || s.latitude == null || s.longitude == null || !s.consentGiven) return null;
    return LatLng(s.latitude!, s.longitude!);
  }

  /// Home, the zone's edge and the patient, all in view.
  CameraFit _fitAll() {
    final r = widget.radiusMeters;
    const d = Distance();
    final points = <LatLng>[
      d.offset(_home, r, 0),
      d.offset(_home, r, 90),
      d.offset(_home, r, 180),
      d.offset(_home, r, 270),
      if (_patient != null) _patient!,
      for (final p in widget.trail) LatLng(p.latitude, p.longitude),
    ];
    return CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(36), maxZoom: 18);
  }

  void _show(CameraFit fit) {
    if (_ready) _controller.fitCamera(fit);
  }

  @override
  void didUpdateWidget(SafeZoneMap old) {
    super.didUpdateWidget(old);
    // A new centre (moved zone, or another patient) recentres the map.
    if (old.zone.centerLatitude != widget.zone.centerLatitude ||
        old.zone.centerLongitude != widget.zone.centerLongitude ||
        old.zone.patientId != widget.zone.patientId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show(_fitAll()));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color get _patientColor => switch (zoneStatusFromName(widget.status?.zoneStatus)) {
        ZoneStatus.outside => AppColors.gentleCoral,
        ZoneStatus.inside => AppColors.calmSuccess,
        _ => AppColors.warmAmber,
      };

  @override
  Widget build(BuildContext context) {
    final patient = _patient;
    final trail = [for (final p in widget.trail) LatLng(p.latitude, p.longitude)];
    final accuracy = widget.status?.accuracyMeters;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCameraFit: _fitAll(),
                minZoom: 3,
                maxZoom: 19,
                backgroundColor: AppColors.surfaceMuted,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onMapReady: () => _ready = true,
                onTap: widget.onPickCentre == null ? null : (_, point) => widget.onPickCentre!(point),
              ),
              children: [
                if (widget.tileUrl != null)
                  TileLayer(
                    urlTemplate: widget.tileUrl,
                    userAgentPackageName: 'com.smriticare.dementia_care',
                    // Dark mode: invert the street map so it isn't a bright glare.
                    tileBuilder: AppColors.dark ? darkModeTileBuilder : null,
                  ),
                CircleLayer(circles: [
                  CircleMarker(
                    point: _home,
                    radius: widget.radiusMeters,
                    useRadiusInMeter: true,
                    color: AppColors.primary.withValues(alpha: 0.14),
                    borderColor: AppColors.primary,
                    borderStrokeWidth: 3,
                  ),
                  if (patient != null && accuracy != null && accuracy > 0)
                    CircleMarker(
                      point: patient,
                      radius: accuracy,
                      useRadiusInMeter: true,
                      color: _patientColor.withValues(alpha: 0.12),
                      borderColor: _patientColor.withValues(alpha: 0.5),
                      borderStrokeWidth: 1,
                    ),
                ]),
                if (trail.length >= 2)
                  PolylineLayer(polylines: [
                    Polyline(
                      points: [...trail, if (patient != null) patient],
                      strokeWidth: 4,
                      color: AppColors.secondary.withValues(alpha: 0.8),
                      borderStrokeWidth: 2,
                      borderColor: Colors.white,
                    ),
                  ]),
                MarkerLayer(markers: [
                  for (final p in widget.trail.take(widget.trail.isEmpty ? 0 : widget.trail.length - 1))
                    Marker(
                      point: LatLng(p.latitude, p.longitude),
                      width: 10,
                      height: 10,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.secondary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  Marker(
                    point: _home,
                    width: 44,
                    height: 44,
                    child: Tooltip(
                      message: widget.zone.label,
                      child: _Pin(icon: Icons.home_rounded, color: AppColors.primary),
                    ),
                  ),
                  if (patient != null)
                    Marker(
                      point: patient,
                      width: 48,
                      height: 48,
                      child: Tooltip(
                        message: widget.patientName,
                        child: _Pin(icon: Icons.person_pin_circle_rounded, color: _patientColor),
                      ),
                    ),
                ]),
                if (widget.tileUrl != null)
                  SimpleAttributionLayer.singleLink(
                    alignment: Alignment.bottomLeft,
                    backgroundColor: Colors.white,
                    text: '© OpenStreetMap contributors',
                    onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
                  ),
              ],
            ),
            Positioned(
              right: 8,
              top: 8,
              child: Column(
                children: [
                  _MapButton(
                    tooltip: 'Zoom in',
                    icon: Icons.add_rounded,
                    onPressed: () =>
                        _ready ? _controller.move(_controller.camera.center, _controller.camera.zoom + 1) : null,
                  ),
                  _MapButton(
                    tooltip: 'Zoom out',
                    icon: Icons.remove_rounded,
                    onPressed: () =>
                        _ready ? _controller.move(_controller.camera.center, _controller.camera.zoom - 1) : null,
                  ),
                  _MapButton(
                      tooltip: 'Show everything', icon: Icons.fit_screen_rounded, onPressed: () => _show(_fitAll())),
                  _MapButton(
                    tooltip: 'Centre on ${widget.zone.label}',
                    icon: Icons.home_rounded,
                    onPressed: () => _ready ? _controller.move(_home, 17) : null,
                  ),
                  if (patient != null)
                    _MapButton(
                      tooltip: 'Show ${widget.patientName}',
                      icon: Icons.person_search_rounded,
                      onPressed: () => _ready ? _controller.move(patient, 17) : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Icon(icon, color: AppColors.onPrimary, size: 22),
      );
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.tooltip, required this.icon, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          elevation: 2,
          child: IconButton(tooltip: tooltip, icon: Icon(icon, color: AppColors.textPrimary), onPressed: onPressed),
        ),
      );
}
