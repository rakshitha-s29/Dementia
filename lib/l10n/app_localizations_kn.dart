// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kannada (`kn`).
class AppLocalizationsKn extends AppLocalizations {
  AppLocalizationsKn([String locale = 'kn']) : super(locale);

  @override
  String ageValue(int age) {
    return 'ವಯಸ್ಸು $age';
  }

  @override
  String get askForHelp => 'ಸಹಾಯ ಕೇಳಿ';

  @override
  String get cancel => 'ರದ್ದುಮಾಡಿ';

  @override
  String get categoryAll => 'ಎಲ್ಲರೂ';

  @override
  String get categoryCarer => 'ಆರೈಕೆದಾರರು';

  @override
  String get categoryDoctor => 'ವೈದ್ಯರು';

  @override
  String get categoryFamily => 'ಕುಟುಂಬ';

  @override
  String get categoryFriend => 'ಸ್ನೇಹಿತರು';

  @override
  String get categoryNeighbour => 'ನೆರೆಹೊರೆಯವರು';

  @override
  String get categoryOther => 'ಇತರರು';

  @override
  String get change => 'ಬದಲಿಸಿ';

  @override
  String get checkConnection =>
      'ದಯವಿಟ್ಟು ಇಂಟರ್ನೆಟ್ ಸಂಪರ್ಕ ಪರಿಶೀಲಿಸಿ ಮತ್ತು ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.';

  @override
  String get close => 'ಮುಚ್ಚಿ';

  @override
  String get couldNotSave => 'ಈಗ ಉಳಿಸಲು ಆಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.';

  @override
  String get differenceAllFound => 'ಎಲ್ಲವನ್ನೂ ಹುಡುಕಿದಿರಿ!';

  @override
  String differenceCount(int found, int total) {
    return '$total ರಲ್ಲಿ $found ವ್ಯತ್ಯಾಸಗಳು ಸಿಕ್ಕಿವೆ';
  }

  @override
  String differenceFoundSuffix(String item) {
    return '$item, ಸಿಕ್ಕಿದೆ';
  }

