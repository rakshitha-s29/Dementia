import 'package:go_router/go_router.dart';
import 'package:dementia_care/features/health_data/data/health_background.dart';
import 'package:dementia_care/features/weekly_reports/data/weekly_report_repository.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/data/health_source.dart';
import 'package:dementia_care/features/health_data/data/health_sync.dart';
import 'package:dementia_care/features/assistant/data/assistant_service.dart';
import 'package:dementia_care/features/assistant/data/assistant_chat_store.dart';
import 'package:dementia_care/features/assistant/presentation/assistant_controller.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_device.dart';
import 'package:dementia_care/features/nfc_tags/data/nfc_repository.dart';
import 'package:dementia_care/features/profile/data/profile_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/app/router.dart';
import 'package:dementia_care/core/constants/app_constants.dart';
import 'package:dementia_care/features/ai_personalization/data/recommendation_service.dart';
import 'package:dementia_care/core/services/firebase_bootstrap.dart';
import 'package:dementia_care/core/services/patient_media_service.dart';
import 'package:dementia_care/core/services/push_notification_service.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/core/sync/local_outbox.dart';
import 'package:dementia_care/features/cognitive_games/find_difference/photo_puzzle.dart';
import 'package:dementia_care/core/sync/sync_service.dart';
import 'package:dementia_care/core/sync/sync_status_banner.dart';
import 'package:dementia_care/core/theme/app_theme.dart';
import 'package:dementia_care/l10n/app_localizations.dart';
import 'package:dementia_care/features/caregiver/data/caregiver_repository.dart';
import 'package:dementia_care/features/caregiver/data/patient_login_service.dart';
import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/healthcare/data/healthcare_repository.dart';
import 'package:dementia_care/features/safe_zone/data/background_checks.dart';
import 'package:dementia_care/features/safe_zone/data/location_source.dart';
import 'package:dementia_care/features/safe_zone/data/safe_zone_repository.dart';
import 'package:dementia_care/shared/repositories/patient_data_repository.dart';

/// Root application widget holding global session, theme, and router state.
class DementiaCareApp extends StatefulWidget {
  const DementiaCareApp({
    super.key,
    this.sessionController,
    this.ttsService,
    this.patientDataRepository,
    this.patientMediaService,
    this.gameRepository,
    this.caregiverRepository,
    this.pushNotificationService,
    this.healthcareRepository,
    this.recommendationService,
    this.safeZoneRepository,
    this.locationSource,
    this.backgroundScheduler,
    this.healthRepository,
    this.healthSource,
    this.weeklyReportRepository,
    this.assistantService,
    this.speechInput,
    this.assistantChatStore,
    this.profileRepository,
    this.nfcRepository,
    this.nfcDevice,
  });

  /// Optional controller injection to simplify unit and widget testing.
  final SessionController? sessionController;

  /// Optional TTS service injection to simplify testing without platform plugins.
  final TtsService? ttsService;

  /// Optional patient data repository injection for widget tests.
  final PatientDataRepository? patientDataRepository;

  /// Optional patient media upload service injection for widget tests.
  final PatientMediaService? patientMediaService;

  /// Optional cognitive game session repository injection for widget tests.
  final GameRepository? gameRepository;

  /// Optional caregiver hub repository injection for widget tests.
  final CaregiverRepository? caregiverRepository;

  /// Optional push registration injection (null disables it in tests).
  final PushNotificationService? pushNotificationService;

  /// Optional healthcare repository injection for widget tests.
  final HealthcareRepository? healthcareRepository;

  /// Optional AI recommendation service injection for widget tests.
  final RecommendationService? recommendationService;

  /// Optional safe-zone injections for widget tests.
  final SafeZoneRepository? safeZoneRepository;
  final LocationSource? locationSource;
  final BackgroundCheckScheduler? backgroundScheduler;

  /// Optional sleep-and-activity injections for widget tests.
  final HealthRepository? healthRepository;
  final HealthSource? healthSource;

  /// Optional weekly-report store for widget tests.
  final WeeklyReportRepository? weeklyReportRepository;

