import 'package:flutter_test/flutter_test.dart';
import 'package:dementia_care/app/app.dart';

void main() {
  testWidgets('Role entry shows all three roles and navigates to Patient home',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DementiaCareApp());
    await tester.pumpAndSettle();

    expect(find.text('Choose Your Role'), findsOneWidget);
    expect(find.text('Patient'), findsOneWidget);
    expect(find.text('Caregiver'), findsOneWidget);
    expect(find.text('Healthcare Professional'), findsOneWidget);

    await tester.tap(find.text('Patient'));
    await tester.pumpAndSettle();

    expect(find.text('My Home'), findsOneWidget);
    expect(find.text('Memory Lane'), findsOneWidget);
    expect(find.text('My People'), findsOneWidget);
    expect(find.text('My Journal'), findsOneWidget);
    expect(find.text('Cognitive Games'), findsOneWidget);
    expect(find.text('Daily Schedule'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Help & Emergency'), findsOneWidget);
  });

  testWidgets('Caregiver role navigates to Caregiver Hub shell',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DementiaCareApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Caregiver'));
    await tester.pumpAndSettle();

    expect(find.text('Caregiver Hub'), findsOneWidget);
    expect(find.text('Caregiver Overview'), findsOneWidget);

    await tester.tap(find.text('Safe Zone'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('phone-based geofence boundary'),
      findsOneWidget,
    );
  });

  testWidgets('Healthcare role navigates to Healthcare Portal shell',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DementiaCareApp());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Healthcare Professional'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Healthcare Professional'));
    await tester.pumpAndSettle();

    expect(find.text('Healthcare Portal'), findsOneWidget);
    expect(find.text('Assigned Patients'), findsOneWidget);
  });
}
