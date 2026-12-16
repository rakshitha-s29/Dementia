import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dementia_care/core/services/session_controller.dart';
import 'package:dementia_care/core/services/tts_service.dart';
import 'package:dementia_care/l10n/l10n.dart';

/// Read-aloud helper that honours the patient's "Read aloud" preference.
extension PatientSpeech on BuildContext {
  /// Speaks [text] in the session language when read-aloud is enabled.
  ///
  /// When read-aloud is turned off and [announceWhenOff] is true, a short
  /// message explains why nothing was spoken so the button never feels broken.
  Future<void> speakAloud(String text, {bool announceWhenOff = true}) async {
    final session = read<SessionController>();
    if (!session.ttsEnabled) {
      if (announceWhenOff) {
        ScaffoldMessenger.maybeOf(this)
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.readAloudOff)));
      }
      return;
    }
    await read<TtsService>().speak(text, languageCode: session.languageCode);
  }
}