  /// Optional assistant injections for widget tests.
  final AssistantService? assistantService;
  final SpeechInput? speechInput;
  final AssistantChatStore? assistantChatStore;

  /// Optional profile and NFC injections for widget tests.
  final ProfileRepository? profileRepository;
  final NfcRepository? nfcRepository;
  final NfcDevice? nfcDevice;

  @override
  State<DementiaCareApp> createState() => _DementiaCareAppState();
}

class _DementiaCareAppState extends State<DementiaCareApp> {
  /// The dark setting the tree was last built with.
  bool? _shownDark;

  /// Screens read [AppColors] directly, and widgets that don't look up the
  /// theme won't rebuild on their own when dark mode flips: rebuild them all
  /// (state is kept, as with hot reload).
  void _repaintAll() {
    void visit(Element element) {
      element.markNeedsBuild();
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  }

  late final SessionController _sessionController;
  late final TtsService _ttsService;
  late final PatientLoginService? _patientLoginService;
  late final PatientDataRepository? _patientDataRepository;
  late final PatientMediaService? _patientMediaService;
  late final GameRepository? _gameRepository;
  final PuzzlePackLoader _puzzlePack = AssetPuzzlePackLoader();
  late final CaregiverRepository? _caregiverRepository;
  late final PushNotificationService? _pushNotificationService;
  late final HealthcareRepository? _healthcareRepository;
  late final RecommendationService? _recommendationService;
  late final SafeZoneRepository? _safeZoneRepository;
  late final HealthRepository? _healthRepository;
  late final WeeklyReportRepository? _weeklyReports =
      widget.weeklyReportRepository ?? (FirebaseBootstrap.isInitialized ? FirestoreWeeklyReportRepository() : null);
  late final HealthSync _healthSync;
  late final AssistantService _assistant = FirebaseAssistantService();
  late final AssistantChatStore _assistantChats = FirestoreAssistantChatStore();
  final _assistantSessions = AssistantSessions();
  late final ProfileRepository _profiles = FirestoreProfileRepository();
  late final NfcRepository _nfcTags = FirestoreNfcRepository();
  final NfcDevice _nfcDevice = PhoneNfcDevice();
  SyncService? _syncService;
  late final GoRouter _router;
  late final bool _ownsController;
  late final bool _ownsTts;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.sessionController == null;
    _ownsTts = widget.ttsService == null;
    _sessionController = widget.sessionController ?? SessionController();
    _ttsService = widget.ttsService ??
        FlutterTtsService(cloud: FirebaseBootstrap.isInitialized ? FirebaseCloudSpeech() : null);
    _patientDataRepository =
        widget.patientDataRepository ?? (FirebaseBootstrap.isInitialized ? FirestorePatientDataRepository() : null);
    _patientMediaService =
        widget.patientMediaService ?? (FirebaseBootstrap.isInitialized ? FirebasePatientMediaService() : null);
    _gameRepository = widget.gameRepository ?? (FirebaseBootstrap.isInitialized ? FirestoreGameRepository() : null);
    _caregiverRepository =
        widget.caregiverRepository ?? (FirebaseBootstrap.isInitialized ? FirestoreCaregiverRepository() : null);
    _patientLoginService = FirebaseBootstrap.isInitialized ? FirebasePatientLoginService() : null;
    _pushNotificationService =
        widget.pushNotificationService ?? (FirebaseBootstrap.isInitialized ? FirebasePushNotificationService() : null);
    _healthcareRepository =
        widget.healthcareRepository ?? (FirebaseBootstrap.isInitialized ? FirestoreHealthcareRepository() : null);
    _recommendationService = widget.recommendationService ?? _buildRecommendationService();
    _safeZoneRepository =
        widget.safeZoneRepository ?? (FirebaseBootstrap.isInitialized ? FirestoreSafeZoneRepository() : null);
    _healthRepository =
        widget.healthRepository ?? (FirebaseBootstrap.isInitialized ? FirestoreHealthRepository() : null);
    _healthSync = HealthSync(
      source: widget.healthSource ?? HealthConnectSource(),
      repository: _healthRepository,
      store: _sessionController.pairingStore,
      // Tests inject a fake source and never schedule real background work.
      background: widget.healthSource == null ? const WorkmanagerHealthScheduler() : null,
    );
    if (FirebaseBootstrap.isInitialized) {
      // Firestore caches data and queues document writes itself; the outbox
      // (Drift/SQLite on phones) holds file uploads made while offline.
      _syncService = SyncService(
        outbox: createLocalOutbox(),
        media: _patientMediaService,
        journal: _patientDataRepository,
      )..start();
    }
    _router = AppRouter.create(_sessionController);
    if (_ownsController) {
      _sessionController.initialize();
    }
  }