  @override
  String differenceMoreToFind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ಚೆನ್ನಾಗಿ ಗುರುತಿಸಿದಿರಿ! ಇನ್ನೂ $count ಹುಡುಕಬೇಕು.',
      one: 'ಚೆನ್ನಾಗಿ ಗುರುತಿಸಿದಿರಿ! ಇನ್ನೂ 1 ಹುಡುಕಬೇಕು.',
    );
    return '$_temp0';
  }

  @override
  String get differencePicture1 => 'ಚಿತ್ರ 1';

  @override
  String get differencePicture2 => 'ಚಿತ್ರ 2 — ಏನು ಬದಲಾಗಿದೆ?';

  @override
  String get differenceSame => 'ಅದು ಎರಡೂ ಚಿತ್ರಗಳಲ್ಲಿ ಒಂದೇ ಇದೆ. ಹುಡುಕುತ್ತಿರಿ.';

  @override
  String get differenceStart =>
      'ಎರಡನೇ ಚಿತ್ರದಲ್ಲಿ ಬೇರೆಯಾಗಿರುವ ವಸ್ತುಗಳನ್ನು ಒತ್ತಿ.';

  @override
  String get friend => 'ಸ್ನೇಹಿತರೇ';

  @override
  String get gameAllForToday => 'ಇಂದಿನ ಆಟಗಳು ಮುಗಿದವು. ಚೆನ್ನಾಗಿದೆ!';

  @override
  String get gameBackToGames => 'ಆಟಗಳಿಗೆ ಹಿಂತಿರುಗಿ';

  @override
  String get gameBreakBody => 'ಪರವಾಗಿಲ್ಲ. ನೀವು ಏನು ಮಾಡಲು ಬಯಸುತ್ತೀರಿ?';

  @override
  String get gameBreakTitle => 'ವಿರಾಮ';

  @override
  String get gameDifferenceInstructions =>
      'ಎರಡು ಚಿತ್ರಗಳನ್ನು ನೋಡಿ. ಎರಡನೇ ಚಿತ್ರದಲ್ಲಿ ಕೆಲವು ವಸ್ತುಗಳು ಬೇರೆಯಾಗಿವೆ. ಬದಲಾದವುಗಳನ್ನು ಒತ್ತಿ. ನಿಧಾನವಾಗಿ ಆಡಿ. ಆತುರವಿಲ್ಲ.';

  @override
  String get gameDifferenceShort =>
      'ಎರಡು ಚಿತ್ರಗಳಲ್ಲಿ ಏನು ಬದಲಾಗಿದೆ ಎಂದು ಹುಡುಕಿ.';

  @override
  String get gameDifferenceTitle => 'ವ್ಯತ್ಯಾಸ ಹುಡುಕಿ';

  @override
  String get gameFeelTired => 'ನನಗೆ ಆಯಾಸವಾಗಿದೆ';

  @override
  String gameFinishedSpeech(String game) {
    return 'ಚೆನ್ನಾಗಿದೆ. ನೀವು $game ಮುಗಿಸಿದಿರಿ.';
  }

  @override
  String get gameHowToPlay => 'ಆಡುವುದು ಹೇಗೆ';

  @override
  String get gameKeepPlaying => 'ಆಟ ಮುಂದುವರಿಸಿ';

  @override
  String get gameMatchingInstructions =>
      'ಕಾರ್ಡ್ ತಿರುಗಿಸಲು ಅದನ್ನು ಒತ್ತಿ. ನಂತರ ಇನ್ನೊಂದು ಕಾರ್ಡ್ ಒತ್ತಿ. ಎರಡೂ ಚಿತ್ರಗಳು ಒಂದೇ ಆಗಿದ್ದರೆ ಅವು ತೆರೆದೇ ಇರುತ್ತವೆ. ನಿಧಾನವಾಗಿ ಆಡಿ. ಆತುರವಿಲ್ಲ.';

  @override
  String get gameMatchingShort =>
      'ಒಂದೇ ರೀತಿಯ ಜೋಡಿಗಳನ್ನು ಹುಡುಕಲು ಕಾರ್ಡ್‌ಗಳನ್ನು ತಿರುಗಿಸಿ.';

  @override
  String get gameMatchingTitle => 'ಜೋಡಿ ಕಾರ್ಡ್‌ಗಳು';

  @override
  String get gameNotFoundMessage =>
      'ದಯವಿಟ್ಟು ಹಿಂದೆ ಹೋಗಿ ಪಟ್ಟಿಯಿಂದ ಆಟವನ್ನು ಆರಿಸಿ.';

  @override
  String get gameNotFoundTitle => 'ಆಟ ಸಿಗಲಿಲ್ಲ';

  @override
  String get gameNotMedical =>
      'ಆಟಗಳು ಆನಂದ ಮತ್ತು ಸರಳ ಅಭ್ಯಾಸಕ್ಕಾಗಿ. ಇವು ವೈದ್ಯಕೀಯ ಪರೀಕ್ಷೆಯಲ್ಲ.';

  @override
  String get gameNotSaved => 'ಈ ಆಟವನ್ನು ಈಗ ಉಳಿಸಲು ಆಗಲಿಲ್ಲ.';

  @override
  String get gamePlayAgain => 'ಮತ್ತೆ ಆಡಿ';

  @override
  String get gamePlayedAllToday =>
      'ಇಂದಿನ ಎಲ್ಲಾ ಆಟಗಳನ್ನು ಆಡಿದ್ದೀರಿ. ನಾಳೆ ಮತ್ತೆ ಆಡಬಹುದು.';

  @override
  String get gamePlayedLessThanMinute => 'ನೀವು ಒಂದು ನಿಮಿಷಕ್ಕಿಂತ ಕಡಿಮೆ ಆಡಿದಿರಿ.';

  @override
  String gamePlayedMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'ನೀವು ಸುಮಾರು $minutes ನಿಮಿಷ ಆಡಿದಿರಿ.',
      one: 'ನೀವು ಸುಮಾರು 1 ನಿಮಿಷ ಆಡಿದಿರಿ.',
    );
    return '$_temp0';
  }

  @override
  String get gameRestWell =>
      'ಚೆನ್ನಾಗಿ ವಿಶ್ರಾಂತಿ ಪಡೆಯಿರಿ. ಇನ್ನೊಮ್ಮೆ ಮತ್ತೆ ಆಡಬಹುದು.';

  @override
  String get gameSequenceInstructions =>
      'ಮೊದಲು ಹಂತಗಳನ್ನು ಕ್ರಮವಾಗಿ ನೋಡಿ. ನೀವು ಸಿದ್ಧರಾದಾಗ, ಅದೇ ಕ್ರಮದಲ್ಲಿ ಹಂತಗಳನ್ನು ಒಂದೊಂದಾಗಿ ಒತ್ತಿ. ನಿಧಾನವಾಗಿ ಆಡಿ. ಆತುರವಿಲ್ಲ.';

  @override
  String get gameSequenceShort => 'ದೈನಂದಿನ ಹಂತಗಳನ್ನು ಸರಿಯಾದ ಕ್ರಮದಲ್ಲಿ ಇಡಿ.';

  @override
  String get gameSequenceTitle => 'ಕ್ರಮ ಮತ್ತು ನೆನಪು';

  @override
  String get gameStopForNow => 'ಈಗ ನಿಲ್ಲಿಸಿ';

  @override
  String get gameTakeBreak => 'ವಿರಾಮ ತೆಗೆದುಕೊಳ್ಳಿ';

  @override
  String get gameTimeToRest => 'ವಿಶ್ರಾಂತಿಯ ಸಮಯ';

  @override
  String get gameWellDone => 'ಚೆನ್ನಾಗಿದೆ!';

  @override
  String gameYouFinished(String game) {
    return 'ನೀವು $game ಮುಗಿಸಿದಿರಿ.';
  }

  @override
  String get gamesAllDoneToday => 'ಇಂದಿಗೆ ಎಲ್ಲಾ ಮುಗಿಯಿತು';

  @override
  String get gamesAllPlayed =>
      'ಇಂದಿನ ಎಲ್ಲಾ ಆಟಗಳನ್ನು ಆಡಿದ್ದೀರಿ. ಈಗ ವಿಶ್ರಾಂತಿ ಸಮಯ.';

  @override
  String gamesCanPlayMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ಇಂದು ನೀವು ಇನ್ನೂ $count ಆಟಗಳನ್ನು ಆಡಬಹುದು.',
      one: 'ಇಂದು ನೀವು ಇನ್ನೂ 1 ಆಟ ಆಡಬಹುದು.',
    );
    return '$_temp0';
  }

  @override
  String get gamesChooseLevel => 'ಮಟ್ಟವನ್ನು ಆರಿಸಿ';

  @override
  String gamesGoodChoices(int correct, int attempts) {
    return '$attempts ಪ್ರಯತ್ನಗಳಲ್ಲಿ $correct ಸರಿಯಾದ ಆಯ್ಕೆಗಳು';
  }

  @override
  String get gamesNotMedical =>
      'ಈ ಆಟಗಳು ಆನಂದ ಮತ್ತು ಸರಳ ಅಭ್ಯಾಸಕ್ಕಾಗಿ. ಇವು ವೈದ್ಯಕೀಯ ಪರೀಕ್ಷೆಯಲ್ಲ.';

  @override
  String gamesPlayGame(String game) {
    return '$game ಆಡಿ';
  }

  @override
  String gamesPlayGameLevel(String game, String level) {
    return '$game ಆಡಿ ($level)';
  }

  @override
  String get gamesReadSuggestion => 'ಸಲಹೆಯನ್ನು ಓದಿ ಹೇಳಿ';

  @override
  String get gamesRecent => 'ಇತ್ತೀಚಿನ ಆಟಗಳು';

  @override
  String get gamesRestTomorrow =>
      'ಉತ್ತಮ ಪ್ರಯತ್ನ. ಈಗ ವಿಶ್ರಾಂತಿ — ನಾಳೆ ಮತ್ತೆ ಆಡಬಹುದು.';

  @override
  String get gamesShort => 'ಆಟಗಳು';

  @override
  String gamesSpeech(String games, String allowance) {
    return 'ಆಟಗಳು. ಸುಲಭ, ಮಧ್ಯಮ ಅಥವಾ ಸ್ವಲ್ಪ ಕಷ್ಟ ಆರಿಸಿ, ನಂತರ ಆಟದ ಮೇಲೆ ಆಡಿ ಒತ್ತಿ. ಆಟಗಳು: $games. $allowance ಈ ಆಟಗಳು ಮನರಂಜನೆಗಾಗಿ, ವೈದ್ಯಕೀಯ ಪರೀಕ್ಷೆಯಲ್ಲ.';
  }

  @override
  String get gamesStoppedEarly => 'ಬೇಗ ನಿಲ್ಲಿಸಲಾಗಿದೆ';

  @override
  String get gamesStoppedTired => 'ನಿಲ್ಲಿಸಲಾಗಿದೆ — ಆಯಾಸವಾಗಿತ್ತು';

  @override
  String get gamesSubtitle => 'ಸರಳ ದೈನಂದಿನ ಒಗಟುಗಳು';

  @override
  String get gamesSuggested => 'ನಿಮಗಾಗಿ ಸಲಹೆ';

  @override
  String get gamesTimeForRest => 'ವಿಶ್ರಾಂತಿಯ ಸಮಯ';

  @override
  String get gamesTitle => 'ಮನಸ್ಸಿನ ಆಟಗಳು';

  @override
  String gamesTodayCount(int played, int limit) {
    return 'ಇಂದಿನ ಆಟಗಳು: $limit ರಲ್ಲಿ $played';
  }

  @override
  String get greeting => 'ಶುಭ ದಿನ';

  @override
  String greetingNamed(String name) {
    return 'ಶುಭ ದಿನ, $name';
  }

  @override
  String helpCallEmergencyBody(String number) {
    return 'ಇದು ಆಂಬ್ಯುಲೆನ್ಸ್, ಪೊಲೀಸ್ ಅಥವಾ ಅಗ್ನಿಶಾಮಕ ಸಹಾಯಕ್ಕಾಗಿ $number ಗೆ ಕರೆ ಮಾಡುತ್ತದೆ.';
  }

  @override
  String get helpCallEmergencyTitle => 'ತುರ್ತು ಸೇವೆಗೆ ಕರೆ ಮಾಡಬೇಕೇ?';

  @override
  String helpCallName(String name) {
    return '$name ಅವರಿಗೆ ಕರೆ ಮಾಡಿ';
  }

  @override
  String helpDialFailed(String number) {
    return 'ಫೋನ್ ತೆರೆಯಲು ಆಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು $number ಗೆ ಕರೆ ಮಾಡಿ.';
  }

  @override
  String helpEmergencyServices(String number) {
    return 'ತುರ್ತು ಸೇವೆಗಳು ($number)';
  }

  @override
  String get helpGoBack => 'ಬೇಡ, ಹಿಂದೆ ಹೋಗಿ';

  @override
  String get helpMyContact => 'ನನ್ನ ಸಂಪರ್ಕ';

  @override
  String get helpNoNumber =>
      'ಇನ್ನೂ ತುರ್ತು ಫೋನ್ ಸಂಖ್ಯೆ ಉಳಿಸಿಲ್ಲ. ಒಂದನ್ನು ಸೇರಿಸಲು ನಿಮ್ಮ ಆರೈಕೆದಾರರನ್ನು ಕೇಳಿ.';

  @override
  String get helpQueued =>
      'ಫೋನ್ ಆನ್‌ಲೈನ್ ಆದ ತಕ್ಷಣ ನಿಮ್ಮ ಸಂದೇಶ ಆರೈಕೆದಾರರಿಗೆ ತಲುಪುತ್ತದೆ. ತುರ್ತಾದರೆ ದಯವಿಟ್ಟು ಕರೆ ಗುಂಡಿಯನ್ನು ಬಳಸಿ.';

  @override
  String get helpSendFailed =>
      'ಈಗ ಸಂದೇಶ ಕಳುಹಿಸಲು ಆಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಕರೆ ಗುಂಡಿಯನ್ನು ಬಳಸಿ.';

  @override
  String get helpSent => 'ನಿಮ್ಮ ಆರೈಕೆದಾರರಿಗೆ ತಿಳಿಸಲಾಗಿದೆ. ಸಹಾಯ ಬರುತ್ತಿದೆ.';

  @override
  String get helpSpeechNoContact =>
      'ನೀವು ಸುರಕ್ಷಿತವಾಗಿದ್ದೀರಿ. ಸಹಾಯಕ್ಕಾಗಿ ಸಂದೇಶ ಕಳುಹಿಸಲು \"ನನ್ನ ಆರೈಕೆದಾರರಿಗೆ ತಿಳಿಸಿ\" ಒತ್ತಿ.';

  @override
  String helpSpeechWithContact(String name) {
    return 'ನೀವು ಸುರಕ್ಷಿತವಾಗಿದ್ದೀರಿ. $name ಅವರಿಗೆ ಕರೆ ಮಾಡಲು ದೊಡ್ಡ ಹಸಿರು ಗುಂಡಿ ಒತ್ತಿ. ಅಥವಾ ಸಹಾಯಕ್ಕಾಗಿ ಸಂದೇಶ ಕಳುಹಿಸಲು \"ನನ್ನ ಆರೈಕೆದಾರರಿಗೆ ತಿಳಿಸಿ\" ಒತ್ತಿ.';
  }

  @override
  String get helpStayCalm => 'ಶಾಂತವಾಗಿರಿ. ಸಹಾಯ ಒಂದು ಸ್ಪರ್ಶದಷ್ಟು ಹತ್ತಿರದಲ್ಲಿದೆ.';

  @override
  String get helpSubtitle => 'ಆರೈಕೆದಾರರು ಅಥವಾ ವೈದ್ಯರಿಗೆ ಕರೆ ಮಾಡಿ';

  @override
  String get helpTellCaregiver => 'ನನಗೆ ಸಹಾಯ ಬೇಕು ಎಂದು ಆರೈಕೆದಾರರಿಗೆ ತಿಳಿಸಿ';

  @override
  String get helpTitle => 'ಸಹಾಯ ಮತ್ತು ತುರ್ತು';

  @override
  String get helpUnreachable =>
      'ಆ್ಯಪ್‌ನಿಂದ ನಿಮ್ಮ ಆರೈಕೆದಾರರನ್ನು ಸಂಪರ್ಕಿಸಲು ಆಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಕರೆ ಗುಂಡಿಯನ್ನು ಬಳಸಿ.';

  @override
  String helpYesCall(String number) {
    return 'ಹೌದು, $number ಗೆ ಕರೆ ಮಾಡಿ';
  }

  @override
  String homeSpeech(String greeting, String date) {
    return '$greeting ಇಂದು $date. ನೆನಪಿನ ಹಾದಿ, ನನ್ನ ಜನರು, ನನ್ನ ದಿನಚರಿ ಪುಸ್ತಕ, ಮನಸ್ಸಿನ ಆಟಗಳು, ದೈನಂದಿನ ವೇಳಾಪಟ್ಟಿ, ಜ್ಞಾಪನೆಗಳು, ಪ್ರೊಫೈಲ್ ಅಥವಾ ಸಹಾಯ ಮತ್ತು ತುರ್ತು ತೆರೆಯಲು ದೊಡ್ಡ ಗುಂಡಿಯನ್ನು ಒತ್ತಿ.';
  }

  @override
  String get homeTitle => 'ನನ್ನ ಮನೆ';

  @override
  String get iNeedHelp => 'ನನಗೆ ಸಹಾಯ ಬೇಕು';

  @override
  String get itemBicycle => 'ಸೈಕಲ್';

  @override
  String get itemBook => 'ಪುಸ್ತಕ';

  @override
  String get itemCake => 'ಕೇಕ್';

  @override
  String get itemCar => 'ಕಾರು';

  @override
  String get itemChair => 'ಕುರ್ಚಿ';

  @override
  String get itemClock => 'ಗಡಿಯಾರ';

  @override
  String get itemDog => 'ನಾಯಿ';

  @override
  String get itemFlower => 'ಹೂವು';

  @override
  String get itemHeart => 'ಹೃದಯ';

  @override
  String get itemHouse => 'ಮನೆ';

  @override
  String get itemKey => 'ಬೀಗದ ಕೈ';

  @override
  String get itemLeaf => 'ಎಲೆ';

  @override
  String get itemMusic => 'ಸಂಗೀತ';

  @override
  String get itemPhone => 'ಫೋನ್';

  @override
  String get itemStar => 'ನಕ್ಷತ್ರ';

  @override
  String get itemSun => 'ಸೂರ್ಯ';

  @override
  String get itemTeaCup => 'ಟೀ ಕಪ್';

  @override
  String get itemUmbrella => 'ಕೊಡೆ';

  @override
  String get journalAddPhoto => 'ಫೋಟೋ ಸೇರಿಸಿ';

  @override
  String get journalChangeEntry => 'ಬರಹವನ್ನು ಬದಲಿಸಿ';

  @override
  String get journalChoosePhoto => 'ನನ್ನ ಫೋಟೋಗಳಿಂದ ಆರಿಸಿ';

  @override
  String get journalEmptyMessage =>
      'ನಿಮ್ಮ ಮೊದಲ ಯೋಚನೆಯನ್ನು ಕೆಳಗೆ ಬರೆಯಿರಿ. ನೀವು ಮತ್ತು ನಿಮ್ಮ ಆರೈಕೆದಾರರು ಮಾತ್ರ ಇದನ್ನು ನೋಡಬಹುದು.';

  @override
  String get journalEmptyTitle => 'ನಿಮ್ಮ ದಿನಚರಿ ಪುಸ್ತಕ ಖಾಲಿಯಾಗಿದೆ';

  @override
  String get journalEntryOptions => 'ಬರಹದ ಆಯ್ಕೆಗಳು';

  @override
  String get journalFromCaregiver => 'ನಿಮ್ಮ ಆರೈಕೆದಾರರಿಂದ';

  @override
  String get journalHint => 'ಒಂದು ಯೋಚನೆಯನ್ನು ಬರೆಯಿರಿ…';

  @override
  String get journalHowTo => 'ನನ್ನ ದಿನಚರಿ ಪುಸ್ತಕ ಬಳಸುವುದು ಹೇಗೆ';

  @override
  String get journalLoadErrorTitle => 'ನಿಮ್ಮ ದಿನಚರಿ ಪುಸ್ತಕ ತೆರೆಯಲು ಆಗಲಿಲ್ಲ';

  @override
  String get journalMicPermission =>
      'ಧ್ವನಿ ಟಿಪ್ಪಣಿ ದಾಖಲಿಸಲು ದಯವಿಟ್ಟು ಮೈಕ್ರೊಫೋನ್‌ಗೆ ಅನುಮತಿ ನೀಡಿ.';

  @override
  String get journalNotReadyMessage =>
      'ನಿಮ್ಮ ಆರೈಕೆದಾರರು ಪ್ರೊಫೈಲ್ ಸಿದ್ಧಪಡಿಸಿದ ನಂತರ ನಿಮ್ಮ ದಿನಚರಿ ಪುಸ್ತಕ ಲಭ್ಯವಾಗುತ್ತದೆ.';

  @override
  String get journalNotReadyTitle => 'ದಿನಚರಿ ಪುಸ್ತಕ ಇನ್ನೂ ಸಿದ್ಧವಾಗಿಲ್ಲ';

  @override
  String get journalNothingToSave =>
      'ಮೊದಲು ಏನನ್ನಾದರೂ ಬರೆಯಿರಿ, ಫೋಟೋ ಸೇರಿಸಿ ಅಥವಾ ನಿಮ್ಮ ಧ್ವನಿ ದಾಖಲಿಸಿ.';

  @override
  String get journalPhotoAdded => 'ಫೋಟೋ ಸೇರಿಸಲಾಗಿದೆ';

  @override
  String get journalPhotoError =>
      'ಫೋಟೋಗಳನ್ನು ತೆರೆಯಲು ಆಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಆ್ಯಪ್ ಅನುಮತಿಗಳನ್ನು ಪರಿಶೀಲಿಸಿ.';

  @override
  String get journalPlayError => 'ಈ ಧ್ವನಿ ಟಿಪ್ಪಣಿಯನ್ನು ಕೇಳಿಸಲು ಆಗಲಿಲ್ಲ.';

  @override
  String get journalPlayVoice => 'ಧ್ವನಿ ಟಿಪ್ಪಣಿ ಕೇಳಿ';

  @override
  String journalPlayVoiceDuration(String duration) {
    return 'ಧ್ವನಿ ಟಿಪ್ಪಣಿ ಕೇಳಿ ($duration)';
  }

  @override
  String get journalQueuedUpload =>
      'ಉಳಿಸಲಾಗಿದೆ. ಫೋನ್ ಮತ್ತೆ ಆನ್‌ಲೈನ್ ಆದಾಗ ನಿಮ್ಮ ಕುಟುಂಬಕ್ಕೆ ಕಳುಹಿಸಲಾಗುತ್ತದೆ.';

  @override
  String get journalRecordSaveError => 'ದಾಖಲೆಯನ್ನು ಉಳಿಸಲು ಆಗಲಿಲ್ಲ.';

  @override
  String get journalRecordStartError => 'ಈ ಫೋನ್‌ನಲ್ಲಿ ದಾಖಲಿಸಲು ಆಗಲಿಲ್ಲ.';

  @override
  String get journalRecordVoice => 'ನಿಮ್ಮ ಧ್ವನಿ ದಾಖಲಿಸಿ';

  @override
  String get journalRecording => 'ದಾಖಲಾಗುತ್ತಿದೆ… ನಿಲ್ಲಿಸಲು ಕೆಂಪು ಗುಂಡಿ ಒತ್ತಿ';

  @override
  String get journalRemoveError => 'ಈ ಬರಹವನ್ನು ತೆಗೆಯಲು ಆಗಲಿಲ್ಲ.';

  @override
  String get journalRemoveMessage =>
      'ಇದನ್ನು ನಿಮ್ಮ ದಿನಚರಿ ಪುಸ್ತಕದಿಂದ ತೆಗೆಯಲಾಗುತ್ತದೆ.';

  @override
  String get journalRemovePhoto => 'ಫೋಟೋ ತೆಗೆಯಿರಿ';

  @override
  String get journalRemoveTitle => 'ಈ ಬರಹವನ್ನು ತೆಗೆಯಬೇಕೇ?';

  @override
  String get journalRemoveVoice => 'ಧ್ವನಿ ಟಿಪ್ಪಣಿ ತೆಗೆಯಿರಿ';

  @override
  String get journalRemoved => 'ಬರಹವನ್ನು ತೆಗೆಯಲಾಗಿದೆ.';

  @override
  String get journalSaveError =>
      'ಇದನ್ನು ಉಳಿಸಲು ಆಗಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.';

  @override
  String get journalSaved => 'ನಿಮ್ಮ ದಿನಚರಿ ಪುಸ್ತಕದಲ್ಲಿ ಉಳಿಸಲಾಗಿದೆ.';

  @override
  String get journalSavedOnPhone => 'ಈ ಫೋನ್‌ನಲ್ಲಿ ಉಳಿಸಲಾಗಿದೆ.';

  @override
  String get journalSpeech =>
      'ನನ್ನ ದಿನಚರಿ ಪುಸ್ತಕ. ಕೆಳಗಿನ ಪೆಟ್ಟಿಗೆಯಲ್ಲಿ ನಿಮ್ಮ ಯೋಚನೆಯನ್ನು ಬರೆಯಿರಿ, ಚಿತ್ರದ ಗುಂಡಿಯಿಂದ ಫೋಟೋ ಸೇರಿಸಿ, ಅಥವಾ ಮೈಕ್ರೊಫೋನ್ ಒತ್ತಿ ನಿಮ್ಮ ಧ್ವನಿ ದಾಖಲಿಸಿ. ನಂತರ ಉಳಿಸಿ ಒತ್ತಿ.';

  @override
  String get journalStopRecording => 'ದಾಖಲಿಸುವುದನ್ನು ನಿಲ್ಲಿಸಿ';

  @override
  String get journalTakePhoto => 'ಫೋಟೋ ತೆಗೆಯಿರಿ';

  @override
  String get journalUpdateError => 'ಈ ಬರಹವನ್ನು ಬದಲಿಸಲು ಆಗಲಿಲ್ಲ.';

  @override
  String get journalUpdated => 'ಬರಹವನ್ನು ಬದಲಿಸಲಾಗಿದೆ.';

  @override
  String journalVoiceChip(String duration) {
    return 'ಧ್ವನಿ ಟಿಪ್ಪಣಿ $duration';
  }

  @override
  String get journalVoiceElsewhere =>
      'ಈ ಧ್ವನಿ ಟಿಪ್ಪಣಿ ಬೇರೆ ಫೋನ್‌ನಲ್ಲಿ ಉಳಿದಿದೆ.';

  @override
  String get keepIt => 'ಇರಲಿ';

  @override
  String get language => 'ಭಾಷೆ';

  @override
  String get languageSyncLater =>
      'ಈ ಫೋನ್‌ನಲ್ಲಿ ಭಾಷೆ ಬದಲಾಗಿದೆ. ನಂತರ ಸಿಂಕ್ ಆಗುತ್ತದೆ.';

  @override
  String get levelEasy => 'ಸುಲಭ';

  @override
  String get levelHarder => 'ಸ್ವಲ್ಪ ಕಷ್ಟ';

  @override
  String get levelMedium => 'ಮಧ್ಯಮ';

  @override
  String get listen => 'ಕೇಳಿ';

  @override
  String get lockScreen => 'ಪರದೆ ಲಾಕ್ ಮಾಡಿ';

  @override
  String get lockScreenButton => 'ಪರದೆ ಲಾಕ್ ಮಾಡಿ';

  @override
  String matchingCardDown(int position) {
    return 'ಕಾರ್ಡ್ $position, ಮುಚ್ಚಿದೆ';
  }

  @override
  String matchingCardFace(int position, String item) {
    return 'ಕಾರ್ಡ್ $position, $item';
  }

  @override
  String get matchingFindPair => 'ಈಗ ಅದರ ಜೋಡಿ ಕಾರ್ಡ್ ಹುಡುಕಿ.';

  @override
  String get matchingMatch => 'ಜೋಡಿ ಸಿಕ್ಕಿತು! ಅದ್ಭುತ.';

  @override
  String get matchingNoMatch => 'ಜೋಡಿಯಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸೋಣ.';

  @override
  String matchingPairsFound(int found, int total) {
    return '$total ರಲ್ಲಿ $found ಜೋಡಿಗಳು ಸಿಕ್ಕಿವೆ';
  }

  @override
  String get matchingStart => 'ಪ್ರಾರಂಭಿಸಲು ಯಾವುದೇ ಕಾರ್ಡ್ ಒತ್ತಿ.';

  @override
  String get matchingTapAnother => 'ಇನ್ನೊಂದು ಕಾರ್ಡ್ ಒತ್ತಿ.';

  @override
  String get memoryAlbumEmptyMessage =>
      'ನಿಮ್ಮ ಇತರ ಕುಟುಂಬದ ನೆನಪುಗಳನ್ನು ನೋಡಲು ಮೇಲಿನ \"ಎಲ್ಲಾ ಆಲ್ಬಮ್‌ಗಳು\" ಒತ್ತಿ.';

  @override
  String get memoryAlbumEmptyTitle => 'ಈ ಆಲ್ಬಮ್‌ನಲ್ಲಿ ಇನ್ನೂ ಫೋಟೋಗಳಿಲ್ಲ';

  @override
  String get memoryAllAlbums => 'ಎಲ್ಲಾ ಆಲ್ಬಮ್‌ಗಳು';

  @override
  String get memoryEmptyMessage =>
      'ಕುಟುಂಬದ ಫೋಟೋಗಳು, ಪರಿಚಿತ ಸ್ಥಳಗಳು ಮತ್ತು ಕಥೆಗಳನ್ನು ಸೇರಿಸಲು ನಿಮ್ಮ ಆರೈಕೆದಾರರನ್ನು ಕೇಳಿ.';

  @override
  String get memoryEmptyTitle => 'ನಿಮ್ಮ ನೆನಪಿನ ಹಾದಿ ಖಾಲಿಯಾಗಿದೆ';

  @override
  String memoryGentleThought(String prompt) {
    return 'ಒಂದು ಸಣ್ಣ ಯೋಚನೆ: $prompt';
  }

  @override
  String get memoryLaneSpeech =>
      'ನೆನಪಿನ ಹಾದಿ. ಕುಟುಂಬದ ಫೋಟೋಗಳು, ಜೀವನದ ಕಥೆಗಳು ಮತ್ತು ಪರಿಚಿತ ಸ್ಥಳಗಳನ್ನು ನಿಮ್ಮದೇ ವೇಗದಲ್ಲಿ ಆನಂದಿಸಿ.';

  @override
  String get memoryLaneSubtitle => 'ಕುಟುಂಬದ ಫೋಟೋಗಳು ಮತ್ತು ಕಥೆಗಳು';

  @override
  String get memoryLaneTitle => 'ನೆನಪಿನ ಹಾದಿ';

  @override
  String get memoryListen => 'ಈ ನೆನಪನ್ನು ಕೇಳಿ';

  @override
  String get memoryLoadErrorTitle => 'ನೆನಪುಗಳನ್ನು ತೆರೆಯಲು ಆಗಲಿಲ್ಲ';

  @override
  String get memoryNoAlbumsMessage =>
      'ಆರೈಕೆದಾರರು ಕುಟುಂಬದ ಫೋಟೋಗಳು ಮತ್ತು ಕಥೆಗಳನ್ನು ಸೇರಿಸಿದ ನಂತರ ಅವು ಇಲ್ಲಿ ಕಾಣಿಸುತ್ತವೆ.';

  @override
  String get memoryNoAlbumsTitle => 'ಇನ್ನೂ ಯಾವುದೇ ನೆನಪಿನ ಆಲ್ಬಮ್ ಸಿದ್ಧವಾಗಿಲ್ಲ';

  @override
  String get memoryReadAloud => 'ಕಥೆಯನ್ನು ಓದಿ ಹೇಳಿ';

  @override
  String memoryYourRelation(String name, String relationship) {
    return '$name, ನಿಮ್ಮ $relationship';
  }

  @override
  String get myJournalSubtitle => 'ಟಿಪ್ಪಣಿಗಳು ಮತ್ತು ಧ್ವನಿ ಆಲೋಚನೆಗಳು';

  @override
  String get myJournalTitle => 'ನನ್ನ ದಿನಚರಿ ಪುಸ್ತಕ';

  @override
  String get myPeopleSubtitle => 'ಪರಿಚಿತ ಮುಖಗಳು';

  @override
  String get myPeopleTitle => 'ನನ್ನ ಜನರು';

  @override
  String get next => 'ಮುಂದಿನದು';

  @override
  String get notNow => 'ಈಗ ಬೇಡ';

  @override
  String get openSettings => 'ಸೆಟ್ಟಿಂಗ್‌ಗಳನ್ನು ತೆರೆಯಿರಿ';

  @override
  String get peopleCategoryEmptyMessage => 'ಎಲ್ಲರನ್ನೂ ನೋಡಲು \"ಎಲ್ಲರೂ\" ಒತ್ತಿ.';

  @override
  String get peopleCategoryEmptyTitle => 'ಈ ಗುಂಪಿನಲ್ಲಿ ಯಾರೂ ಇಲ್ಲ';

  @override
  String get peopleEmptyMessage =>
      'ನಿಮ್ಮ ಕುಟುಂಬ ಮತ್ತು ಸ್ನೇಹಿತರ ಫೋಟೋಗಳನ್ನು ಸೇರಿಸಲು ನಿಮ್ಮ ಆರೈಕೆದಾರರನ್ನು ಕೇಳಿ.';

  @override
  String get peopleEmptyTitle => 'ಇನ್ನೂ ಪರಿಚಿತ ಜನರಿಲ್ಲ';

  @override
  String get peopleHearName => 'ಹೆಸರು ಮತ್ತು ಸಂಬಂಧ ಕೇಳಿ';

  @override
  String get peopleHowTo => 'ನನ್ನ ಜನರು ಬಳಸುವುದು ಹೇಗೆ';

  @override
  String peopleIndex(int index, int total) {
    return '$total ರಲ್ಲಿ $indexನೇ ವ್ಯಕ್ತಿ';
  }

  @override
  String get peopleLoadErrorTitle => 'ನನ್ನ ಜನರನ್ನು ತೆರೆಯಲು ಆಗಲಿಲ್ಲ';

  @override
  String get peopleNextPerson => 'ಮುಂದಿನ ವ್ಯಕ್ತಿ';

  @override
  String get peopleNoneAddedMessage =>
      'ನಿಮ್ಮ ಆರೈಕೆದಾರರು ಕುಟುಂಬದವರು ಮತ್ತು ಸ್ನೇಹಿತರನ್ನು ಫೋಟೋ ಮತ್ತು ಧ್ವನಿ ಪರಿಚಯದೊಂದಿಗೆ ಸೇರಿಸಬಹುದು.';

  @override
  String get peopleNoneAddedTitle => 'ಇನ್ನೂ ಪರಿಚಿತ ಜನರನ್ನು ಸೇರಿಸಿಲ್ಲ';

  @override
  String get peoplePlayIntro => 'ಧ್ವನಿ ಪರಿಚಯ ಕೇಳಿ';

  @override
  String get peopleSpeech =>
      'ನನ್ನ ಜನರು. ಯಾವುದೇ ಫೋಟೋವನ್ನು ಒತ್ತಿದರೆ ಅವರ ಹೆಸರು ಮತ್ತು ಅವರು ನಿಮಗೆ ಯಾರು ಎಂದು ಕೇಳಿಸುತ್ತದೆ.';

  @override
  String peopleTapPhotoHint(String name, String relationship) {
    return '$name, ನಿಮ್ಮ $relationship ಬಗ್ಗೆ ಕೇಳಲು ಫೋಟೋ ಒತ್ತಿ';
  }

  @override
  String get peopleTapToHear => 'ಕೇಳಲು ಒತ್ತಿ';

  @override
  String peopleThisIs(String name, String relationship) {
    return 'ಇವರು $name, ನಿಮ್ಮ $relationship.';
  }

  @override
  String get photoGettingReady => 'ಚಿತ್ರಗಳನ್ನು ಸಿದ್ಧಪಡಿಸಲಾಗುತ್ತಿದೆ…';

  @override
  String get photoHintShown => 'ಹೊಳೆಯುವ ವೃತ್ತದೊಳಗೆ ನೋಡಿ.';

  @override
  String photoLevel(int level) {
    return 'ಚಿತ್ರದ ಮಟ್ಟ: 10 ರಲ್ಲಿ $level';
  }

  @override
  String photoPictureSemantics(String picture) {
    return '$picture. ಬದಲಾದ ಜಾಗವನ್ನು ಒತ್ತಿ.';
  }

  @override
  String get photoShowHint => 'ಸುಳಿವು ತೋರಿಸಿ';

  @override
  String get previous => 'ಹಿಂದಿನದು';

  @override
  String profileSpeech(String name) {
    return 'ನಿಮ್ಮ ಪ್ರೊಫೈಲ್, $name. ಇಲ್ಲಿ ಅಕ್ಷರಗಳನ್ನು ದೊಡ್ಡದಾಗಿಸಬಹುದು, ಗಾಢ ಬಣ್ಣಗಳನ್ನು ಬಳಸಬಹುದು, ಓದಿ ಹೇಳುವುದನ್ನು ಆನ್ ಅಥವಾ ಆಫ್ ಮಾಡಬಹುದು ಮತ್ತು ನಿಮ್ಮ ಭಾಷೆಯನ್ನು ಆರಿಸಬಹುದು.';
  }

  @override
  String get profileSubtitle => 'ಅಕ್ಷರ ಗಾತ್ರ ಮತ್ತು ಭಾಷೆ';

  @override
  String get profileTitle => 'ಪ್ರೊಫೈಲ್';

  @override
  String get readAloud => 'ಓದಿ ಹೇಳಿ';

  @override
  String get readAloudHint =>
      'ಕಾರ್ಡ್‌ಗಳು, ಜ್ಞಾಪನೆಗಳು ಮತ್ತು ಸೂಚನೆಗಳನ್ನು ಓದಿ ಹೇಳುತ್ತದೆ';

  @override
  String get readAloudOff =>
      'ಓದಿ ಹೇಳುವುದು ಆಫ್ ಆಗಿದೆ. ಪ್ರೊಫೈಲ್‌ನಲ್ಲಿ ಅದನ್ನು ಆನ್ ಮಾಡಬಹುದು.';

  @override
  String get readAloudOn => 'ಓದಿ ಹೇಳುವುದು ಆನ್ ಆಗಿದೆ.';

  @override
  String get readAloudTooltip => 'ಓದಿ ಹೇಳಿ';

  @override
  String get readScreenAloud => 'ಪರದೆಯನ್ನು ಓದಿ ಹೇಳಿ';

  @override
  String reminderAtSpeech(String message, String time) {
    return '$message. $timeಕ್ಕೆ.';
  }

  @override
  String get reminderSnoozeSpeech =>
      'ಸರಿ. 15 ನಿಮಿಷಗಳ ನಂತರ ಮತ್ತೆ ನೆನಪಿಸುತ್ತೇನೆ.';

  @override
  String reminderSpeech(String text) {
    return 'ಜ್ಞಾಪನೆ. $text';
  }

  @override
  String get reminders15Min => '15 ನಿಮಿಷದಲ್ಲಿ';

  @override
  String get remindersAllSetMessage => 'ಈಗ ಯಾವುದೇ ಜ್ಞಾಪನೆಗಳಿಲ್ಲ.';

  @override
  String get remindersAllSetTitle => 'ಎಲ್ಲವೂ ಸರಿಯಾಗಿದೆ';

  @override
  String get remindersComingUp => 'ಮುಂದೆ ಬರಲಿರುವುದು';

  @override
  String get remindersDoneToday => 'ಇಂದು ಮುಗಿದದ್ದು';

  @override
  String get remindersGotIt => 'ಸರಿ, ತಿಳಿಯಿತು';

  @override
  String get remindersListen => 'ಜ್ಞಾಪನೆಯನ್ನು ಕೇಳಿ';

  @override
  String get remindersLoadErrorTitle => 'ಜ್ಞಾಪನೆಗಳನ್ನು ತೆರೆಯಲು ಆಗಲಿಲ್ಲ';

  @override
  String get remindersMovedLater => 'ನಂತರಕ್ಕೆ ಮುಂದೂಡಲಾಗಿದೆ';

  @override
  String get remindersNoneMessage =>
      'ನಿಮ್ಮ ಆರೈಕೆದಾರರು ನಿಮಗಾಗಿ ಇಲ್ಲಿ ಜ್ಞಾಪನೆಗಳನ್ನು ಹೊಂದಿಸಬಹುದು.';

  @override
  String get remindersNoneTitle => 'ಇನ್ನೂ ಜ್ಞಾಪನೆಗಳಿಲ್ಲ';

  @override
  String get remindersNow => 'ಈಗ';

  @override
  String get remindersSubtitle => 'ಮುಂಬರುವ ಎಚ್ಚರಿಕೆಗಳು';

  @override
  String get remindersTitle => 'ಜ್ಞಾಪನೆಗಳು';

  @override
  String get remove => 'ತೆಗೆಯಿರಿ';

  @override
  String get routineCalling => 'ಕುಟುಂಬಕ್ಕೆ ಕರೆ ಮಾಡುವುದು';

  @override
  String get routineMorning => 'ಬೆಳಗಿನ ದಿನಚರಿ';

  @override
  String get routinePlanting => 'ಹೂವಿನ ಗಿಡ ನೆಡುವುದು';

  @override
  String get routineTea => 'ಚಹಾ ಮಾಡುವುದು';

  @override
  String get routineWalk => 'ನಡಿಗೆಗೆ ಹೋಗುವುದು';

  @override
  String get safeAllowAllTheTime =>
      'ಈ ಆ್ಯಪ್ ಮುಚ್ಚಿದ್ದಾಗಲೂ ನಿಮ್ಮನ್ನು ಸುರಕ್ಷಿತವಾಗಿಡಲು, ಮುಂದಿನ ಪರದೆಯಲ್ಲಿ ಸ್ಥಳಕ್ಕಾಗಿ \"ಯಾವಾಗಲೂ ಅನುಮತಿಸಿ\" ಆರಿಸಿ.';

  @override
  String get safeConsentMessage =>
      'ನೀವು ಹೊರಗೆ ಹೋದಾಗ ನೀವು ಎಲ್ಲಿದ್ದೀರಿ ಎಂದು ತಿಳಿಯಲು ನಿಮ್ಮ ಕುಟುಂಬ ಬಯಸುತ್ತದೆ, ಆಗ ಅಗತ್ಯವಿದ್ದರೆ ಅವರು ಸಹಾಯ ಮಾಡಬಹುದು.';

  @override
  String safeConsentQuestion(String message) {
    return '$message ಇದು ನಿಮಗೆ ಸರಿಯೇ?';
  }

  @override
  String get safeLocationOff =>
      'ಈ ಆ್ಯಪ್‌ಗೆ ಸ್ಥಳ ಆಫ್ ಆಗಿದೆ. ಸೆಟ್ಟಿಂಗ್‌ಗಳಲ್ಲಿ ಅದನ್ನು ಆನ್ ಮಾಡಲು ಆರೈಕೆದಾರರು ಸಹಾಯ ಮಾಡಬಹುದು.';

  @override
  String get safeOneMoreStep => 'ಇನ್ನೊಂದು ಹಂತ';

  @override
  String get safeShareSwitch => 'ನನ್ನ ಸ್ಥಳ ಹಂಚಿಕೊಳ್ಳಿ';

  @override
  String get safeShareSwitchHint =>
      'ನೀವು ಸುರಕ್ಷಿತ ಪ್ರದೇಶದಿಂದ ಹೊರಹೋದರೆ ಕುಟುಂಬಕ್ಕೆ ತಿಳಿಸುತ್ತದೆ';

  @override
  String get safeSharingActive =>
      'ನಿಮ್ಮ ಸ್ಥಳವನ್ನು ಕುಟುಂಬದೊಂದಿಗೆ ಹಂಚಿಕೊಳ್ಳಲಾಗುತ್ತಿದೆ. ಪ್ರೊಫೈಲ್‌ನಲ್ಲಿ ಇದನ್ನು ನಿಲ್ಲಿಸಬಹುದು.';

  @override
  String get safeStayingSafe => 'ಸುರಕ್ಷಿತವಾಗಿರಿ';

  @override
  String get safeYesShare => 'ಹೌದು, ನನ್ನ ಸ್ಥಳ ಹಂಚಿಕೊಳ್ಳಿ';

  @override
  String get save => 'ಉಳಿಸಿ';

  @override
  String get saving => 'ಉಳಿಸಲಾಗುತ್ತಿದೆ…';

  @override
  String scheduleActivitySpeech(String time, String activity) {
    return '$timeಕ್ಕೆ, $activity.';
  }

  @override
  String scheduleDoneSpeech(String activity) {
    return 'ಚೆನ್ನಾಗಿದೆ. $activity ಮುಗಿದಿದೆ ಎಂದು ಗುರುತಿಸಲಾಗಿದೆ.';
  }

  @override
  String get scheduleHelpAsked => 'ಸಹಾಯಕ್ಕಾಗಿ ನಿಮ್ಮ ಆರೈಕೆದಾರರನ್ನು ಕೇಳಲಾಗಿದೆ.';

  @override
  String scheduleLaterSpeech(String activity) {
    return 'ಸರಿ. $activity ಅನ್ನು ಸ್ವಲ್ಪ ಹೊತ್ತಿನ ನಂತರ ಮಾಡೋಣ.';
  }

  @override
  String get scheduleLoadErrorTitle => 'ಇಂದಿನ ಯೋಜನೆಯನ್ನು ತೆರೆಯಲು ಆಗಲಿಲ್ಲ';

  @override
  String scheduleNextIs(String activity, String time) {
    return 'ಮುಂದಿನದು $timeಕ್ಕೆ $activity.';
  }

  @override
  String get scheduleNoneMessage =>
      'ನಿಮ್ಮ ಆರೈಕೆದಾರರು ನಿಮ್ಮ ದೈನಂದಿನ ಚಟುವಟಿಕೆಗಳನ್ನು ಇಲ್ಲಿ ಸೇರಿಸಬಹುದು.';

  @override
  String get scheduleNoneTitle => 'ಇನ್ನೂ ವೇಳಾಪಟ್ಟಿ ಇಲ್ಲ';

  @override
  String get scheduleNothingElse => 'ಇಂದು ಬೇರೆ ಏನೂ ಯೋಜಿಸಿಲ್ಲ.';

  @override
  String get scheduleNothingTodayMessage => 'ವಿಶ್ರಾಂತಿಯ ದಿನವನ್ನು ಆನಂದಿಸಿ.';

  @override
  String get scheduleNothingTodayTitle => 'ಇಂದು ಏನೂ ಯೋಜಿಸಿಲ್ಲ';

  @override
  String get scheduleReadPlan => 'ಇಂದಿನ ಯೋಜನೆಯನ್ನು ಓದಿ ಹೇಳಿ';

  @override
  String get scheduleSubtitle => 'ಇಂದಿನ ಚಟುವಟಿಕೆಗಳು';

  @override
  String get scheduleTitle => 'ದೈನಂದಿನ ವೇಳಾಪಟ್ಟಿ';

  @override
  String scheduleTodayIs(String date, String next) {
    return 'ಇಂದು $date. $next';
  }

  @override
  String get scheduleTodaysActivities => 'ಇಂದಿನ ಚಟುವಟಿಕೆಗಳು';

  @override
  String get sequenceAllInOrder => 'ಎಲ್ಲವೂ ಸರಿಯಾದ ಕ್ರಮದಲ್ಲಿದೆ!';

  @override
  String get sequenceChoose => 'ಇವುಗಳಿಂದ ಆರಿಸಿ';

  @override
  String get sequenceListen => 'ಹಂತಗಳನ್ನು ಕೇಳಿ';

  @override
  String get sequenceLookAtSteps =>
      'ಈ ಹಂತಗಳನ್ನು ನೋಡಿ. ಎಷ್ಟು ಸಮಯ ಬೇಕಾದರೂ ತೆಗೆದುಕೊಳ್ಳಿ.';

  @override
  String get sequenceNotQuite => 'ಸರಿಯಲ್ಲ. ಮುಂದಿನ ಹಂತ ಯಾವುದು?';

  @override
  String get sequenceReady => 'ನಾನು ಸಿದ್ಧ';

  @override
  String get sequenceShowAgain => 'ಹಂತಗಳನ್ನು ಮತ್ತೆ ತೋರಿಸಿ';

  @override
  String sequenceStepSlot(int number) {
    return 'ಹಂತ $number';
  }

  @override
  String sequenceStepSpeech(int number, String step) {
    return 'ಹಂತ $number, $step.';
  }

  @override
  String get sequenceTapFirst => 'ಮೊದಲ ಹಂತವನ್ನು ಒತ್ತಿ.';

  @override
  String get sequenceWhatNext => 'ಹೌದು! ಮುಂದೆ ಏನು?';

  @override
  String get sequenceYourOrder => 'ನಿಮ್ಮ ಕ್ರಮ';

  @override
  String get statusDone => 'ಮುಗಿದಿದೆ';

  @override
  String get statusLater => 'ನಂತರ';

  @override
  String get statusMissed => 'ತಪ್ಪಿಹೋಗಿದೆ';

  @override
  String get statusToDo => 'ಮಾಡಬೇಕಾದದ್ದು';

  @override
  String get stepAddTea => 'ಚಹಾ ಪುಡಿ ಹಾಕಿ';

  @override
  String get stepBath => 'ಸ್ನಾನ ಮಾಡಿ';

  @override
  String get stepBoilWater => 'ನೀರು ಕುದಿಸಿ';

  @override
  String get stepBreakfast => 'ತಿಂಡಿ ತಿನ್ನಿ';

  @override
  String get stepBrushTeeth => 'ಹಲ್ಲುಜ್ಜಿ';

  @override
  String get stepComeHome => 'ಮನೆಗೆ ಹಿಂತಿರುಗಿ';

  @override
  String get stepCoverSoil => 'ಮಣ್ಣಿನಿಂದ ಮುಚ್ಚಿ';

  @override
  String get stepDigHole => 'ಗುಂಡಿ ತೋಡಿ';

  @override
  String get stepDressed => 'ಬಟ್ಟೆ ಧರಿಸಿ';

  @override
  String get stepDrinkWater => 'ಸ್ವಲ್ಪ ನೀರು ಕುಡಿಯಿರಿ';

  @override
  String get stepFillKettle => 'ಕೆಟಲ್‌ಗೆ ನೀರು ತುಂಬಿಸಿ';

  @override
  String get stepFindName => 'ಹೆಸರು ಹುಡುಕಿ';

  @override
  String get stepFlowerBlooms => 'ಹೂವು ಅರಳುತ್ತದೆ';

  @override
  String get stepLockDoor => 'ಬಾಗಿಲು ಬೀಗ ಹಾಕಿ';

  @override
  String get stepPickPhone => 'ಫೋನ್ ಎತ್ತಿಕೊಳ್ಳಿ';

  @override
  String get stepPlaceSeed => 'ಬೀಜ ಇಡಿ';

  @override
  String get stepPourCup => 'ಕಪ್‌ಗೆ ಸುರಿಯಿರಿ';

  @override
  String get stepPressCall => 'ಕರೆ ಒತ್ತಿ';

  @override
  String get stepSayGoodbye => 'ವಿದಾಯ ಹೇಳಿ';

  @override
  String get stepSayHello => 'ನಮಸ್ಕಾರ ಹೇಳಿ';

  @override
  String get stepShoes => 'ಚಪ್ಪಲಿ ಹಾಕಿಕೊಳ್ಳಿ';

  @override
  String get stepSipEnjoy => 'ಸವಿದು ಆನಂದಿಸಿ';

  @override
  String get stepWakeUp => 'ಎದ್ದೇಳಿ';

  @override
  String get stepWalkPark => 'ಉದ್ಯಾನದಲ್ಲಿ ನಡೆಯಿರಿ';

  @override
  String get stepWaterSoil => 'ಮಣ್ಣಿಗೆ ನೀರು ಹಾಕಿ';

  @override
  String get stop => 'ನಿಲ್ಲಿಸಿ';

  @override
  String get strongerColours => 'ಗಾಢ ಬಣ್ಣಗಳು';

  @override
  String get strongerColoursHint => 'ಸುಲಭವಾಗಿ ಓದಲು ಹೆಚ್ಚಿನ ಕಾಂಟ್ರಾಸ್ಟ್';

  @override
  String get darkMode => 'ಡಾರ್ಕ್ ಮೋಡ್';

  @override
  String get darkModeHint => 'ಗಾಢ ಹಿನ್ನೆಲೆ, ರಾತ್ರಿ ಕಣ್ಣಿಗೆ ಹಿತ';

  @override
  String syncFilesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ಫೈಲ್‌ಗಳು ಕಾಯುತ್ತಿವೆ',
      one: '1 ಫೈಲ್ ಕಾಯುತ್ತಿದೆ',
    );
    return '$_temp0';
  }

  @override
  String get syncOffline =>
      'ಆಫ್‌ಲೈನ್. ನಿಮ್ಮ ಬದಲಾವಣೆಗಳು ಈ ಫೋನ್‌ನಲ್ಲಿ ಉಳಿದಿವೆ ಮತ್ತು ಮತ್ತೆ ಆನ್‌ಲೈನ್ ಆದಾಗ ಸಿಂಕ್ ಆಗುತ್ತವೆ.';

  @override
  String get syncSaved => 'ಎಲ್ಲಾ ಬದಲಾವಣೆಗಳನ್ನು ಉಳಿಸಲಾಗಿದೆ.';

  @override
  String syncStillWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count ಫೈಲ್‌ಗಳು ಇನ್ನೂ ಅಪ್‌ಲೋಡ್‌ಗೆ ಕಾಯುತ್ತಿವೆ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಲಾಗುವುದು.',
      one: '1 ಫೈಲ್ ಇನ್ನೂ ಅಪ್‌ಲೋಡ್‌ಗೆ ಕಾಯುತ್ತಿದೆ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಲಾಗುವುದು.',
    );
    return '$_temp0';
  }

  @override
  String get syncSyncing => 'ನಿಮ್ಮ ಬದಲಾವಣೆಗಳನ್ನು ಸಿಂಕ್ ಮಾಡಲಾಗುತ್ತಿದೆ…';

  @override
  String get textSize => 'ಅಕ್ಷರ ಗಾತ್ರ';

  @override
  String get textSizeLarge => 'ದೊಡ್ಡದು';

  @override
  String get textSizeLargest => 'ಅತಿ ದೊಡ್ಡದು';

  @override
  String get textSizeNormal => 'ಸಾಮಾನ್ಯ';

  @override
  String get thankYou => 'ಧನ್ಯವಾದಗಳು.';

  @override
  String get today => 'ಇಂದು';

  @override
  String get toggleLargerText => 'ದೊಡ್ಡ ಅಕ್ಷರಗಳು';

  @override
  String get yesterday => 'ನಿನ್ನೆ';

  @override
  String get healthTitle => 'ನಿದ್ರೆ ಮತ್ತು ಚಟುವಟಿಕೆ';

  @override
  String get healthIntro =>
      'ನಿಮ್ಮ ವಾಚ್ ಅಥವಾ ಬ್ಯಾಂಡ್‌ನಿಂದ ನಿದ್ರೆ ಮತ್ತು ಹೆಜ್ಜೆಗಳನ್ನು ನಿಮ್ಮ ಕುಟುಂಬದೊಂದಿಗೆ ಹಂಚಿಕೊಳ್ಳಿ. ನಿಮ್ಮ ವಾಚ್ ಆ್ಯಪ್ (ಉದಾ. Fitbit, Samsung Health ಅಥವಾ Zepp) Health Connect‌ಗೆ ಉಳಿಸಬೇಕು.';

  @override
  String get healthConnect => 'ಸಂಪರ್ಕಿಸಿ';

  @override
  String get healthInstall => 'Health Connect ಸ್ಥಾಪಿಸಿ';

  @override
  String get healthUnsupported =>
      'ಇದು Health Connect ಇರುವ Android ಫೋನ್‌ಗಳಲ್ಲಿ ಕೆಲಸ ಮಾಡುತ್ತದೆ.';

  @override
  String get healthUpdateNow => 'ಈಗ ನವೀಕರಿಸಿ';

  @override
  String get healthStop => 'ಹಂಚಿಕೆ ನಿಲ್ಲಿಸಿ';

  @override
  String healthLastUpdated(String time) {
    return 'ಕೊನೆಯ ನವೀಕರಣ $time';
  }

  @override
  String healthLastNight(String duration) {
    return 'ನಿನ್ನೆ ರಾತ್ರಿ: $duration ನಿದ್ರೆ';
  }

  @override
  String healthStepsToday(String steps) {
    return 'ಇಂದು: $steps ಹೆಜ್ಜೆಗಳು';
  }

  @override
  String get healthNoDataYet =>
      'ಇನ್ನೂ ನಿದ್ರೆ ಅಥವಾ ಹೆಜ್ಜೆಗಳು ಸಿಕ್ಕಿಲ್ಲ. ವಾಚ್ ಧರಿಸಿ, ಅದರ ಆ್ಯಪ್ Health Connect‌ಗೆ ಉಳಿಸುತ್ತಿದೆಯೇ ಎಂದು ನೋಡಿ.';

  @override
  String get healthNotAllowed =>
      'ಅನುಮತಿ ಸಿಗಲಿಲ್ಲ. ಮತ್ತೆ ಸಂಪರ್ಕಿಸಿ ಒತ್ತಿ, Health Connect‌ನಲ್ಲಿ ಸ್ವಿಚ್‌ಗಳನ್ನು ಆನ್ ಮಾಡಿ.';

  @override
  String get healthSyncFailed =>
      'ಈಗ ನವೀಕರಿಸಲಾಗಲಿಲ್ಲ. ನಂತರ ಮತ್ತೆ ಪ್ರಯತ್ನಿಸುತ್ತದೆ.';

  @override
  String get healthStopped =>
      'ಹಂಚಿಕೆ ನಿಲ್ಲಿಸಲಾಗಿದೆ. ಪೂರ್ಣವಾಗಿ ತೆಗೆದುಹಾಕಲು Health Connect ಸೆಟ್ಟಿಂಗ್‌ಗಳನ್ನು ತೆರೆಯಿರಿ.';

  @override
  String get sleepCardTitle => 'ನೀವು ಹೇಗಿದ್ದೀರಿ';

  @override
  String sleepLastNight(String duration) {
    return 'ನೀವು ನಿನ್ನೆ ರಾತ್ರಿ $duration ನಿದ್ರಿಸಿದ್ದೀರಿ';
  }

  @override
  String sleepDuration(int hours, int minutes) {
    return '$hours ಗಂಟೆ $minutes ನಿಮಿಷ';
  }

  @override
  String get sleepLevelGood => 'ಉತ್ತಮ ನಿದ್ರೆ';

  @override
  String get sleepLevelSlightlyLow => 'ಎಂದಿಗಿಂತ ಸ್ವಲ್ಪ ಕಡಿಮೆ ನಿದ್ರೆ';

  @override
  String get sleepLevelLow => 'ಎಂದಿಗಿಂತ ಕಡಿಮೆ ನಿದ್ರೆ';

  @override
  String get sleepLevelVeryLow => 'ಎಂದಿಗಿಂತ ತುಂಬಾ ಕಡಿಮೆ ನಿದ್ರೆ';

  @override
  String get sleepTipGood => 'ಚೆನ್ನಾಗಿದೆ. ನಿಮ್ಮ ಎಂದಿನ ಸಮಯಕ್ಕೆ ಮಲಗಿ.';

  @override
  String get sleepTipLow =>
      'ಇಂದು ಸ್ವಲ್ಪ ವಿಶ್ರಾಂತಿ ಪಡೆಯಿರಿ, ಮತ್ತು ಎಂದಿನ ಸಮಯಕ್ಕೆ ಮಲಗಿ.';

  @override
  String sleepUsual(String duration) {
    return 'ನೀವು ಸಾಮಾನ್ಯವಾಗಿ $duration ನಿದ್ರಿಸುತ್ತೀರಿ';
  }

  @override
  String get sleepWeek => 'ಈ ವಾರದ ನಿಮ್ಮ ನಿದ್ರೆ';

  @override
  String get sleepNoNightYet =>
      'ನಿನ್ನೆ ರಾತ್ರಿಯ ನಿದ್ರೆ ಇನ್ನೂ ಬಂದಿಲ್ಲ. ನವೀಕರಿಸಲು ನಿಮ್ಮ ಬ್ಯಾಂಡ್ ಆ್ಯಪ್ ತೆರೆಯಿರಿ.';

  @override
  String get sleepReadAloud => 'ನನ್ನ ನಿದ್ರೆಯನ್ನು ಓದಿ ಹೇಳಿ';

  @override
  String get healthMoreTitle => 'ನಿಮ್ಮ ಬ್ಯಾಂಡ್‌ನಿಂದ ಇನ್ನಷ್ಟು ಹಂಚಿಕೊಳ್ಳಿ';

  @override
  String get healthMoreBody =>
      'ನಿಮ್ಮ ಬ್ಯಾಂಡ್ ಹೃದಯ ಬಡಿತ, ರಕ್ತದ ಆಮ್ಲಜನಕ, ಕ್ಯಾಲೊರಿಗಳು ಮತ್ತು ಇನ್ನಷ್ಟನ್ನು ಹಂಚಿಕೊಳ್ಳಬಹುದು, ಮತ್ತು ಪ್ರತಿ ಗಂಟೆ ತಾನಾಗಿಯೇ ನವೀಕರಿಸುತ್ತದೆ.';

  @override
  String get healthMoreAllow => 'ಅನುಮತಿಸಿ';

  @override
  String get healthMoreLater => 'ಈಗ ಬೇಡ';

  @override
  String get genderLabel => 'ಲಿಂಗ';

  @override
  String get genderFemale => 'ಮಹಿಳೆ';

  @override
  String get genderMale => 'ಪುರುಷ';

  @override
  String get genderOther => 'ಇತರೆ';

  @override
  String get genderNotSaid => 'ಹೇಳಲು ಇಷ್ಟವಿಲ್ಲ';

  @override
  String get aboutMeTitle => 'ನನ್ನ ಬಗ್ಗೆ';

  @override
  String get aboutMeIntro =>
      'ಇತರರು ನನ್ನನ್ನು ಅರಿತು ಆರೈಕೆ ಮಾಡಲು ಸಹಾಯವಾಗುವ ವಿಷಯಗಳು. ಇಷ್ಟವಾದುದನ್ನು ಮಾತ್ರ ತುಂಬಿರಿ.';

  @override
  String get aboutMeEdit => 'ನನ್ನ ಬಗ್ಗೆ ಬದಲಿಸಿ';

  @override
  String get aboutMeEmpty =>
      'ಇನ್ನೂ ಏನೂ ಸೇರಿಸಿಲ್ಲ. ನಿಮ್ಮ ಬಗ್ಗೆ ಹೇಳಲು ಬದಲಿಸಿ ಒತ್ತಿ.';

  @override
  String get aboutMeSaved => 'ಉಳಿಸಲಾಗಿದೆ.';

  @override
  String get aboutMeSave => 'ಉಳಿಸಿ';

  @override
  String get aboutMeCancel => 'ರದ್ದು';

  @override
  String get aboutHometown => 'ನಾನು ಬೆಳೆದ ಊರು';

  @override
  String get aboutLanguages => 'ನಾನು ಮಾತನಾಡುವ ಭಾಷೆಗಳು';

  @override
  String get aboutWork => 'ನಾನು ಮಾಡಿದ ಕೆಲಸ';

  @override
  String get aboutFamily => 'ನನಗೆ ಮುಖ್ಯವಾದವರು';

  @override
  String get aboutInterests => 'ನನಗೆ ಇಷ್ಟವಾದ ಕೆಲಸಗಳು';

  @override
  String get aboutMusic => 'ನನಗೆ ಇಷ್ಟವಾದ ಸಂಗೀತ';

  @override
  String get aboutFood => 'ನನಗೆ ಇಷ್ಟವಾದ ಊಟ ಮತ್ತು ಪಾನೀಯ';

  @override
  String get aboutRoutine => 'ನನ್ನ ದಿನಚರಿ';

  @override
  String get aboutCalms => 'ನಾನು ಬೇಸರದಲ್ಲಿದ್ದಾಗ ಸಹಾಯವಾಗುವುದು';

  @override
  String get aboutUpsets => 'ನನಗೆ ಚಿಂತೆ ಅಥವಾ ಬೇಸರ ತರುವುದು';

  @override
  String get aboutFaith => 'ನಂಬಿಕೆ ಮತ್ತು ಹಬ್ಬಗಳು';

  @override
  String get aboutOther => 'ಇನ್ನೇನಾದರೂ';

  @override
  String get addOnsTitle => 'ಹೆಚ್ಚುವರಿ ಸೌಲಭ್ಯಗಳು';

  @override
  String get addOnsIntro =>
      'ವಾಚ್ ಅಥವಾ ಟ್ಯಾಗ್‌ನಂತಹ ಸಾಧನ ಬಳಸುವ ಸೌಲಭ್ಯಗಳು. ನಿಮ್ಮ ಬಳಿ ಇರುವುದನ್ನು ಮಾತ್ರ ಆನ್ ಮಾಡಿ.';

  @override
  String get addOnWatchTitle => 'ವಾಚ್ ಅಥವಾ ಬ್ಯಾಂಡ್';

  @override
  String get addOnWatchDesc => 'ನಿಮ್ಮ ವಾಚ್‌ನಿಂದ ನಿದ್ರೆ ಮತ್ತು ಹೆಜ್ಜೆಗಳು';

  @override
  String get addOnNfcTitle => 'ಟ್ಯಾಗ್ ಸ್ಪರ್ಶ';

  @override
  String get addOnNfcDesc =>
      'ಔಷಧ, ಸಂದೇಶ, ಸಂಗೀತ ಅಥವಾ ಸಹಾಯಕ್ಕಾಗಿ ಫೋನನ್ನು ಟ್ಯಾಗ್‌ಗೆ ತಾಗಿಸಿ';

  @override
  String get settingsTitle => 'ಸೆಟ್ಟಿಂಗ್‌ಗಳು';

  @override
  String get nfcReady => 'ಸಿದ್ಧ. ಫೋನನ್ನು ಟ್ಯಾಗ್ ಹತ್ತಿರ ಹಿಡಿಯಿರಿ.';

  @override
  String get nfcOff => 'NFC ಆಫ್ ಆಗಿದೆ. ಫೋನ್ ಸೆಟ್ಟಿಂಗ್‌ಗಳಲ್ಲಿ ಆನ್ ಮಾಡಿ.';

  @override
  String get nfcUnsupported => 'ಈ ಫೋನ್ ಟ್ಯಾಗ್ ಓದಲಾರದು.';

  @override
  String nfcTagsSetUp(int count) {
    return '$count ಟ್ಯಾಗ್‌ಗಳು ಸಿದ್ಧ';
  }

  @override
  String get nfcUnknownTag =>
      'ಈ ಟ್ಯಾಗ್ ಇನ್ನೂ ಸಿದ್ಧವಾಗಿಲ್ಲ. ನಿಮ್ಮ ಕುಟುಂಬದವರನ್ನು ಕೇಳಿ.';

  @override
  String get nfcMedTitle => 'ಔಷಧ';

  @override
  String nfcMedTake(String name) {
    return '$name ತೆಗೆದುಕೊಳ್ಳುವ ಸಮಯ';
  }

  @override
  String get nfcMedTookIt => 'ತೆಗೆದುಕೊಂಡೆ';

  @override
  String get nfcMedNotNow => 'ಈಗ ಬೇಡ';

  @override
  String get nfcMedLogged => 'ಒಳ್ಳೆಯದು. ನಾನು ಗುರುತಿಸಿಕೊಂಡೆ.';

  @override
  String nfcMedAlreadyTaken(String time) {
    return 'ನೀವು ಇದನ್ನು ಈಗಾಗಲೇ $time ಕ್ಕೆ ತೆಗೆದುಕೊಂಡಿದ್ದೀರಿ. ದಯವಿಟ್ಟು ಈಗ ಮತ್ತೆ ತೆಗೆದುಕೊಳ್ಳಬೇಡಿ.';
  }

  @override
  String get nfcVoiceTitle => 'ನಿಮಗಾಗಿ ಒಂದು ಸಂದೇಶ';

  @override
  String get nfcPlay => 'ಮತ್ತೆ ಕೇಳಿ';

  @override
  String get nfcTextTitle => 'ನಿಮಗಾಗಿ ಒಂದು ಟಿಪ್ಪಣಿ';

  @override
  String get nfcReadAloud => 'ಓದಿ ಹೇಳಿ';

  @override
  String get nfcMusicTitle => 'ನಿಮ್ಮ ಸಂಗೀತ';

  @override
  String get nfcOpenMusic => 'ಸಂಗೀತ ಹಾಕಿ';

  @override
  String get nfcEmergencyTitle => 'ಸಹಾಯ ಬೇಕಾದರೆ';

  @override
  String nfcCallName(String name) {
    return '$name ಗೆ ಕರೆ ಮಾಡಿ';
  }

  @override
  String get nfcCall112 => '112 ಗೆ ಕರೆ ಮಾಡಿ';

  @override
  String get nfcClose => 'ಮುಚ್ಚಿ';
}
