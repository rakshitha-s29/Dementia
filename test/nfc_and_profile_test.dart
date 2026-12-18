import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_repository.dart';
import 'package:dementia_care/features/nfc_tags/domain/nfc_tag.dart';
import 'package:dementia_care/features/nfc_tags/presentation/nfc_tag_screen.dart';
import 'package:dementia_care/features/profile/data/profile_repository.dart';
import 'package:dementia_care/features/profile/domain/about_me.dart';
import 'package:dementia_care/features/profile/presentation/about_me_card.dart';
import 'package:dementia_care/l10n/app_localizations.dart';
import 'package:dementia_care/shared/models/models.dart';

final _now = DateTime(2026, 12, 19, 9, 0);

NfcTagConfig _tag(NfcCategory c, {String id = 'tag1', String message = '', int gap = 4}) => NfcTagConfig(
      tagId: id,
      patientId: 'pat_1',
      category: c,
      label: 'Pill box',
      createdByUid: 'cg',
      updatedAt: _now,
      message: message,
      medicineName: 'Donepezil',
      dose: '1 tablet',
      minGapHours: gap,
    );

final _patient = PatientProfile(
  patientId: 'pat_1',
  patientUid: 'uid_p',
  fullName: 'Ramesh Kumar',
  preferredName: 'Ramesh',
  primaryCaregiverUid: 'cg',
  caregiverUids: const ['cg'],
  emergencyContactName: 'Asha',
  emergencyContactPhone: '9876543210',
  gender: 'male',
  aboutMe: const {'music': 'Old Kannada film songs', 'calms': 'A cup of coffee and a walk'},
  createdAt: _now,
  updatedAt: _now,
);

void main() {
  group('what goes on a tag', () {
    test('a medicine tag holds only the link and the app record', () {
      final records = tagRecords(_tag(NfcCategory.medicine));
      expect(records, hasLength(2));
      expect(utf8.decode(records.first.payload.sublist(1)), 'cogne://tag/tag1');
      expect(utf8.decode(records.last.type), 'android.com:pkg');
      expect(tagIdFromRecords(records), 'tag1');
      expect(tagBytes(records), lessThan(144), reason: 'fits the smallest common tag (NTAG213)');
    });

    test('an emergency tag starts with plain text any phone can read, and no app record', () {
      final text = emergencyTagText(
        name: 'Ramesh Kumar',
        contactName: 'Asha',
        contactPhone: '9876543210',
        notes: 'Diabetic',
      );
      expect(text, contains('may be confused'));
      expect(text, contains('Please call: Asha 9876543210'));
      final records = tagRecords(_tag(NfcCategory.emergency), emergencyText: text);
      expect(records.first.type.single, 0x54, reason: 'text record first');
      expect(records.any((r) => r.tnf == 4), isFalse);
      expect(tagIdFromRecords(records), 'tag1');
    });

    test('only cogne links are accepted', () {
      expect(tagIdFromUri('cogne://tag/abc_123'), 'abc_123');
      expect(tagIdFromUri('https://example.com/tag/abc'), isNull);
      expect(tagIdFromUri('cogne://tag/../../x'), isNull);
    });

    test('a dose inside the gap is found; older ones are not', () {
      final tag = _tag(NfcCategory.medicine, gap: 4);
      NfcScan scan(Duration ago, String action) => NfcScan(
            scanId: '$ago',
            patientId: 'pat_1',
            tagId: 'tag1',
            category: NfcCategory.medicine,
            label: 'Pill box',
            scannedAt: _now.subtract(ago),
            action: action,
          );
      expect(recentDose([scan(const Duration(hours: 2), 'taken')], tag, _now), isNotNull);
      expect(recentDose([scan(const Duration(hours: 5), 'taken')], tag, _now), isNull);
      expect(recentDose([scan(const Duration(hours: 1), 'skipped')], tag, _now), isNull);
    });
  });

  group('about me', () {
    test('keeps known topics, trims, drops empty answers', () {
      expect(cleanAboutMe({'music': '  Old songs ', 'food': '', 'unknown': 'x'}), {'music': 'Old songs'});
      final round = PatientProfile.fromMap(_patient.toMap(), id: 'pat_1');
      expect(round.gender, 'male');
      expect(round.aboutMe['music'], 'Old Kannada film songs');
    });

    testWidgets('the card shows answers, and editing saves gender and answers', (tester) async {
      final saved = <(String?, Map<String, String>)>[];
      await _pump(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: AboutMeCard(patient: _patient, onSave: (g, a) async => saved.add((g, a))),
          ),
        ),
      );
      expect(find.text('Gender: Male'), findsOneWidget);
      expect(find.text('Old Kannada film songs'), findsOneWidget);
      expect(find.text('A cup of coffee and a walk'), findsOneWidget);

      await tester.tap(find.text('Edit About Me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prefer not to say'));
      await tester.enterText(find.widgetWithText(TextField, 'Where I grew up'), 'Mysuru');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved.single.$1, 'notSaid');
      expect(saved.single.$2['hometown'], 'Mysuru');
      expect(saved.single.$2['music'], 'Old Kannada film songs');
    });
  });

  group('tapping a tag', () {
    testWidgets('medicine: "I Took It" is logged; a second tap soon after warns instead', (tester) async {
      final repo = _FakeNfc()..tags['tag1'] = _tag(NfcCategory.medicine, message: 'After breakfast');
      await _pump(tester, NfcTagScreen(tagId: 'tag1', clock: () => _now), nfc: repo);
      expect(find.text('Time for Donepezil'), findsOneWidget);
      expect(find.text('After breakfast'), findsOneWidget);
      await tester.tap(find.text('I Took It'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repo.scans.single.action, 'taken');

      await _pump(tester, NfcTagScreen(tagId: 'tag1', clock: () => _now.add(const Duration(hours: 1))), nfc: repo);
      expect(find.textContaining('You already took this at'), findsOneWidget);
      expect(find.text('I Took It'), findsNothing);
    });

    testWidgets('text: the note is shown and read aloud; emergency shows call buttons', (tester) async {
      final tts = _FakeTts();
      final repo = _FakeNfc()
        ..tags['note'] = _tag(NfcCategory.text, id: 'note', message: 'Lunch is in the fridge.')
        ..tags['sos'] = _tag(NfcCategory.emergency, id: 'sos', message: 'Diabetic');
      await _pump(tester, NfcTagScreen(tagId: 'note', clock: () => _now), nfc: repo, tts: tts);
      expect(find.text('Lunch is in the fridge.'), findsOneWidget);
      expect(tts.spoken, ['Lunch is in the fridge.']);
      expect(repo.scans.single.action, 'opened');

      await _pump(tester, NfcTagScreen(tagId: 'sos', clock: () => _now), nfc: repo, tts: tts);
      expect(find.text('Ramesh Kumar'), findsOneWidget);
      expect(find.text('Call Asha'), findsOneWidget);
      expect(find.text('Call 112'), findsOneWidget);
    });

    testWidgets('an unknown tag says so kindly', (tester) async {
      await _pump(tester, NfcTagScreen(tagId: 'nope', clock: () => _now), nfc: _FakeNfc());
      expect(find.textContaining("isn't set up yet"), findsOneWidget);
    });
  });
}

