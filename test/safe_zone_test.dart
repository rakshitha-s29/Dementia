import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/safe_zone/data/background_checks.dart';
import 'package:dementia_care/features/safe_zone/data/location_source.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_monitor.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_repository.dart';
import 'package:dementia_care/features/safe_zone/domain/geofence.dart';
import 'package:dementia_care/features/safe_zone/presentation/patient_safe_zone_card.dart';
import 'package:dementia_care/features/safe_zone/domain/movement.dart';
import 'package:dementia_care/features/safe_zone/presentation/safe_zone_map.dart';
import 'package:dementia_care/features/safe_zone/presentation/safe_zone_tab.dart';
import 'package:dementia_care/shared/models/models.dart';
import 'package:dementia_care/l10n/app_localizations.dart';

final _now = DateTime(2026, 12, 16, 10, 0);
const _home = (12.9716, 77.5946);

/// About [meters] north of home (1° latitude ≈ 111.2 km).
(double, double) _north(double meters) => (_home.$1 + meters / 111195, _home.$2);

SafeZoneConfig _zone({bool enabled = true, double radius = 300}) => SafeZoneConfig(
      patientId: 'pat_1',
      configuredByCaregiverUid: 'uid_cg',
      centerLatitude: _home.$1,
      centerLongitude: _home.$2,
      radiusMeters: radius,
      isEnabled: enabled,
      label: 'Home',
      updatedAt: _now,
    );

LocationReading _at((double, double) p, {double accuracy = 20}) =>
    LocationReading(latitude: p.$1, longitude: p.$2, accuracyMeters: accuracy, at: _now);

PatientProfile _patient() => PatientProfile(
      patientId: 'pat_1',
      patientUid: 'uid_patient',
      fullName: 'Ramesh Kumar',
      preferredName: 'Ramesh',
      primaryCaregiverUid: 'uid_cg',
      caregiverUids: const ['uid_cg', 'uid_cg2'],
      createdAt: _now,
      updatedAt: _now,
    );

PatientLocationStatus _status({
  bool consent = true,
  bool sharing = true,
  String permission = 'always',
  String zoneStatus = 'unknown',
  DateTime? checkedAt,
  double? distance,
  (double, double)? at,
}) =>
    PatientLocationStatus(
      patientId: 'pat_1',
      consentGiven: consent,
      sharingEnabled: sharing,
      permission: permission,
      zoneStatus: zoneStatus,
      checkedAt: checkedAt,
      distanceMeters: distance,
      latitude: checkedAt == null ? null : (at ?? _home).$1,
      longitude: checkedAt == null ? null : (at ?? _home).$2,
      accuracyMeters: checkedAt == null ? null : 20,
      updatedAt: _now,
    );

class _FakeRepo implements SafeZoneRepository {
  SafeZoneConfig? zone;
  PatientLocationStatus? status;
  final List<LocationEvent> events = [];
  final List<AppNotification> notifications = [];
  final List<SafeZoneConfig> savedZones = [];
  int _id = 0;

  @override
  Stream<SafeZoneConfig?> watchZone(String patientId) => Stream.value(zone);

  @override
  Future<SafeZoneConfig?> getZone(String patientId) async => zone;

  @override
  Future<void> saveZone(SafeZoneConfig z) async {
    savedZones.add(z);
    zone = z;
  }

  @override
  Stream<PatientLocationStatus?> watchStatus(String patientId) => Stream.value(status);

  @override
  Future<PatientLocationStatus?> getStatus(String patientId) async => status;

  @override
  Future<void> saveStatus(PatientLocationStatus s) async => status = s;

  @override
  Stream<List<LocationEvent>> watchEvents(String patientId) => Stream.value(List.of(events));

  @override
  Future<void> addEvent(LocationEvent event) async => events.add(event);

  @override
  Future<void> sendNotification(AppNotification n) async => notifications.add(n);

  final List<TrailPoint> trail = [];

