import 'dart:convert';

import 'package:dementia_care/features/ai_personalization/domain/activity_signals.dart';
import 'package:dementia_care/features/cognitive_games/domain/game_catalog.dart';
import 'package:dementia_care/shared/models/models.dart';

enum RecommendationSource { gemini, localFallback }

/// A validated activity suggestion, safe to show and to act on.
class Recommendation {
  const Recommendation({
    required this.gameId,
    required this.difficulty,
    required this.reason,
    required this.recommendBreak,
    required this.source,
    this.alternativeGameId,
  });

  final String gameId;
  final DifficultyLevel difficulty;
  final String reason;
  final String? alternativeGameId;
  final bool recommendBreak;
  final RecommendationSource source;

  AiRecommendation toRecord({required String id, required String patientId, required DateTime now}) => AiRecommendation(
        recommendationId: id,
        patientId: patientId,
        recommendedActivityId: gameId,
        recommendedDifficulty: difficulty,
        reason: reason,
        alternativeActivityId: alternativeGameId,
        recommendBreak: recommendBreak,
        source: source == RecommendationSource.gemini ? 'gemini' : 'local_fallback',
        createdAt: now,
      );
}

/// Suggestion sentences for the built-in rules, in the patient's language.
/// (Kept here rather than in the ARB files because the service runs without a
/// widget context; Kannada needs a native-speaker review like the ARB text.)
class ReasonTexts {
  const ReasonTexts._(this.code);

  factory ReasonTexts.forLanguage(String code) => ReasonTexts._(code == 'kn' ? 'kn' : 'en');

  final String code;
  bool get _kn => code == 'kn';

  String title(String id) => _kn
      ? switch (id) {
          GameIds.matchingCards => 'ಜೋಡಿ ಕಾರ್ಡ್‌ಗಳು',
          GameIds.findDifference => 'ವ್ಯತ್ಯಾಸ ಹುಡುಕಿ',
          GameIds.sequenceGame => 'ಕ್ರಮ ಮತ್ತು ನೆನಪು',
          _ => id,
        }
      : GameCatalog.byId(id)?.title ?? id;

  String level(DifficultyLevel l) => _kn
      ? switch (l) {
          DifficultyLevel.beginner => 'ಸುಲಭ',
          DifficultyLevel.intermediate => 'ಮಧ್ಯಮ',
          DifficultyLevel.advanced => 'ಸ್ವಲ್ಪ ಕಷ್ಟ',
        }
      : l.label;

  String dailyLimit() => _kn
      ? 'ಇಂದಿನ ಎಲ್ಲಾ ಆಟಗಳನ್ನು ಆಡಿದ್ದೀರಿ. ಈಗ ವಿಶ್ರಾಂತಿ ಸಮಯ.'
      : 'You have played all of today\'s games. Time to rest.';
  String tired() => _kn
      ? 'ನಿಮಗೆ ಸ್ವಲ್ಪ ಆಯಾಸವಾಗಿರುವಂತಿದೆ. ಸ್ವಲ್ಪ ವಿಶ್ರಾಂತಿ ಒಳ್ಳೆಯದು. ನಂತರ ಸುಲಭದ ಆಟ ಆಡಿ.'
      : 'You seem a little tired. A short rest would be nice. Later, try an easy game.';
  String firstTry(String id) =>
      _kn ? '${title(id)} ಆಡೋಣ. ಇದು ಆನಂದಿಸಲು ಸರಳವಾದ ಆಟ.' : 'Let\'s try ${title(id)}. It is a gentle game to enjoy.';
  String stepUp(String id, DifficultyLevel l) => _kn
      ? '${title(id)} ನಲ್ಲಿ ನೀವು ತುಂಬಾ ಚೆನ್ನಾಗಿ ಆಡುತ್ತಿದ್ದೀರಿ. ${level(l)} ಪ್ರಯತ್ನಿಸೋಣ.'
      : 'You have been doing very well at ${title(id)}. Let\'s try ${level(l)}.';
  String stepDown(String id, DifficultyLevel l) => _kn
      ? '${title(id)} ಅನ್ನು ${level(l)} ಮಟ್ಟದಲ್ಲಿ ಒಟ್ಟಿಗೆ ಆನಂದಿಸೋಣ.'
      : 'Let\'s play ${title(id)} at ${level(l)} and enjoy it together.';
  String same(String id) => _kn
      ? '${title(id)} ನಲ್ಲಿ ನೀವು ಚೆನ್ನಾಗಿ ಆಡುತ್ತಿದ್ದೀರಿ. ಮತ್ತೆ ಆಡೋಣ.'
      : 'You are doing nicely at ${title(id)}. Let\'s play it again.';
}

DifficultyLevel _clamp(DifficultyLevel level, ActivitySignals s) =>
    level.index > s.maxDifficulty.index ? s.maxDifficulty : level;

DifficultyLevel? _step(DifficultyLevel level, int delta) {
  final i = level.index + delta;
  return i < 0 || i >= DifficultyLevel.values.length ? null : DifficultyLevel.values[i];
}

