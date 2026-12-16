import 'package:dementia_care/features/cognitive_games/data/game_repository.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Aggregated, non-identifying activity statistics for one game.
class GameSignals {
  const GameSignals({
    required this.gameId,
    required this.sessionsLast14Days,
    required this.recentAccuracy,
    required this.accuracyTrend,
    required this.recentAvgSeconds,
    required this.lastDifficulty,
    required this.hoursSinceLastPlayed,
    required this.recentStoppedEarly,
    required this.enjoyedCount,
    required this.frustratedCount,
    required this.tiredCount,
  });

  final String gameId;
  final int sessionsLast14Days;

  /// Mean accuracy (0–1) of the last 3 completed sessions, or null if none.
  final double? recentAccuracy;

  /// Last-3 mean minus the 3 before it (positive = improving), or null.
  final double? accuracyTrend;
  final int? recentAvgSeconds;
  final DifficultyLevel? lastDifficulty;

  /// Null when never played.
  final int? hoursSinceLastPlayed;
  final int recentStoppedEarly;

  /// Caregiver feedback mood-tag counts (tags only, never comment text).
  final int enjoyedCount;
  final int frustratedCount;
  final int tiredCount;

  Map<String, Object?> toJson() => {
        'gameId': gameId,
        'sessionsLast14Days': sessionsLast14Days,
        'recentAccuracy': recentAccuracy == null ? null : _round(recentAccuracy!),
        'accuracyTrend': accuracyTrend == null ? null : _round(accuracyTrend!),
        'recentAvgSeconds': recentAvgSeconds,
        'lastDifficulty': lastDifficulty?.name,
        'hoursSinceLastPlayed': hoursSinceLastPlayed,
        'recentStoppedEarly': recentStoppedEarly,
        'caregiverMoods': {'enjoyed': enjoyedCount, 'frustrated': frustratedCount, 'tired': tiredCount},
      };
}

double _round(double v) => (v * 100).round() / 100;

/// The ONLY patient information that may be sent to Gemini.
///
/// Privacy guard: built exclusively from game-session numbers, caregiver
/// feedback *mood tags*, the assigned game ids, the daily limit, and the
/// clinician's difficulty cap (as a level name). It never contains names,
/// patient/user ids, photos, journal text, audio, reports, location,
/// diagnoses, severity categories, or caregiver comment text. Everything
/// clinical is applied locally (as the cap) before anything leaves the phone.
class ActivitySignals {
  const ActivitySignals({
    required this.allowedGameIds,
    required this.allowedDifficulties,
    required this.dailyLimit,
    required this.sessionsToday,
    required this.tiredInLast2Hours,
    required this.stoppedEarlyInLast3,
    required this.games,
    this.replyLanguage = 'en',
  });

  /// Language for the suggestion text: en | kn. A setting, not personal data.
  final String replyLanguage;

  final List<String> allowedGameIds;
  final List<DifficultyLevel> allowedDifficulties;
  final int dailyLimit;
  final int sessionsToday;
  final bool tiredInLast2Hours;
  final int stoppedEarlyInLast3;
  final List<GameSignals> games;

  DifficultyLevel get maxDifficulty => allowedDifficulties.last;
  bool get dailyLimitReached => sessionsToday >= dailyLimit;

  GameSignals? forGame(String id) => games.where((g) => g.gameId == id).firstOrNull;

  Map<String, Object?> toJson() => {
        'replyLanguage': replyLanguage,
        'allowedGameIds': allowedGameIds,
        'allowedDifficulties': [for (final d in allowedDifficulties) d.name],
        'dailyLimit': dailyLimit,
        'sessionsToday': sessionsToday,
        'tiredInLast2Hours': tiredInLast2Hours,
        'stoppedEarlyInLast3Sessions': stoppedEarlyInLast3,
        'games': [for (final g in games) g.toJson()],
      };

  /// Builds signals from raw records. [feedback] may be empty (patients
  /// cannot read caregiver feedback, so on their phone it is omitted).
  factory ActivitySignals.from({
    required PatientProfile patient,
    required List<GameSession> sessions,
    required List<CaregiverFeedback> feedback,
    required DateTime now,
    String replyLanguage = 'en',
  }) {
    final allowedGames = [
      for (final id in GameIds.all)
        if (patient.preferredActivities.isEmpty || patient.preferredActivities.contains(id)) id,
    ];
    final allowedLevels = DifficultyLabels.allowedUpTo(patient.maxAllowedDifficulty);
    final newestFirst = [...sessions]..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    final last3 = newestFirst.take(3).toList();

    GameSignals forGame(String id) {
      final mine = newestFirst.where((s) => s.gameId == id).toList();
      final recent14 = mine.where((s) => now.difference(s.completedAt).inDays < 14).toList();
      final completed = mine.where((s) => !s.stoppedEarly).toList();
      double? mean(Iterable<GameSession> xs) =>
          xs.isEmpty ? null : xs.map((s) => s.accuracy).reduce((a, b) => a + b) / xs.length;
      final a1 = mean(completed.take(3));
      final a0 = mean(completed.skip(3).take(3));
      final moods = feedback.where((f) => f.gameId == id).map((f) => f.moodTag);
      return GameSignals(
        gameId: id,
        sessionsLast14Days: recent14.length,
        recentAccuracy: a1,
        accuracyTrend: a1 != null && a0 != null ? a1 - a0 : null,
        recentAvgSeconds: completed.isEmpty
            ? null
            : (completed.take(3).map((s) => s.completionTimeSeconds).reduce((a, b) => a + b) / completed.take(3).length)
                .round(),
        lastDifficulty: mine.isEmpty ? null : mine.first.difficulty,
        hoursSinceLastPlayed: mine.isEmpty ? null : now.difference(mine.first.completedAt).inHours,
        recentStoppedEarly: mine.take(3).where((s) => s.stoppedEarly).length,
        enjoyedCount: moods.where((m) => m == 'enjoyed').length,
        frustratedCount: moods.where((m) => m == 'frustrated').length,
        tiredCount: moods.where((m) => m == 'tired').length,
      );
    }

    return ActivitySignals(
      allowedGameIds: allowedGames,
      allowedDifficulties: allowedLevels,
      dailyLimit: patient.dailyActivityLimit,
      sessionsToday: sessionsPlayedOn(sessions, now),
      tiredInLast2Hours:
          newestFirst.any((s) => s.tirednessReported && now.difference(s.completedAt) < const Duration(hours: 2)),
      stoppedEarlyInLast3: last3.where((s) => s.stoppedEarly).length,
      games: [for (final id in allowedGames) forGame(id)],
      replyLanguage: replyLanguage == 'kn' ? 'kn' : 'en',
    );
  }
}
