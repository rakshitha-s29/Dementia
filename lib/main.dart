import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/app/app.dart';
import 'package:dementia_care/core/services/firebase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.initialize();
  runApp(const DementiaCareApp());
}
