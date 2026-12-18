import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:dementia_care/features/assistant/domain/assistant_models.dart';

/// One line of the conversation sent to the model.
class ChatTurn {
  const ChatTurn.user(this.text) : role = 'user';
  const ChatTurn.model(this.text) : role = 'model';

  final String role;
  final String text;

  Map<String, String> toMap() => {'role': role, 'text': text};
}

class AssistantFailure implements Exception {
  const AssistantFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The caregiver's AI assistant, on the server.
abstract class AssistantService {
  Future<AssistantReply> ask({required String patientId, required List<ChatTurn> history});
}

/// Calls the `caregiverAssistant` Cloud Function (Gemini on Vertex AI).
class FirebaseAssistantService implements AssistantService {
  FirebaseAssistantService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instanceFor(region: 'asia-south1');

  final FirebaseFunctions _functions;

  @override
  Future<AssistantReply> ask({required String patientId, required List<ChatTurn> history}) async {
    try {
      final result = await _functions
          .httpsCallable('caregiverAssistant', options: HttpsCallableOptions(timeout: const Duration(seconds: 130)))
          .call<Map<String, dynamic>>({
        'patientId': patientId,
        'messages': [for (final t in history) t.toMap()],
        'tzOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
      });
      return AssistantReply.fromMap(Map<String, dynamic>.from(result.data));
    } on FirebaseFunctionsException catch (e) {
      debugPrint('Assistant call failed: ${e.code} ${e.message}');
      throw AssistantFailure(switch (e.code) {
        'not-found' => 'The assistant isn\'t set up on the server yet (deploy the caregiverAssistant function).',
        'failed-precondition' ||
        'permission-denied' ||
        'invalid-argument' ||
        'resource-exhausted' =>
          e.message ?? 'The assistant could not help with that.',
        'unauthenticated' => 'Please sign in again.',
        'deadline-exceeded' || 'internal' || 'unavailable' => 'Smriti is taking too long right now. Please try again.',
        _ => e.message?.isNotEmpty == true ? e.message! : 'The assistant is unavailable right now. Please try again.',
      });
    } catch (e) {
      debugPrint('Assistant call failed: $e');
      throw const AssistantFailure('Could not reach the assistant. Check the internet connection.');
    }
  }
}

/// Speech to text, abstracted so tests don't need a microphone.
abstract class SpeechInput {
  /// Starts listening; [onText] gets the words so far and whether they're final.
  /// Returns false when speech recognition isn't available or allowed.
  Future<bool> start({required String languageCode, required void Function(String text, bool isFinal) onText});

  Future<void> stop();
}

class DeviceSpeechInput implements SpeechInput {
  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  void Function(String, bool)? _onText;
  String _last = '';

  @override
  Future<bool> start({required String languageCode, required void Function(String text, bool isFinal) onText}) async {
    try {
      _ready = _ready ||
          await _stt.initialize(
            onError: (e) => debugPrint('Speech error: ${e.errorMsg}'),
            onStatus: (status) {
              // Stopped by silence: hand over what was heard.
              if ((status == 'done' || status == 'notListening') && _onText != null && _last.isNotEmpty) {
                final cb = _onText!;
                _onText = null;
                cb(_last, true);
              }
            },
          );
      if (!_ready) return false;
      _onText = onText;
      _last = '';
      await _stt.listen(
        onResult: (r) {
          _last = r.recognizedWords;
          final cb = _onText;
          if (cb == null) return;
          if (r.finalResult) _onText = null;
          cb(r.recognizedWords, r.finalResult);
        },
        listenOptions: SpeechListenOptions(
          localeId: languageCode == 'kn' ? 'kn_IN' : 'en_IN',
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Speech start failed: $e');
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (e) {
      debugPrint('Speech stop failed: $e');
    }
  }
}
