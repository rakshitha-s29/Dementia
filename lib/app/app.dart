import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/app/router.dart';
import 'package:dementia_care/core/constants/app_constants.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/theme/app_theme.dart';

/// Root application widget holding global session, theme, and router state.
class DementiaCareApp extends StatefulWidget {
  const DementiaCareApp({super.key, this.sessionController});

  /// Optional controller injection to simplify unit and widget testing.
  final SessionController? sessionController;

  @override
  State<DementiaCareApp> createState() => _DementiaCareAppState();
}

class _DementiaCareAppState extends State<DementiaCareApp> {
  late final SessionController _sessionController;
  late final GoRouter _router;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.sessionController == null;
    _sessionController = widget.sessionController ?? SessionController();
    _router = AppRouter.create(_sessionController);
    if (_ownsController) {
      _sessionController.initialize();
    }
  }

  @override
  void dispose() {
    _router.dispose();
    if (_ownsController) {
      _sessionController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SessionController>.value(
      value: _sessionController,
      child: Consumer<SessionController>(
        builder: (context, session, _) {
          return MaterialApp.router(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.buildTheme(highContrast: session.highContrast),
            routerConfig: _router,
            locale: Locale(session.languageCode),
            supportedLocales: const [
              Locale('en'),
              Locale('kn'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: TextScaler.linear(session.textScale),
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
          );
        },
      ),
    );
  }
}
