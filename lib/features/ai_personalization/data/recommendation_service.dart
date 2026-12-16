import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:dementia_care/core/constants/firestore_collections.dart';
import 'package:dementia_care/core/services/offline_write.dart';
import 'package:dementia_care/features/ai_personalization/domain/activity_signals.dart';
import 'package:dementia_care/features/ai_personalization/domain/recommendation.dart';
import 'package:dementia_care/shared/models/models.dart';

/// Gemini model used through Firebase AI Logic. Change here to upgrade.
const String geminiModelName = 'gemini-3.5-flash-lite';

/// Sends JSON text to a model and returns its raw JSON reply.
abstract class RecommendationModel {
  Future<String> generate(String signalsJson);
}

const String _systemInstruction = '''
You suggest ONE gentle brain game for an older adult using a memory-support app.
You receive only anonymous game statistics as JSON. Rules:
- recommendedActivityId and alternativeActivityId must come from allowedGameIds.
- recommendedDifficulty must come from allowedDifficulties.
- If sessionsToday >= dailyLimit, or tiredInLast2Hours is true, or stoppedEarlyInLast3Sessions >= 2, set recommendBreak to true.
- Raise difficulty one step only when recentAccuracy >= 0.85 and recentStoppedEarly is 0. Lower it when recentAccuracy < 0.5.
- Prefer games the caregiver marked as enjoyed; avoid games marked frustrated or with low accuracy; add variety.
- reason: one or two short, warm, simple sentences (max 25 words) spoken to the player as "you",
  written in the language given by replyLanguage (en = English, kn = Kannada).
- Never mention health, illness, memory loss, diagnosis, treatment, severity, scores, or doctors.
Reply with JSON only.''';

/// Gemini via Firebase AI Logic, with a strict JSON response schema.
class GeminiRecommendationModel implements RecommendationModel {
  GeminiRecommendationModel({GenerativeModel? model})
      : _model = model ??
            FirebaseAI.googleAI().generativeModel(
              model: geminiModelName,
              systemInstruction: Content.system(_systemInstruction),
              generationConfig: GenerationConfig(
                temperature: 0.3,
                maxOutputTokens: 256,
                responseMimeType: 'application/json',
                responseSchema: Schema.object(
                  properties: {
                    'recommendedActivityId': Schema.string(),
                    'recommendedDifficulty': Schema.enumString(
                      enumValues: [for (final l in DifficultyLevel.values) l.name],
                    ),
                    'reason': Schema.string(),
                    'alternativeActivityId': Schema.string(nullable: true),
                    'recommendBreak': Schema.boolean(),
                  },
                  optionalProperties: const ['alternativeActivityId'],
                ),
              ),
            );

  final GenerativeModel _model;

  @override
  Future<String> generate(String signalsJson) async {
    final response = await _model.generateContent([Content.text(signalsJson)]);
    final text = response.text;
    if (text == null || text.isEmpty) throw StateError('Empty model reply');
    return text;
  }
}

/// Stores and reads suggestions in `aiRecommendations`.
abstract class RecommendationStore {
  Future<AiRecommendation?> latest(String patientId);
  Future<void> save(AiRecommendation recommendation);
  String newId();
}

class FirestoreRecommendationStore implements RecommendationStore {
  FirestoreRecommendationStore({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col => _db.collection(FirestoreCollections.aiRecommendations);

  @override
  Future<AiRecommendation?> latest(String patientId) async {
    final snap = await _col.where('patientId', isEqualTo: patientId).get();
    final all = snap.docs.map((d) => AiRecommendation.fromMap(d.data(), id: d.id)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all.firstOrNull;
  }

  @override
  Future<void> save(AiRecommendation recommendation) =>
      _col.doc(recommendation.recommendationId).set(recommendation.toMap());

  @override
  String newId() => _col.doc().id;
}

/// Produces a validated suggestion: Gemini first, local rules as fallback.
class RecommendationService {
  RecommendationService({
    required this.store,
    this.model,
    this.local = const LocalRecommender(),
    this.timeout = const Duration(seconds: 12),
    this.reuseFor = const Duration(hours: 6),
  });

  final RecommendationStore store;

  /// Null when Firebase AI is not configured: local rules only.
  final RecommendationModel? model;
  final LocalRecommender local;
  final Duration timeout;

  /// A stored suggestion is reused if it is this fresh and no game has been
  /// played since, to avoid needless model calls.
  final Duration reuseFor;

  /// Returns a suggestion for [patient], generating and saving a new one when
  /// needed (or when [forceRefresh] is true).
  Future<Recommendation> recommend({
    required PatientProfile patient,
    required List<GameSession> sessions,
    List<CaregiverFeedback> feedback = const [],
    required DateTime now,
    bool forceRefresh = false,
    String languageCode = 'en',
  }) async {
    final signals = ActivitySignals.from(
      patient: patient,
      sessions: sessions,
      feedback: feedback,
      now: now,
      replyLanguage: languageCode,
    );

    if (!forceRefresh) {
      final reused = await _reusable(patient.patientId, sessions, signals, now);
      if (reused != null) return reused;
    }

    Recommendation? result;
    final m = model;
    if (m != null) {
      try {
        final raw = await m.generate(jsonEncode(signals.toJson())).timeout(timeout);
        result = validateModelReply(raw, signals);
        if (result == null) debugPrint('Gemini reply failed validation; using local fallback.');
      } catch (error) {
        debugPrint('Gemini unavailable ($error); using local fallback.');
      }
    }
    result ??= local.recommend(signals, patientSeed: stableHash(patient.patientId), languageCode: languageCode);

    try {
      // Don't wait for server confirmation: offline, Firestore never confirms.
      await confirmOrQueue(store.save(result.toRecord(id: store.newId(), patientId: patient.patientId, now: now)));
    } catch (error) {
      debugPrint('Could not store recommendation: $error');
    }
    return result;
  }

  Future<Recommendation?> _reusable(
    String patientId,
    List<GameSession> sessions,
    ActivitySignals signals,
    DateTime now,
  ) async {
    AiRecommendation? last;
    try {
      last = await store.latest(patientId);
    } catch (_) {
      return null;
    }
    if (last == null || now.difference(last.createdAt) > reuseFor) return null;
    final playedSince = sessions.any((s) => s.completedAt.isAfter(last!.createdAt));
    if (playedSince) return null;
    // Re-validate: the cap, assigned games, or daily allowance may have changed.
    if (!signals.allowedGameIds.contains(last.recommendedActivityId)) return null;
    if (last.recommendedDifficulty.index > signals.maxDifficulty.index) return null;
    if (signals.dailyLimitReached && !last.recommendBreak) return null;
    return Recommendation(
      gameId: last.recommendedActivityId,
      difficulty: last.recommendedDifficulty,
      reason: last.reason,
      recommendBreak: last.recommendBreak,
      alternativeGameId: last.alternativeActivityId,
      source: last.source == 'gemini' ? RecommendationSource.gemini : RecommendationSource.localFallback,
    );
  }
}