  /// Gemini when Firebase AI Logic is available; local rules otherwise.
  static RecommendationService? _buildRecommendationService() {
    if (!FirebaseBootstrap.isInitialized) return null;
    RecommendationModel? model;
    try {
      model = GeminiRecommendationModel();
    } catch (error) {
      debugPrint('Gemini not available, using local recommendations: $error');
    }
    return RecommendationService(store: FirestoreRecommendationStore(), model: model);
  }

  @override
  void dispose() {
    _router.dispose();
    if (_ownsController) {
      _sessionController.dispose();
    }
    if (_ownsTts) {
      _ttsService.dispose();
    }
    _syncService?.dispose();
    _healthSync.dispose();
    _assistantSessions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionController>.value(
          value: _sessionController,
        ),
        Provider<TtsService>.value(value: _ttsService),
        Provider<PatientDataRepository?>.value(value: _patientDataRepository),
        Provider<PatientMediaService?>.value(value: _patientMediaService),
        Provider<GameRepository?>.value(value: _gameRepository),
        Provider<PuzzlePackLoader?>.value(value: _puzzlePack),
        Provider<CaregiverRepository?>.value(value: _caregiverRepository),
        Provider<PatientLoginService?>.value(value: _patientLoginService),
        Provider<PushNotificationService?>.value(value: _pushNotificationService),
        Provider<HealthcareRepository?>.value(value: _healthcareRepository),
        Provider<RecommendationService?>.value(value: _recommendationService),
        Provider<SafeZoneRepository?>.value(value: _safeZoneRepository),
        Provider<HealthRepository?>.value(value: _healthRepository),
        Provider<WeeklyReportRepository?>.value(value: _weeklyReports),
        Provider<AssistantService?>.value(value: widget.assistantService ?? (FirebaseBootstrap.isInitialized ? _assistant : null)),
        Provider<SpeechInput?>.value(value: widget.speechInput),
        Provider<AssistantChatStore?>.value(
          value: widget.assistantChatStore ?? (FirebaseBootstrap.isInitialized ? _assistantChats : null),
        ),
        Provider<AssistantSessions>.value(value: _assistantSessions),
        Provider<ProfileRepository?>.value(
          value: widget.profileRepository ?? (FirebaseBootstrap.isInitialized ? _profiles : null),
        ),
        Provider<NfcRepository?>.value(value: widget.nfcRepository ?? (FirebaseBootstrap.isInitialized ? _nfcTags : null)),
        Provider<NfcDevice?>.value(value: widget.nfcDevice ?? _nfcDevice),
        ChangeNotifierProvider<HealthSync?>.value(value: _healthSync),
        ChangeNotifierProvider<SyncService?>.value(value: _syncService),
        Provider<LocationSource>.value(value: widget.locationSource ?? const GeolocatorLocationSource()),
        Provider<BackgroundCheckScheduler>.value(value: widget.backgroundScheduler ?? const WorkmanagerScheduler()),
      ],
      child: Consumer<SessionController>(
        builder: (context, session, _) {
          if (_shownDark != null && _shownDark != session.darkMode) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _repaintAll());
          }
          _shownDark = session.darkMode;
          return MaterialApp.router(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.buildTheme(highContrast: session.highContrast, dark: session.darkMode),
            routerConfig: _router,
            locale: Locale(session.languageCode),
            // English + Kannada (lib/l10n/*.arb); Material/Cupertino text follows.
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) {
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: TextScaler.linear(session.textScale),
                ),
                child: SyncStatusScope(child: child ?? const SizedBox.shrink()),
              );
            },
          );
        },
      ),
    );
  }
}
