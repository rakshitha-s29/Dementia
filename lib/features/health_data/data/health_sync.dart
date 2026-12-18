import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/core/services/patient_pairing_store.dart';
import 'package:dementia_care/features/health_data/data/health_background.dart';
import 'package:dementia_care/features/health_data/data/health_repository.dart';
import 'package:dementia_care/features/health_data/data/health_source.dart';
import 'package:dementia_care/features/health_data/domain/daily_health.dart';

/// On the patient's phone: connects to Health Connect, then copies the last
/// week of sleep and activity to Firestore when the app is opened.
class HealthSync extends ChangeNotifier {
  HealthSync({
    required HealthSource source,
    required HealthRepository? repository,
    required PatientPairingStore store,
    DateTime Function()? clock,
    HealthSummarizer summarizer = const HealthSummarizer(),
    HealthBackgroundScheduler? background,
  })  : _source = source,
        _repo = repository,
        _store = store,
        _clock = clock ?? DateTime.now,
        _summarizer = summarizer,
        _background = background;

  final HealthSource _source;
  final HealthRepository? _repo;
  final PatientPairingStore _store;
  final DateTime Function() _clock;
  final HealthSummarizer _summarizer;

  /// Hourly updates while the app is closed; null in tests and the
  /// background task itself.
  final HealthBackgroundScheduler? _background;

  /// Days copied on each sync (today and the six before).
  static const days = 7;

  /// The app re-syncs when opened if the last sync is older than this.
  static const autoSyncEvery = Duration(minutes: 30);

  HealthStoreStatus? _status;
  bool _sharing = false;
  bool _busy = false;
  DateTime? _lastSync;
  String? _error;
  List<DailyHealth> _latest = const [];
  bool _loaded = false;

  HealthStoreStatus? get status => _status;
  bool get sharing => _sharing;
  bool get busy => _busy;
  DateTime? get lastSync => _lastSync;
  String? get error => _error;

  /// Today's and last night's figures from the last sync.
  DailyHealth? get today => _latest.isEmpty ? null : _latest.last;
  DailyHealth? get lastNight {
    for (final d in _latest.reversed) {
      if (d.hasSleep) return d;
    }
    return null;
  }

  /// Reads the phone's status and the saved choice. Safe to call often.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    _status = await _source.status();
    try {
      _sharing =
          await _store.readHealthSharing() && _status == HealthStoreStatus.available && await _source.hasAccess();
    } catch (error) {
      debugPrint('Health sharing state unavailable: $error');
    }
    // Phones that connected before background updates existed get them now.
    if (_sharing) await _background?.enable();
    // Phones that connected before heart rate, oxygen and the rest were added
    // are offered them once.
    try {
      _offerMore = _sharing && !await _store.readMoreReadingsOffered() && !await _source.hasAllAccess();
    } catch (error) {
      debugPrint('Health permission check unavailable: $error');
    }
    notifyListeners();
  }

  bool _offerMore = false;

  /// Show the one-time "allow more readings" offer.
  bool get offerMoreReadings => _offerMore;

  /// Asks Health Connect again (it shows only what isn't allowed yet), then
  /// syncs. The offer isn't shown again, whatever the answer.
  Future<void> allowMoreReadings(String patientId) async {
    _offerMore = false;
    _busy = true;
    notifyListeners();
    try {
      await _store.saveMoreReadingsOffered();
      await _source.requestAccess();
    } catch (error) {
      debugPrint('Asking for more readings failed: $error');
    } finally {
      _busy = false;
      notifyListeners();
    }
    await syncNow(patientId);
  }

  Future<void> dismissMoreReadings() async {
    _offerMore = false;
    notifyListeners();
    await _store.saveMoreReadingsOffered();
  }

  Future<void> install() async {
    await _source.install();
    _loaded = false; // re-check when they come back
  }

  /// Asks Health Connect for access, then syncs. Returns false if refused.
  Future<bool> connect(String patientId) async {
    _error = null;
    _busy = true;
    notifyListeners();
    try {
      final ok = await _source.requestAccess() && await _source.hasAccess();
      if (!ok) {
        _error = 'notAllowed';
        return false;
      }
      _sharing = true;
      _offerMore = false;
      await _store.saveHealthSharing(true);
      await _store.saveMoreReadingsOffered(); // a fresh connect asks for everything
      await _background?.enable();
    } finally {
      _busy = false;
      notifyListeners();
    }
    await syncNow(patientId);
    return true;
  }

  Future<void> stop() async {
    _sharing = false;
    await _store.saveHealthSharing(false);
    await _background?.disable();
    notifyListeners();
  }

  /// Syncs if sharing is on and the last sync is old enough.
  Future<void> maybeSync(String patientId) async {
    await load();
    if (!_sharing || _busy) return;
    final last = _lastSync;
    if (last != null && _clock().difference(last) < autoSyncEvery) return;
    await syncNow(patientId);
  }

  Future<void> syncNow(String patientId) async {
    final repo = _repo;
    if (repo == null || !_sharing || _busy) return;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final now = _clock();
      final from = startOfDay(now).subtract(const Duration(days: days - 1));
      // Sleep that ended this morning started last evening: read a bit earlier.
      final samples = await _source.read(from.subtract(const Duration(hours: 12)), now);
      final steps = await _source.stepsByDay(from, now);
      final summary = _summarizer.summarize(
        patientId: patientId,
        samples: samples,
        stepsByDay: steps,
        from: from,
        to: now,
        now: now,
      );
      final toSave = summary.where((d) => !d.isEmpty).toList();
      if (toSave.isNotEmpty) await repo.saveDays(toSave);
      _latest = summary;
      _lastSync = now;
    } catch (error) {
      debugPrint('Health sync failed: $error');
      _error = 'syncFailed';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