/// Stable 32-bit FNV-1a hash (String.hashCode is not stable across runs).
/// Used only on the device, to vary cold-start suggestions between patients.
int stableHash(String text) {
  var hash = 0x811c9dc5;
  for (final unit in utf8.encode(text)) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

/// Deterministic rule-based recommender. Used when Gemini is unavailable or
/// its answer fails validation, and as the reference for what "safe" means.
class LocalRecommender {
  const LocalRecommender();

  Recommendation recommend(ActivitySignals s, {required int patientSeed, String languageCode = 'en'}) {
    final t = ReasonTexts.forLanguage(languageCode);
    final games = s.allowedGameIds;
    // Rotate the starting order per patient so cold starts differ.
    final rotated = [
      for (var i = 0; i < games.length; i++) games[(i + patientSeed) % games.length],
    ];

    double score(String id) {
      final g = s.forGame(id)!;
      var v = 0.0;
      v += g.enjoyedCount * 2.0;
      v -= g.frustratedCount * 3.0;
      v -= g.tiredCount * 1.5;
      v -= g.recentStoppedEarly * 1.0;
      if (g.recentAccuracy != null && g.recentAccuracy! < 0.4) v -= 3.0; // unsuitable right now
      // Variety: favour games not played recently (capped at 3 days).
      v += ((g.hoursSinceLastPlayed ?? 72).clamp(0, 72)) / 24.0;
      return v;
    }

    final ranked = [...rotated]..sort((a, b) {
        final byScore = score(b).compareTo(score(a));
        return byScore != 0 ? byScore : rotated.indexOf(a).compareTo(rotated.indexOf(b));
      });
    final best = ranked.first;
    final alternative = ranked.length > 1 ? ranked[1] : null;
    final g = s.forGame(best)!;

    final needsBreak = s.dailyLimitReached || s.tiredInLast2Hours || s.stoppedEarlyInLast3 >= 2;
    if (needsBreak) {
      final reason = s.dailyLimitReached ? t.dailyLimit() : t.tired();
      return Recommendation(
        gameId: best,
        difficulty: DifficultyLevel.beginner,
        reason: reason,
        recommendBreak: true,
        alternativeGameId: alternative,
        source: RecommendationSource.localFallback,
      );
    }

    final base = g.lastDifficulty ?? DifficultyLevel.beginner;
    var level = base;
    String reason;
    final acc = g.recentAccuracy;
    if (acc == null) {
      reason = t.firstTry(best);
    } else if (acc >= 0.85 &&
        g.recentStoppedEarly == 0 &&
        _step(base, 1) != null &&
        _step(base, 1)!.index <= s.maxDifficulty.index) {
      level = _step(base, 1)!;
      reason = t.stepUp(best, level);
    } else if (acc < 0.5 && _step(base, -1) != null) {
      level = _step(base, -1)!;
      reason = t.stepDown(best, level);
    } else {
      reason = t.same(best);
    }

    return Recommendation(
      gameId: best,
      difficulty: _clamp(level, s),
      reason: reason,
      recommendBreak: false,
      alternativeGameId: alternative,
      source: RecommendationSource.localFallback,
    );
  }
}

/// Words that would make a suggestion sound medical. The AI must never
/// diagnose, treat, or comment on severity; replies using them are rejected.
const _forbidden = [
  'diagnos', 'dementia', 'alzheimer', 'decline', 'deteriorat', 'severity', 'severe', 'disease',
  'treat', 'therap', 'cure', 'medic', 'prescri', 'cognitive impairment', 'symptom', 'doctor',
  // Kannada: disease, treatment, medicine, doctor, forgetfulness, dementia.
  'ರೋಗ', 'ಚಿಕಿತ್ಸೆ', 'ಔಷಧ', 'ವೈದ್ಯ', 'ಮರೆವು', 'ಮರೆಗುಳಿ', 'ಡಿಮೆನ್ಶಿಯಾ',
];

/// Checks a model reply against the app's allowlists and the clinician cap.
/// Returns null when the reply must be discarded (then the local fallback is used).
Recommendation? validateModelReply(String raw, ActivitySignals s) {
  Map<String, dynamic> json;
  try {
    final text = raw.trim().replaceAll(RegExp(r'^```(json)?|```$', multiLine: true), '').trim();
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) return null;
    json = decoded;
  } catch (_) {
    return null;
  }

  final gameId = json['recommendedActivityId'];
  if (gameId is! String || !s.allowedGameIds.contains(gameId)) return null;

  final levelName = json['recommendedDifficulty'];
  if (levelName is! String || !DifficultyLevel.values.any((l) => l.name == levelName)) return null;
  // Clinician restriction applied locally, whatever the model said.
  final level = _clamp(DifficultyLevel.fromValue(levelName), s);

  final reason = json['reason'];
  if (reason is! String) return null;
  final cleaned = reason.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (cleaned.isEmpty || cleaned.length > 200) return null;
  final lower = cleaned.toLowerCase();
  if (_forbidden.any(lower.contains)) return null;

  final breakValue = json['recommendBreak'];
  if (breakValue is! bool) return null;

  final alt = json['alternativeActivityId'];
  final alternative = alt is String && s.allowedGameIds.contains(alt) && alt != gameId ? alt : null;

  return Recommendation(
    gameId: gameId,
    difficulty: level,
    reason: cleaned,
    alternativeGameId: alternative,
    // The daily limit is a hard rule: always rest once it is reached.
    recommendBreak: breakValue || s.dailyLimitReached,
    source: RecommendationSource.gemini,
  );
}
