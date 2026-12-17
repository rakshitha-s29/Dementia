import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dementia_care/shared/models/firestore_model_helper.dart';

/// Allowed cognitive game difficulty levels.
enum DifficultyLevel {
  beginner,
  intermediate,
  advanced;

  static DifficultyLevel fromValue(String? value) {
    for (final level in DifficultyLevel.values) {
      if (level.name == value) return level;
    }
    return DifficultyLevel.beginner;
  }
}

/// Cognitive game catalog definition in `cognitiveGames/{gameId}`.
class CognitiveGame {
  const CognitiveGame({
    required this.gameId,
    required this.title,
    required this.description,
    this.supportedDifficulties = const ['beginner', 'intermediate', 'advanced'],
    this.isEnabled = true,
  });

  final String gameId; // matching_cards | find_difference | sequence_game
  final String title;
  final String description;
  final List<String> supportedDifficulties;
  final bool isEnabled;

  factory CognitiveGame.fromMap(Map<String, dynamic> map, {String? id}) {
    return CognitiveGame(
      gameId: id ?? (map['gameId'] as String? ?? ''),
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      supportedDifficulties:
          FirestoreModelHelper.parseStringList(map['supportedDifficulties']),
      isEnabled: map['isEnabled'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'gameId': gameId,
      'title': title,
      'description': description,
      'supportedDifficulties': supportedDifficulties,
      'isEnabled': isEnabled,
    };
  }
}

/// Completed or paused game session in `gameSessions/{sessionId}`.
///
/// Tracks engagement metrics only (never clinical diagnosis).
class GameSession {
  const GameSession({
    required this.sessionId,
    required this.patientId,
    required this.gameId,
    required this.difficulty,
    required this.score,
    required this.accuracy,
    required this.attempts,
    required this.completionTimeSeconds,
    required this.completedAt,
    required this.updatedAt,
    required this.idempotencyKey,
    this.stoppedEarly = false,
    this.tirednessReported = false,
    this.details,
  });

  final String sessionId;
  final String patientId;
  final String gameId;
  final DifficultyLevel difficulty;
  final int score;
  final double accuracy;
  final int attempts;
  final int completionTimeSeconds;
  final bool stoppedEarly;
  final bool tirednessReported;
  final DateTime completedAt;
  final DateTime updatedAt;
  final String idempotencyKey;

  /// Game-specific round data, e.g. the picture played and response times
  /// for adaptive Find the Difference. Optional; older sessions have none.
  final Map<String, dynamic>? details;

  factory GameSession.fromMap(Map<String, dynamic> map, {String? id}) {
    return GameSession(
      sessionId: id ?? (map['sessionId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      gameId: map['gameId'] as String? ?? '',
      difficulty: DifficultyLevel.fromValue(map['difficulty'] as String?),
      score: (map['score'] as num?)?.toInt() ?? 0,
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0.0,
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      completionTimeSeconds:
          (map['completionTimeSeconds'] as num?)?.toInt() ?? 0,
      stoppedEarly: map['stoppedEarly'] as bool? ?? false,
      tirednessReported: map['tirednessReported'] as bool? ?? false,
      completedAt: FirestoreModelHelper.parseDateTime(map['completedAt']),
      updatedAt: FirestoreModelHelper.parseDateTime(map['updatedAt']),
      idempotencyKey: map['idempotencyKey'] as String? ?? '',
      details: map['details'] is Map ? Map<String, dynamic>.from(map['details'] as Map) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (details != null) 'details': details,
      'sessionId': sessionId,
      'patientId': patientId,
      'gameId': gameId,
      'difficulty': difficulty.name,
      'score': score,
      'accuracy': accuracy,
      'attempts': attempts,
      'completionTimeSeconds': completionTimeSeconds,
      'stoppedEarly': stoppedEarly,
      'tirednessReported': tirednessReported,
      'completedAt': Timestamp.fromDate(completedAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'idempotencyKey': idempotencyKey,
    };
  }
}

/// Validated Gemini (or fallback) recommendation in `aiRecommendations/{recommendationId}`.
class AiRecommendation {
  const AiRecommendation({
    required this.recommendationId,
    required this.patientId,
    required this.recommendedActivityId,
    required this.recommendedDifficulty,
    required this.reason,
    required this.recommendBreak,
    required this.createdAt,
    this.alternativeActivityId,
    this.source = 'gemini',
  });

  final String recommendationId;
  final String patientId;
  final String recommendedActivityId;
  final DifficultyLevel recommendedDifficulty;
  final String reason;
  final String? alternativeActivityId;
  final bool recommendBreak;
  final String source; // gemini | local_fallback
  final DateTime createdAt;

  factory AiRecommendation.fromMap(Map<String, dynamic> map, {String? id}) {
    return AiRecommendation(
      recommendationId: id ?? (map['recommendationId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      recommendedActivityId: map['recommendedActivityId'] as String? ?? '',
      recommendedDifficulty:
          DifficultyLevel.fromValue(map['recommendedDifficulty'] as String?),
      reason: map['reason'] as String? ?? '',
      alternativeActivityId: map['alternativeActivityId'] as String?,
      recommendBreak: map['recommendBreak'] as bool? ?? false,
      source: map['source'] as String? ?? 'gemini',
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'recommendationId': recommendationId,
      'patientId': patientId,
      'recommendedActivityId': recommendedActivityId,
      'recommendedDifficulty': recommendedDifficulty.name,
      'reason': reason,
      'alternativeActivityId': alternativeActivityId,
      'recommendBreak': recommendBreak,
      'source': source,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

/// Caregiver feedback on cognitive activities in `caregiverFeedback/{feedbackId}`.
class CaregiverFeedback {
  const CaregiverFeedback({
    required this.feedbackId,
    required this.patientId,
    required this.caregiverUid,
    required this.comment,
    required this.createdAt,
    this.gameId,
    this.sessionId,
    this.moodTag,
  });

  final String feedbackId;
  final String patientId;
  final String caregiverUid;
  final String? gameId;
  final String? sessionId;
  final String? moodTag;
  final String comment;
  final DateTime createdAt;

  factory CaregiverFeedback.fromMap(Map<String, dynamic> map, {String? id}) {
    return CaregiverFeedback(
      feedbackId: id ?? (map['feedbackId'] as String? ?? ''),
      patientId: map['patientId'] as String? ?? '',
      caregiverUid: map['caregiverUid'] as String? ?? '',
      gameId: map['gameId'] as String?,
      sessionId: map['sessionId'] as String?,
      moodTag: map['moodTag'] as String?,
      comment: map['comment'] as String? ?? '',
      createdAt: FirestoreModelHelper.parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'feedbackId': feedbackId,
      'patientId': patientId,
      'caregiverUid': caregiverUid,
      'gameId': gameId,
      'sessionId': sessionId,
      'moodTag': moodTag,
      'comment': comment,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
