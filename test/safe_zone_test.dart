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
}) =>
    PatientLocationStatus(
      patientId: 'pat_1',
      consentGiven: consent,
      sharingEnabled: sharing,
      permission: permission,
      zoneStatus: zoneStatus,
      checkedAt: checkedAt,
      distanceMeters: distance,
      latitude: checkedAt == null ? null : _home.$1,
      longitude: checkedAt == null ? null : _home.$2,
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
  Future<LocationReading?> current() async => fix;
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
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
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
        SafeZoneTab(patient: _patient(), clock: () => _now),
        repo: repo,
        location: _FakeLocation(fix: _at(_home)),
        role: UserRole.caregiver,
      );
      expect(find.text('Set Up a Safe Zone'), findsOneWidget);
      await tester.tap(find.text('Use My Current Location'));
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
          openUrl: (u) async {
            opened.add(u);
            return true;
          },
        ),
        repo: repo,
        role: UserRole.caregiver,
      );

      expect(find.text('OUTSIDE the safe zone'), findsOneWidget);
      expect(find.textContaining('820 m from Home'), findsOneWidget);
      expect(find.textContaining('No recent check'), findsOneWidget);

      await tester.tap(find.text('Open Last Location in Maps'));
      expect(opened.single.toString(), contains('google.com/maps/search/?api=1&query=12.971600,77.594600'));

      await tester.scrollUntilVisible(find.text('Left the safe zone'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Left the safe zone'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Do not rely on it in an emergency'),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.scrollUntilVisible(find.text('Monitoring'), -300, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Monitoring'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monitoring'));
      await tester.pumpAndSettle();
      expect(repo.savedZones.last.isEnabled, isFalse);
    });
  });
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
