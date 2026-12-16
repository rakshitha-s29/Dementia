import 'package:material_ui/material_ui.dart';
import 'package:dementia_care/l10n/app_localizations.dart';

export 'package:dementia_care/l10n/app_localizations.dart';

/// Shorthand: `context.l10n.someKey` for translated text.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  /// Locale tag for intl date/time formats, e.g. DateFormat.jm(context.localeTag).
  String get localeTag => Localizations.localeOf(this).toLanguageTag();
}

/// Translated label for a My People group stored as family | friend | ...
String categoryLabel(AppLocalizations l, String category) => switch (category.toLowerCase()) {
      'family' => l.categoryFamily,
      'friend' => l.categoryFriend,
      'neighbour' => l.categoryNeighbour,
      'carer' => l.categoryCarer,
      'doctor' => l.categoryDoctor,
      'other' || '' => l.categoryOther,
      _ => category[0].toUpperCase() + category.substring(1),
    };
