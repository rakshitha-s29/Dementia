import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/app/app.dart';
import 'package:dementia_care/core/services/firebase_bootstrap.dart';
import 'package:dementia_care/features/safe_zone/data/background_checks.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.initialize();
  // Background safe-zone checks (Android only; no-op elsewhere).
  await WorkmanagerScheduler.initialize();
  runApp(const DementiaCareApp());
}
