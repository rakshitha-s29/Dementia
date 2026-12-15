import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Text-to-speech abstraction for elderly accessibility across patient screens.
abstract class TtsService {
  Future<void> speak(String text, {String languageCode = 'en'});
  Future<void> stop();
  Future<void> dispose();
}

/// Default [FlutterTts] implementation tuned for calm, clear elderly speech.
class FlutterTtsService implements TtsService {
  FlutterTtsService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _configured = false;

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    try {
      if (!_configured) {
        await _tts.setSpeechRate(0.45);
        await _tts.setVolume(1.0);
        await _tts.setPitch(1.0);
        _configured = true;
      }
      final locale = languageCode == 'kn' ? 'kn-IN' : 'en-US';
      await _tts.setLanguage(locale);
      await _tts.stop();
      await _tts.speak(trimmed);
    } catch (error) {
      debugPrint('TTS warning: $error');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (error) {
      debugPrint('TTS stop warning: $error');
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
  }
}