  @override
  Stream<List<TrailPoint>> watchTrail(String patientId, DateTime since) =>
      Stream.value(trail.where((p) => !p.recordedAt.isBefore(since)).toList());

  @override
  Future<void> addTrailPoint(TrailPoint point) async => trail.add(point);

  @override
  String newId(String collection) => '${collection}_${_id++}';
}

class _FakeLocation implements LocationSource {
  _FakeLocation({this.accessValue = LocationAccess.always, this.requestResult = LocationAccess.always, this.fix});

  LocationAccess accessValue;
  LocationAccess requestResult;
  LocationReading? fix;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<LocationAccess> access() async => accessValue;

  @override
  Future<LocationAccess> requestAccess() async {
    requests++;
    accessValue = requestResult;
    return requestResult;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<LocationReading?> current({bool precise = false}) async => fix;

  @override
  Stream<LocationReading> watch() => const Stream.empty();
}

class _FakeScheduler implements BackgroundCheckScheduler {
  int enabled = 0;
  int disabled = 0;

  @override
  Future<void> enable() async => enabled++;

  @override
  Future<void> disable() async => disabled++;
}

void main() {
  group('geofence maths', () {
    test('distance is accurate to a few metres', () {
      final p = _north(1000);
      expect(distanceMeters(_home.$1, _home.$2, p.$1, p.$2), closeTo(1000, 5));
    });

    test('leaving needs to be clearly past the edge, accounting for accuracy', () {
      const e = GeofenceEvaluator();
      final zone = _zone(); // 300 m, margin 30 m
      expect(e.evaluate(zone, _at(_north(100)), ZoneStatus.unknown), ZoneStatus.inside);
      expect(e.evaluate(zone, _at(_north(320)), ZoneStatus.inside), ZoneStatus.inside, reason: 'within margin');
      expect(e.evaluate(zone, _at(_north(360), accuracy: 50), ZoneStatus.inside), ZoneStatus.inside,
          reason: 'could still be inside given accuracy');
      expect(e.evaluate(zone, _at(_north(500)), ZoneStatus.inside), ZoneStatus.outside);
    });

    test('coming back needs to be clearly inside (no flapping at the edge)', () {
      const e = GeofenceEvaluator();
      final zone = _zone();
      expect(e.evaluate(zone, _at(_north(290)), ZoneStatus.outside), ZoneStatus.outside);
      expect(e.evaluate(zone, _at(_north(250)), ZoneStatus.outside), ZoneStatus.inside);
    });

    test('imprecise fixes never change the state', () {
      final zone = _zone();
      final far = _at(_north(2000), accuracy: 500);
      expect(const GeofenceEvaluator().evaluate(zone, far, ZoneStatus.inside), ZoneStatus.uncertain);
      expect(checkReading(zone, far, ZoneStatus.inside).status, ZoneStatus.inside);
      expect(checkReading(zone, far, ZoneStatus.inside).leftZone, isFalse);
      expect(checkReading(zone, far, ZoneStatus.unknown).status, ZoneStatus.uncertain);
    });

    test('formats distances', () {
      expect(formatDistance(350.4), '350 m');
      expect(formatDistance(1250), '1.3 km');
    });
  });

  group('SafeZoneMonitor', () {
    SafeZoneMonitor monitor(_FakeRepo repo, _FakeLocation loc) =>
        SafeZoneMonitor(repo: repo, location: loc, clock: () => _now);

    test('does nothing without a zone, with monitoring off, or without consent', () async {
      final repo = _FakeRepo();
      final loc = _FakeLocation(fix: _at(_north(800)));
      expect(await monitor(repo, loc).checkOnce(_patient()), CheckOutcome.notConfigured);
      repo.zone = _zone(enabled: false);
      expect(await monitor(repo, loc).checkOnce(_patient()), CheckOutcome.monitoringOff);
      repo.zone = _zone();
      expect(await monitor(repo, loc).checkOnce(_patient()), CheckOutcome.noConsent);
      repo.status = _status(sharing: false);
      expect(await monitor(repo, loc).checkOnce(_patient()), CheckOutcome.noConsent);
      expect(repo.notifications, isEmpty);
    });

    test('alerts every caregiver once on leaving, and again on returning', () async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status(zoneStatus: 'inside');
      final loc = _FakeLocation(fix: _at(_north(800)));

      expect(await monitor(repo, loc).checkOnce(_patient()), CheckOutcome.checked);
      expect(repo.status!.zoneStatus, 'outside');
      expect(repo.status!.distanceMeters, closeTo(800, 5));
      expect(repo.events.single.eventType, 'exit');
      expect(repo.notifications.map((n) => n.recipientUid), unorderedEquals(['uid_cg', 'uid_cg2']));
      expect(repo.notifications.first.type, 'safe_zone_exit');
      expect(repo.notifications.first.title, 'Ramesh left the safe zone');

      // Still outside: no repeat alert.
      loc.fix = _at(_north(900));
      await monitor(repo, loc).checkOnce(_patient());
      expect(repo.events, hasLength(1));
      expect(repo.notifications, hasLength(2));

      // Back home.
      loc.fix = _at(_north(50));
      await monitor(repo, loc).checkOnce(_patient());
      expect(repo.events.last.eventType, 'return');
      expect(repo.notifications.last.type, 'safe_zone_return');
      expect(repo.status!.zoneStatus, 'inside');
    });

    test('records lost location permission without alerting', () async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status();
      final loc = _FakeLocation(accessValue: LocationAccess.denied, fix: _at(_north(800)));
      expect(await monitor(repo, loc).checkOnce(_patient()), CheckOutcome.noLocation);
      expect(repo.status!.permission, 'denied');
      expect(repo.notifications, isEmpty);
    });
  });

  group('screens', () {
    Future<(_FakeRepo, _FakeLocation, _FakeScheduler)> pump(
      WidgetTester tester,
      Widget child, {
      required _FakeRepo repo,
      _FakeLocation? location,
      UserRole role = UserRole.patient,
      double height = 2400,
    }) async {
      tester.view.physicalSize = Size(1080, height);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final loc = location ?? _FakeLocation(fix: _at(_north(10)));
      final scheduler = _FakeScheduler();
      final session = SessionController(authService: _Auth(role), pairingStore: PatientPairingStore(store: _Mem()));
      await session.signInWithEmail(email: 'x@test', password: 'x', role: role);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionController>.value(value: session),
          Provider<TtsService>.value(value: _SilentTts()),
          Provider<SafeZoneRepository?>.value(value: repo),
          Provider<LocationSource>.value(value: loc),
          Provider<BackgroundCheckScheduler>.value(value: scheduler),
        ],
        child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.buildTheme(highContrast: false),
            home: Scaffold(body: child)),
      ));
      await tester.pumpAndSettle();
      return (repo, loc, scheduler);
    }

    testWidgets('patient agrees, gets asked for location, and background checks start', (tester) async {
      final repo = _FakeRepo()..zone = _zone();
      final loc = _FakeLocation(
          accessValue: LocationAccess.unknown, requestResult: LocationAccess.always, fix: _at(_north(20)));
      final (_, _, scheduler) = await pump(
        tester,
        ListView(children: [PatientSafeZoneCard(clock: () => _now)]),
        repo: repo,
        location: loc,
      );

      expect(find.text('Staying Safe'), findsOneWidget);
      await tester.tap(find.text('Yes, Share My Location'));
      await tester.pumpAndSettle();
      expect(loc.requests, 1);
      expect(repo.status!.consentGiven, isTrue);
      expect(repo.status!.sharingEnabled, isTrue);
      expect(repo.status!.consentAt, _now);
      expect(repo.status!.zoneStatus, 'inside', reason: 'first check ran');
      expect(scheduler.enabled, 1);
    });

    testWidgets('while-in-use permission asks for "Allow all the time" in Settings', (tester) async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status(permission: 'whileInUse');
      final (_, loc, _) = await pump(
        tester,
        ListView(children: [PatientSafeZoneCard(clock: () => _now)]),
        repo: repo,
        location: _FakeLocation(accessValue: LocationAccess.whileInUse, fix: _at(_north(20))),
      );
      expect(find.text('One More Step'), findsOneWidget);
      await tester.tap(find.text('Open Settings'));
      expect(loc.settingsOpened, 1);
    });

    testWidgets('nothing is shown to the patient when monitoring is off', (tester) async {
      final repo = _FakeRepo()..zone = _zone(enabled: false);
      await pump(tester, ListView(children: [PatientSafeZoneCard(clock: () => _now)]), repo: repo);
      expect(find.text('Staying Safe'), findsNothing);
    });

    testWidgets('patient can pause sharing from Profile', (tester) async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status();
      final (_, _, scheduler) = await pump(tester, ShareLocationSwitch(clock: () => _now), repo: repo);
      await tester.tap(find.text('Share My Location'));
      await tester.pumpAndSettle();
      expect(repo.status!.sharingEnabled, isFalse);
      expect(scheduler.disabled, 1);
    });

    testWidgets('caregiver sets the zone from their own phone location', (tester) async {
      final repo = _FakeRepo();
      await pump(
        tester,
        SafeZoneTab(patient: _patient(), clock: () => _now, mapTileUrl: null),
        repo: repo,
        location: _FakeLocation(fix: _at(_home)),
        role: UserRole.caregiver,
      );
      expect(find.text('Set Up a Safe Zone'), findsOneWidget);
      await tester.tap(find.text('Use My Current Location'));
      await tester.pumpAndSettle();
      // The fix and its accuracy are shown before anything is saved.
      expect(find.text('Set Home Here?'), findsOneWidget);
      expect(find.text('Accurate to about 20 m.'), findsOneWidget);
      expect(repo.savedZones, isEmpty);
      await tester.tap(find.text('Set Home Here'));
      await tester.pumpAndSettle();
      final saved = repo.savedZones.single;
      expect((saved.centerLatitude, saved.centerLongitude), _home);
      expect(saved.radiusMeters, 300);
      expect(saved.isEnabled, isFalse, reason: 'monitoring is switched on separately');
      expect(saved.configuredByCaregiverUid, 'uid_cg');
    });

    testWidgets('caregiver sees an outside status, stale warning, events, and can open the map', (tester) async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status(zoneStatus: 'outside', checkedAt: _now.subtract(const Duration(hours: 2)), distance: 820)
        ..events.add(LocationEvent(
          eventId: 'e1',
          patientId: 'pat_1',
          latitude: _north(820).$1,
          longitude: _home.$2,
          distanceMeters: 820,
          isInsideSafeZone: false,
          recordedAt: _now.subtract(const Duration(hours: 2)),
          idempotencyKey: 'e1',
          eventType: 'exit',
        ));
      final opened = <Uri>[];
      await pump(
        tester,
        SafeZoneTab(
          patient: _patient(),
          clock: () => _now,
          mapTileUrl: null,
          openUrl: (u) async {
            opened.add(u);
            return true;
          },
        ),
        repo: repo,
        role: UserRole.caregiver,
        height: 6000,
      );

      expect(find.text('OUTSIDE the safe zone'), findsOneWidget);
      expect(find.textContaining('820 m from Home'), findsOneWidget);
      expect(find.textContaining('No recent check'), findsOneWidget);

      await tester.tap(find.text('Open Last Location in Maps'));
      expect(opened.single.toString(), contains('google.com/maps/search/?api=1&query=12.971600,77.594600'));

      expect(find.text('Left the safe zone'), findsOneWidget);
      expect(find.textContaining('Do not rely on it in an emergency'), findsOneWidget);

      await tester.ensureVisible(find.text('Monitoring'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monitoring'));
      await tester.pumpAndSettle();
      expect(repo.savedZones.last.isEnabled, isFalse);
    });

    testWidgets('caregiver sees the map and live movement; Home is locked while the patient is outside',
        (tester) async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status(zoneStatus: 'outside', checkedAt: _now, distance: 700, at: _north(700));
      repo.trail.addAll([
        _point(400, 'outside', 10),
        _point(550, 'outside', 5),
        _point(700, 'outside', 0),
      ]);
      await pump(
        tester,
        SafeZoneTab(patient: _patient(), clock: () => _now, mapTileUrl: null),
        repo: repo,
        location: _FakeLocation(fix: _at(_home)),
        role: UserRole.caregiver,
        height: 6000,
      );

      expect(find.byType(SafeZoneMap), findsOneWidget);
      expect(find.text('Live Movement'), findsOneWidget);
      expect(find.textContaining('outside the safe zone and moving away'), findsOneWidget);
      expect(find.text('Away from Home'), findsOneWidget);

      // Tapping the map never moves Home.
      await tester.tapAt(tester.getTopLeft(find.byType(FlutterMap)) + const Offset(60, 120));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      expect(find.textContaining('Home is locked: Ramesh is outside the safe zone'), findsOneWidget);
      await tester.tap(find.text('Move to My Location'));
      await tester.tap(find.text('Enter Coordinates'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(repo.savedZones, isEmpty);
    });

    testWidgets('Home can be moved while the patient is inside the zone', (tester) async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status(zoneStatus: 'inside', checkedAt: _now, distance: 50, at: _north(50));
      await pump(
        tester,
        SafeZoneTab(patient: _patient(), clock: () => _now, mapTileUrl: null),
        repo: repo,
        location: _FakeLocation(fix: _at(_north(30))),
        role: UserRole.caregiver,
        height: 6000,
      );
      expect(find.textContaining('Ramesh is inside the safe zone, so Home can be changed'), findsOneWidget);
      await tester.tap(find.text('Move to My Location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set Home Here'));
      await tester.pumpAndSettle();
      expect(repo.savedZones.single.centerLatitude, closeTo(_north(30).$1, 1e-9));
    });

    test('homeLock: setup, inside, outside, and old or rough fixes', () {
      final zone = _zone();
      expect(homeLock(null, null, _now), HomeLock.setup);
      expect(homeLock(zone, _status(), _now), HomeLock.setup, reason: 'phone has not reported yet');
      expect(homeLock(zone, _status(checkedAt: _now, at: _north(100)), _now), HomeLock.open);
      expect(homeLock(zone, _status(checkedAt: _now, at: _north(400)), _now), HomeLock.patientOutside);
      expect(
        homeLock(zone, _status(checkedAt: _now.subtract(const Duration(hours: 1))), _now),
        HomeLock.noRecentFix,
      );
    });
  });

  group('movement trail', () {
    test('the phone adds a trail point when it moves or after a quiet spell', () async {
      final repo = _FakeRepo()
        ..zone = _zone()
        ..status = _status();
      final loc = _FakeLocation(fix: _at(_north(10)));
      var clock = _now;
      final monitor = SafeZoneMonitor(repo: repo, location: loc, clock: () => clock);

      await monitor.checkOnce(_patient(), liveReading: _reading(_north(10), clock));
      expect(repo.trail, hasLength(1));

      clock = _now.add(const Duration(minutes: 1));
      await monitor.checkOnce(_patient(), liveReading: _reading(_north(15), clock));
      expect(repo.trail, hasLength(1), reason: 'moved only 5 m a minute later');

      clock = _now.add(const Duration(minutes: 2));
      await monitor.checkOnce(_patient(), liveReading: _reading(_north(80), clock));
      expect(repo.trail, hasLength(2));
      expect(repo.trail.last.distanceMeters, closeTo(80, 1));

      clock = _now.add(const Duration(minutes: 13));
      await monitor.checkOnce(_patient(), liveReading: _reading(_north(80), clock));
      expect(repo.trail, hasLength(3), reason: 'a still patient still shows up every 10 minutes');
    });

    test('analysis: walking away outside the zone needs action', () {
      final m = const MovementAnalyzer().analyze(
        [_point(400, 'outside', 10), _point(550, 'outside', 5), _point(700, 'outside', 0)],
        _zone(),
        _now,
        name: 'Ramesh',
      );
      expect(m.alert, MovementAlert.act);
      expect(m.direction, MovementDirection.awayFromHome);
      expect(m.state, MovementState.walking);
      expect(m.distanceTravelledMeters, closeTo(300, 2));
      expect(m.farthestMeters, closeTo(700, 1));
      expect(m.timeOutside, const Duration(minutes: 10));
    });

    test('analysis: heading back is watched, fast movement is flagged', () {
      final back =
          const MovementAnalyzer().analyze([_point(900, 'outside', 10), _point(600, 'outside', 0)], _zone(), _now);
      expect(back.alert, MovementAlert.watch);
      expect(back.direction, MovementDirection.towardsHome);

      final car = const MovementAnalyzer()
          .analyze([_point(500, 'outside', 2), _point(1500, 'outside', 0)], _zone(), _now, name: 'Ramesh');
      expect(car.state, MovementState.travelling);
      expect(car.alert, MovementAlert.act);
      expect(car.headline, contains('moving fast'));
    });

    test('analysis: GPS jitter at home is not movement, and old data is stale', () {
      final home = const MovementAnalyzer().analyze(
        [
          _point(5, 'inside', 20, accuracy: 30),
          _point(25, 'inside', 10, accuracy: 30),
          _point(10, 'inside', 0, accuracy: 30)
        ],
        _zone(),
        _now,
      );
      expect(home.alert, MovementAlert.calm);
      expect(home.state, MovementState.still);
      expect(home.distanceTravelledMeters, 0);

      final old = const MovementAnalyzer().analyze([_point(10, 'inside', 90)], _zone(), _now);
      expect(old.stale, isTrue);
      expect(old.alert, MovementAlert.watch);
      expect(old.state, MovementState.unknown);
    });
  });
}

