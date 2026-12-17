import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Text-to-speech abstraction for elderly accessibility across patient screens.
abstract class TtsService {
  Future<void> speak(String text, {String languageCode = 'en'});
  Future<void> stop();
  Future<void> dispose();
}

/// The speech locale for an app language code: "kn" → "kn-IN".
///
/// Indian languages use the India region; a code that already has a region
/// ("pt-BR") is used as given. Adding a language to the app needs nothing here
/// unless it should use a particular region.
String speechLocaleFor(String languageCode) {
  final code = languageCode.trim().replaceAll('_', '-');
  if (code.contains('-')) return code;
  const indian = {'en', 'kn', 'hi', 'ta', 'te', 'ml', 'mr', 'bn', 'gu', 'pa', 'ur', 'or', 'as'};
  return indian.contains(code) ? '$code-IN' : code;
}

/// Picks the device voice for [locale] from flutter_tts voice maps: the same
/// locale first, then any voice of the same language. Null when there is none.
Map<String, String>? pickVoice(List<Map<String, String>> voices, String locale) {
  String norm(String? v) => (v ?? '').toLowerCase().replaceAll('_', '-');
  final wanted = norm(locale);
  final language = wanted.split('-').first;
  Map<String, String>? sameLanguage;
  for (final voice in voices) {
    final l = norm(voice['locale']);
    if (l == wanted) return voice;
    if (sameLanguage == null && (l == language || l.startsWith('$language-'))) sameLanguage = voice;
  }
  return sameLanguage;
}

/// Spoken audio from a server voice, for languages the device can't speak.
abstract class CloudSpeech {
  /// MP3 audio of [text] in [locale], or null when it can't be made.
  Future<Uint8List?> synthesize(String text, String locale);
}

/// Google Cloud Text-to-Speech through the synthesizeSpeech Cloud Function.
class FirebaseCloudSpeech implements CloudSpeech {
  FirebaseCloudSpeech({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instanceFor(region: 'asia-south1');

  final FirebaseFunctions _functions;
  final Map<String, Uint8List> _cache = {};

  @override
  Future<Uint8List?> synthesize(String text, String locale) async {
    final key = '$locale|$text';
    final cached = _cache[key];
    if (cached != null) return cached;
    try {
      final result = await _functions
          .httpsCallable('synthesizeSpeech', options: HttpsCallableOptions(timeout: const Duration(seconds: 20)))
          .call<Map<String, dynamic>>({'text': text, 'languageCode': locale});
      final audio = result.data['audio'] as String?;
      if (audio == null || audio.isEmpty) return null;
      final bytes = base64Decode(audio);
      if (_cache.length >= 40) _cache.remove(_cache.keys.first);
      _cache[key] = bytes;
      return bytes;
    } catch (error) {
      debugPrint('Cloud speech failed for $locale: $error');
      return null;
    }
  }
}

/// Default [FlutterTts] implementation tuned for calm, clear elderly speech.
///
/// Speaks with the device's own voice for the language when it has one.
/// Otherwise (Kannada in most desktop browsers, or a phone without the voice
/// downloaded) it plays a server voice from [cloud], so the text is never read
/// out by a voice of the wrong language.
class FlutterTtsService implements TtsService {
  FlutterTtsService({FlutterTts? tts, CloudSpeech? cloud, AudioPlayer? player})
      : _tts = tts ?? FlutterTts(),
        _cloud = cloud,
        _injectedPlayer = player;

  final FlutterTts _tts;
  final CloudSpeech? _cloud;
  final AudioPlayer? _injectedPlayer;
  AudioPlayer? _player;
  bool _configured = false;
  List<Map<String, String>>? _voices;
  final Map<String, Map<String, String>?> _voiceByLocale = {};

  AudioPlayer get _audio => _player ??= _injectedPlayer ?? AudioPlayer();

  Future<List<Map<String, String>>> _deviceVoices() async {
    if (_voices != null && _voices!.isNotEmpty) return _voices!;
    // Browsers load their voice list a moment after the page opens.
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final raw = await _tts.getVoices;
        if (raw is List) {
          final voices = [
            for (final v in raw)
              if (v is Map) {for (final e in v.entries) '${e.key}': '${e.value}'},
          ];
          if (voices.isNotEmpty) return _voices = voices;
        }
      } catch (error) {
        debugPrint('TTS voices unavailable: $error');
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return _voices = const [];
  }

  Future<Map<String, String>?> _voiceFor(String locale) async {
    if (_voiceByLocale.containsKey(locale)) return _voiceByLocale[locale];
    var voice = pickVoice(await _deviceVoices(), locale);
    if (voice == null && !kIsWeb) {
      // Android can speak some languages without listing a matching voice.
      try {
        final available = await _tts.isLanguageAvailable(locale);
        if (available == true) voice = {'locale': locale};
      } catch (_) {}
    }
    // Only remember a hit: a voice the user downloads later is then found.
    if (voice != null) _voiceByLocale[locale] = voice;
    return voice;
  }

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final locale = speechLocaleFor(languageCode);

    try {
      await stop();
      final voice = await _voiceFor(locale);
      if (voice == null && _cloud != null) {
        final audio = await _cloud.synthesize(trimmed, locale);
        if (audio != null) {
          await _audio.play(BytesSource(audio, mimeType: 'audio/mpeg'));
          return;
        }
      }

      if (!_configured) {
        await _tts.setSpeechRate(0.45);
        await _tts.setVolume(1.0);
        await _tts.setPitch(1.0);
        _configured = true;
      }
      await _tts.setLanguage(voice?['locale'] ?? locale);
      if (voice != null && voice['name'] != null) {
        await _tts.setVoice({'name': voice['name']!, 'locale': voice['locale']!});
      }
      await _tts.speak(trimmed);
    } catch (error) {
      debugPrint('TTS warning: $error');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
      await _player?.stop();
    } catch (error) {
      debugPrint('TTS stop warning: $error');
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _player?.dispose();
  }
}
