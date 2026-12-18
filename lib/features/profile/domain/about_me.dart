import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/l10n/app_localizations.dart';

/// One "About me" question, modelled on the Alzheimer's Society "This is me"
/// form and Dementia UK's life-story template: what helps people who don't
/// know the person care for them well.
class AboutMeTopic {
  const AboutMeTopic(this.key, this.icon, this.label);

  /// Stored key in `patients/{id}.aboutMe`.
  final String key;
  final IconData icon;
  final String Function(AppLocalizations l) label;
}

final List<AboutMeTopic> aboutMeTopics = [
  AboutMeTopic('hometown', Icons.home_work_rounded, (l) => l.aboutHometown),
  AboutMeTopic('languages', Icons.translate_rounded, (l) => l.aboutLanguages),
  AboutMeTopic('work', Icons.work_outline_rounded, (l) => l.aboutWork),
  AboutMeTopic('family', Icons.family_restroom_rounded, (l) => l.aboutFamily),
  AboutMeTopic('interests', Icons.local_florist_rounded, (l) => l.aboutInterests),
  AboutMeTopic('music', Icons.music_note_rounded, (l) => l.aboutMusic),
  AboutMeTopic('food', Icons.restaurant_rounded, (l) => l.aboutFood),
  AboutMeTopic('routine', Icons.schedule_rounded, (l) => l.aboutRoutine),
  AboutMeTopic('calms', Icons.spa_rounded, (l) => l.aboutCalms),
  AboutMeTopic('upsets', Icons.report_gmailerrorred_rounded, (l) => l.aboutUpsets),
  AboutMeTopic('faith', Icons.temple_hindu_rounded, (l) => l.aboutFaith),
  AboutMeTopic('other', Icons.notes_rounded, (l) => l.aboutOther),
];

/// Stored gender values, in the order they're offered.
const List<String> genderValues = ['female', 'male', 'other', 'notSaid'];

String genderLabel(AppLocalizations l, String? value) => switch (value) {
      'female' => l.genderFemale,
      'male' => l.genderMale,
      'other' => l.genderOther,
      'notSaid' => l.genderNotSaid,
      _ => '',
    };

/// Keeps only known topics with text, trimmed and capped at 500 characters.
Map<String, String> cleanAboutMe(Map<String, String> raw) {
  final out = <String, String>{};
  for (final t in aboutMeTopics) {
    final v = (raw[t.key] ?? '').trim();
    if (v.isNotEmpty) out[t.key] = v.length > 500 ? v.substring(0, 500) : v;
  }
  return out;
}