LocationReading _reading((double, double) p, DateTime at) =>
    LocationReading(latitude: p.$1, longitude: p.$2, accuracyMeters: 15, at: at);

/// A trail point [meters] north of home, [minutesAgo] before _now.
TrailPoint _point(double meters, String zoneStatus, int minutesAgo, {double accuracy = 15}) {
  final p = _north(meters);
  return TrailPoint(
    pointId: 'tp_${meters}_$minutesAgo',
    patientId: 'pat_1',
    latitude: p.$1,
    longitude: p.$2,
    accuracyMeters: accuracy,
    distanceMeters: meters,
    zoneStatus: zoneStatus,
    recordedAt: _now.subtract(Duration(minutes: minutesAgo)),
  );
}

class _Mem implements KeyValueSecureStore {
  final Map<String, String> _d = {};

  @override
  Future<void> delete(String key) async => _d.remove(key);

  @override
  Future<String?> read(String key) async => _d[key];

  @override
  Future<void> write(String key, String value) async => _d[key] = value;
}

class _Auth implements AuthService {
  _Auth(this.role);

  final UserRole role;

  @override
  Future<AuthSessionResult> signInWithEmailAndPassword({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async =>
      AuthSessionResult(
        user: AppUser(
          uid: role == UserRole.patient ? 'uid_patient' : 'uid_cg',
          email: email,
          displayName: role == UserRole.patient ? 'Ramesh' : 'Asha',
          role: role,
          linkedPatientId: role == UserRole.patient ? 'pat_1' : null,
          createdAt: _now,
          updatedAt: _now,
        ),
        patientProfile: role == UserRole.patient ? _patient() : null,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _SilentTts implements TtsService {
  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
