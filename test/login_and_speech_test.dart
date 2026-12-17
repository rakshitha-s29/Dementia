import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/authentication/services/auth_service.dart';
import 'package:dementia_care/features/authentication/services/memorable_credentials.dart';
import 'package:dementia_care/features/caregiver/data/patient_login_service.dart';
import 'package:dementia_care/features/caregiver/presentation/tabs/patient_login_card.dart';
import 'package:dementia_care/shared/models/models.dart';

void main() {
  group('memorable credentials', () {
    test('passcode is Word-Word-NN with two different words', () {
      final gen = MemorableCredentials(random: Random(7));
      for (var i = 0; i < 200; i++) {
        final parts = gen.passcode().split('-');
        expect(parts, hasLength(3));
        expect(MemorableCredentials.words, containsAll([parts[0], parts[1]]));
        expect(parts[0], isNot(parts[1]));
        expect(int.parse(parts[2]), inInclusiveRange(10, 99));
      }
    });

    test('email is short and built from the preferred name', () {
      final gen = MemorableCredentials(random: Random(1));
      expect(gen.email('Rammu'), matches(RegExp(r'^rammu\d{2}@smriticare\.local$')));
      expect(gen.email('Rammu', attempt: 2), matches(RegExp(r'^rammu\d{3}@smriticare\.local$')));
      expect(gen.email('  ಅಮ್ಮ '), matches(RegExp(r'^patient\d{2}@smriticare\.local$')));
      expect(gen.email('Venkataramanappa Gowda').split('@').first.length, lessThanOrEqualTo(14));
    });
  });

  group('speech language', () {
    test('app languages map to speech locales', () {
      expect(speechLocaleFor('kn'), 'kn-IN');
      expect(speechLocaleFor('en'), 'en-IN');
      expect(speechLocaleFor('hi'), 'hi-IN');
      expect(speechLocaleFor('pt_BR'), 'pt-BR');
      expect(speechLocaleFor('fr'), 'fr');
    });

    test('picks the exact voice, then the same language, else none', () {
      final voices = [
        {'name': 'English US', 'locale': 'en-US'},
        {'name': 'English India', 'locale': 'en_IN'},
        {'name': 'Hindi', 'locale': 'hi-IN'},
      ];
      expect(pickVoice(voices, 'en-IN')?['name'], 'English India');
      expect(pickVoice(voices, 'en-GB')?['name'], 'English US');
      expect(pickVoice(voices, 'kn-IN'), isNull);
    });
  });

  group('login details card', () {
    testWidgets('shows the email, hides the passcode until asked', (tester) async {
      final service = _FakeLogins()..stored = _login('Mango-River-42');
      await _pump(tester, service);

      expect(find.text('rammu42@smriticare.local'), findsOneWidget);
      expect(find.text('Mango-River-42'), findsNothing);
      await tester.tap(find.byTooltip('Show passcode'));
      await tester.pump();
      expect(find.text('Mango-River-42'), findsOneWidget);
    });

    testWidgets('a reset shows the new passcode and updates this paired device', (tester) async {
      final service = _FakeLogins()..stored = _login('Mango-River-42');
      final session = SessionController(pairingStore: PatientPairingStore(store: _MemStore()));
      await session.pairProvisionedPatientOnThisDevice(
        provisioned: PatientProvisioningResult(
          patientProfile: _patient,
          patientLoginEmail: 'rammu42@smriticare.local',
          assistedCredential: 'Mango-River-42',
        ),
      );
      await _pump(tester, service, session: session);

      await tester.tap(find.text('Reset Passcode'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Reset Passcode'));
      await tester.pumpAndSettle();

      expect(service.resetCalls, 1);
      expect(find.text('Tiger-Lotus-77'), findsWidgets);
      expect(session.pairedPatient?.assistedCredential, 'Tiger-Lotus-77');
    });

    testWidgets('a patient made before this update offers a reset', (tester) async {
      await _pump(tester, _FakeLogins());
      expect(find.textContaining('No login details were saved'), findsOneWidget);
      expect(find.text('Reset Passcode'), findsOneWidget);
    });
  });
}

final _patient = PatientProfile(
  patientId: 'pat_1',
  patientUid: 'uid_1',
  fullName: 'Ramesh S',
  preferredName: 'Rammu',
  primaryCaregiverUid: 'cg',
  caregiverUids: const ['cg'],
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

PatientLogin _login(String passcode) => PatientLogin(
      patientId: 'pat_1',
      email: 'rammu42@smriticare.local',
      passcode: passcode,
      updatedAt: DateTime(2026, 12, 17, 10),
    );

Future<void> _pump(WidgetTester tester, PatientLoginService service, {SessionController? session}) async {
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionController>.value(
        value: session ?? SessionController(pairingStore: PatientPairingStore(store: _MemStore())),
      ),
      Provider<PatientLoginService?>.value(value: service),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(highContrast: false),
      home: Scaffold(body: SingleChildScrollView(child: PatientLoginCard(patient: _patient))),
    ),
  ));
  await tester.pump();
}

class _FakeLogins implements PatientLoginService {
  PatientLogin? stored;
  int resetCalls = 0;
  final _changes = StreamController<PatientLogin?>.broadcast();

  @override
  Stream<PatientLogin?> watch(String patientId) async* {
    yield stored;
    yield* _changes.stream;
  }

  @override
  Future<void> save(PatientLogin login, {required String caregiverUid}) async => stored = login;

  @override
  Future<PatientLogin> resetPasscode(String patientId, {String? passcode}) async {
    resetCalls++;
    stored = _login(passcode ?? 'Tiger-Lotus-77');
    _changes.add(stored);
    return stored!;
  }
}

class _MemStore implements KeyValueSecureStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}