Future<void> _pump(WidgetTester tester, Widget home, {NfcRepository? nfc, TtsService? tts}) async {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    key: UniqueKey(),
    providers: [
      ChangeNotifierProvider<SessionController>.value(
        value: SessionController(pairingStore: PatientPairingStore(store: _MemStore())),
      ),
      Provider<NfcRepository?>.value(value: nfc),
      Provider<ProfileRepository?>.value(value: _FakeProfiles()),
      Provider<TtsService?>.value(value: tts ?? _FakeTts()),
    ],
    child: MaterialApp(
      theme: AppTheme.buildTheme(highContrast: false),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

class _FakeNfc implements NfcRepository {
  final tags = <String, NfcTagConfig>{};
  final scans = <NfcScan>[];
  var _n = 0;

  @override
  Stream<List<NfcTagConfig>> watchTags(String patientId) => Stream.value(tags.values.toList());

  @override
  Future<NfcTagConfig?> getTag(String tagId) async => tags[tagId];

  @override
  Future<void> saveTag(NfcTagConfig tag) async => tags[tag.tagId] = tag;

  @override
  Future<void> deleteTag(String tagId) async => tags.remove(tagId);

  @override
  String newTagId() => 'tag_${_n++}';

  @override
  Stream<List<NfcScan>> watchScans(String patientId, DateTime since) => Stream.value(scans);

  @override
  Future<List<NfcScan>> scansOf(String patientId, String tagId, DateTime since) async =>
      scans.where((s) => s.tagId == tagId && !s.scannedAt.isBefore(since)).toList();

  @override
  Future<void> logScan(NfcScan scan) async => scans.add(scan);

  @override
  String newScanId() => 'scan_${_n++}';
}

class _FakeProfiles implements ProfileRepository {
  @override
  Stream<PatientProfile?> watchPatient(String patientId) => Stream.value(_patient);

  @override
  Future<void> saveAboutMe(String patientId, {String? gender, required Map<String, String> aboutMe}) async {}
}

class _FakeTts implements TtsService {
  final spoken = <String>[];

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async => spoken.add(text);

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _MemStore implements KeyValueSecureStore {
  final _data = <String, String>{};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);
}
