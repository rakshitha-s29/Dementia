import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_kn.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('kn')
  ];

  /// No description provided for @ageValue.
  ///
  /// In en, this message translates to:
  /// **'Age {age}'**
  String ageValue(int age);

  /// No description provided for @askForHelp.
  ///
  /// In en, this message translates to:
  /// **'Ask for Help'**
  String get askForHelp;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @categoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get categoryAll;

  /// No description provided for @categoryCarer.
  ///
  /// In en, this message translates to:
  /// **'Carer'**
  String get categoryCarer;

  /// No description provided for @categoryDoctor.
  ///
  /// In en, this message translates to:
  /// **'Doctor'**
  String get categoryDoctor;

  /// No description provided for @categoryFamily.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get categoryFamily;

  /// No description provided for @categoryFriend.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get categoryFriend;

  /// No description provided for @categoryNeighbour.
  ///
  /// In en, this message translates to:
  /// **'Neighbour'**
  String get categoryNeighbour;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @checkConnection.
  ///
  /// In en, this message translates to:
  /// **'Please check the internet connection and try again.'**
  String get checkConnection;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @couldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save that just now. Please try again.'**
  String get couldNotSave;

  /// No description provided for @differenceAllFound.
  ///
  /// In en, this message translates to:
  /// **'You found them all!'**
  String get differenceAllFound;

  /// No description provided for @differenceCount.
  ///
  /// In en, this message translates to:
  /// **'{found} of {total} differences found'**
  String differenceCount(int found, int total);

  /// No description provided for @differenceFoundSuffix.
  ///
  /// In en, this message translates to:
  /// **'{item}, found'**
  String differenceFoundSuffix(String item);

  /// No description provided for @differenceMoreToFind.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Well spotted! 1 more to find.} other{Well spotted! {count} more to find.}}'**
  String differenceMoreToFind(int count);

  /// No description provided for @differencePicture1.
  ///
  /// In en, this message translates to:
  /// **'Picture 1'**
  String get differencePicture1;

  /// No description provided for @differencePicture2.
  ///
  /// In en, this message translates to:
  /// **'Picture 2 — what changed?'**
  String get differencePicture2;

  /// No description provided for @differenceSame.
  ///
  /// In en, this message translates to:
  /// **'That one is the same in both pictures. Keep looking.'**
  String get differenceSame;

  /// No description provided for @differenceStart.
  ///
  /// In en, this message translates to:
  /// **'Tap the things that are different in the second picture.'**
  String get differenceStart;

  /// No description provided for @friend.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get friend;

  /// No description provided for @gameAllForToday.
  ///
  /// In en, this message translates to:
  /// **'That is all the games for today. Well done!'**
  String get gameAllForToday;

  /// No description provided for @gameBackToGames.
  ///
  /// In en, this message translates to:
  /// **'Back to Games'**
  String get gameBackToGames;

  /// No description provided for @gameBreakBody.
  ///
  /// In en, this message translates to:
  /// **'That is perfectly fine. What would you like to do?'**
  String get gameBreakBody;

  /// No description provided for @gameBreakTitle.
  ///
  /// In en, this message translates to:
  /// **'Taking a Break'**
  String get gameBreakTitle;

  /// No description provided for @gameDifferenceInstructions.
  ///
  /// In en, this message translates to:
  /// **'Look at the two pictures. Some things in the second picture are different. Tap the things that changed. Take your time. There is no rush.'**
  String get gameDifferenceInstructions;

  /// No description provided for @gameDifferenceShort.
  ///
  /// In en, this message translates to:
  /// **'Spot what changed between two pictures.'**
  String get gameDifferenceShort;

  /// No description provided for @gameDifferenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Find the Difference'**
  String get gameDifferenceTitle;

  /// No description provided for @gameFeelTired.
  ///
  /// In en, this message translates to:
  /// **'I Feel Tired'**
  String get gameFeelTired;

  /// No description provided for @gameFinishedSpeech.
  ///
  /// In en, this message translates to:
  /// **'Well done. You finished {game}.'**
  String gameFinishedSpeech(String game);

  /// No description provided for @gameHowToPlay.
  ///
  /// In en, this message translates to:
  /// **'How to Play'**
  String get gameHowToPlay;

  /// No description provided for @gameKeepPlaying.
  ///
  /// In en, this message translates to:
  /// **'Keep Playing'**
  String get gameKeepPlaying;

  /// No description provided for @gameMatchingInstructions.
  ///
  /// In en, this message translates to:
  /// **'Tap a card to turn it over. Then tap another card. If the two pictures are the same, they stay open. Take your time. There is no rush.'**
  String get gameMatchingInstructions;

  /// No description provided for @gameMatchingShort.
  ///
  /// In en, this message translates to:
  /// **'Turn over cards to find matching pairs.'**
  String get gameMatchingShort;

  /// No description provided for @gameMatchingTitle.
  ///
  /// In en, this message translates to:
  /// **'Matching Cards'**
  String get gameMatchingTitle;

  /// No description provided for @gameNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'Please go back and choose a game from the list.'**
  String get gameNotFoundMessage;

  /// No description provided for @gameNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Game Not Found'**
  String get gameNotFoundTitle;

  /// No description provided for @gameNotMedical.
  ///
  /// In en, this message translates to:
  /// **'Games are for enjoyment and gentle practice. They are not a medical test.'**
  String get gameNotMedical;

  /// No description provided for @gameNotSaved.
  ///
  /// In en, this message translates to:
  /// **'This game could not be saved right now.'**
  String get gameNotSaved;

  /// No description provided for @gamePlayAgain.
  ///
  /// In en, this message translates to:
  /// **'Play Again'**
  String get gamePlayAgain;

  /// No description provided for @gamePlayedAllToday.
  ///
  /// In en, this message translates to:
  /// **'You have played all of today’s games. You can play again tomorrow.'**
  String get gamePlayedAllToday;

  /// No description provided for @gamePlayedLessThanMinute.
  ///
  /// In en, this message translates to:
  /// **'You played for less than a minute.'**
  String get gamePlayedLessThanMinute;

  /// No description provided for @gamePlayedMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{You played for about 1 minute.} other{You played for about {minutes} minutes.}}'**
  String gamePlayedMinutes(int minutes);

  /// No description provided for @gameRestWell.
  ///
  /// In en, this message translates to:
  /// **'Rest well. You can play again another time.'**
  String get gameRestWell;

  /// No description provided for @gameSequenceInstructions.
  ///
  /// In en, this message translates to:
  /// **'First, look at the steps in order. When you are ready, tap the steps one by one in the same order. Take your time. There is no rush.'**
  String get gameSequenceInstructions;

  /// No description provided for @gameSequenceShort.
  ///
  /// In en, this message translates to:
  /// **'Put everyday steps in the right order.'**
  String get gameSequenceShort;

  /// No description provided for @gameSequenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Sequence & Remember'**
  String get gameSequenceTitle;

  /// No description provided for @gameStopForNow.
  ///
  /// In en, this message translates to:
  /// **'Stop for Now'**
  String get gameStopForNow;

  /// No description provided for @gameTakeBreak.
  ///
  /// In en, this message translates to:
  /// **'Take a Break'**
  String get gameTakeBreak;

  /// No description provided for @gameTimeToRest.
  ///
  /// In en, this message translates to:
  /// **'Time to Rest'**
  String get gameTimeToRest;

  /// No description provided for @gameWellDone.
  ///
  /// In en, this message translates to:
  /// **'Well Done!'**
  String get gameWellDone;

  /// No description provided for @gameYouFinished.
  ///
  /// In en, this message translates to:
  /// **'You finished {game}.'**
  String gameYouFinished(String game);

  /// No description provided for @gamesAllDoneToday.
  ///
  /// In en, this message translates to:
  /// **'All done for today'**
  String get gamesAllDoneToday;

  /// No description provided for @gamesAllPlayed.
  ///
  /// In en, this message translates to:
  /// **'You have played all of today\'s games. Time to rest.'**
  String get gamesAllPlayed;

  /// No description provided for @gamesCanPlayMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You can play 1 more game today.} other{You can play {count} more games today.}}'**
  String gamesCanPlayMore(int count);

  /// No description provided for @gamesChooseLevel.
  ///
  /// In en, this message translates to:
  /// **'Choose a Level'**
  String get gamesChooseLevel;

  /// No description provided for @gamesGoodChoices.
  ///
  /// In en, this message translates to:
  /// **'{correct} good choices in {attempts} tries'**
  String gamesGoodChoices(int correct, int attempts);

  /// No description provided for @gamesNotMedical.
  ///
  /// In en, this message translates to:
  /// **'These games are for enjoyment and gentle practice. They are not a medical test.'**
  String get gamesNotMedical;

  /// No description provided for @gamesPlayGame.
  ///
  /// In en, this message translates to:
  /// **'Play {game}'**
  String gamesPlayGame(String game);

  /// No description provided for @gamesPlayGameLevel.
  ///
  /// In en, this message translates to:
  /// **'Play {game} ({level})'**
  String gamesPlayGameLevel(String game, String level);

  /// No description provided for @gamesReadSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Read suggestion aloud'**
  String get gamesReadSuggestion;

  /// No description provided for @gamesRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent Games'**
  String get gamesRecent;

  /// No description provided for @gamesRestTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Lovely effort. Time to rest — you can play again tomorrow.'**
  String get gamesRestTomorrow;

  /// No description provided for @gamesShort.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get gamesShort;

  /// No description provided for @gamesSpeech.
  ///
  /// In en, this message translates to:
  /// **'Games. Choose Easy, Medium or Harder, then tap Play on a game. The games are {games}. {allowance} These games are for fun, not a medical test.'**
  String gamesSpeech(String games, String allowance);

  /// No description provided for @gamesStoppedEarly.
  ///
  /// In en, this message translates to:
  /// **'Stopped early'**
  String get gamesStoppedEarly;

  /// No description provided for @gamesStoppedTired.
  ///
  /// In en, this message translates to:
  /// **'Stopped — felt tired'**
  String get gamesStoppedTired;

  /// No description provided for @gamesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Gentle daily puzzles'**
  String get gamesSubtitle;

  /// No description provided for @gamesSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested for You'**
  String get gamesSuggested;

  /// No description provided for @gamesTimeForRest.
  ///
  /// In en, this message translates to:
  /// **'Time for a Rest'**
  String get gamesTimeForRest;

  /// No description provided for @gamesTitle.
  ///
  /// In en, this message translates to:
  /// **'Cognitive Games'**
  String get gamesTitle;

  /// No description provided for @gamesTodayCount.
  ///
  /// In en, this message translates to:
  /// **'Games today: {played} of {limit}'**
  String gamesTodayCount(int played, int limit);

  /// No description provided for @greeting.
  ///
  /// In en, this message translates to:
  /// **'Good Day'**
  String get greeting;

  /// No description provided for @greetingNamed.
  ///
  /// In en, this message translates to:
  /// **'Good Day, {name}'**
  String greetingNamed(String name);

  /// No description provided for @helpCallEmergencyBody.
  ///
  /// In en, this message translates to:
  /// **'This will call {number} for an ambulance, police, or fire help.'**
  String helpCallEmergencyBody(String number);

  /// No description provided for @helpCallEmergencyTitle.
  ///
  /// In en, this message translates to:
  /// **'Call Emergency Services?'**
  String get helpCallEmergencyTitle;

  /// No description provided for @helpCallName.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String helpCallName(String name);

  /// No description provided for @helpDialFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the phone. Please dial {number}.'**
  String helpDialFailed(String number);

  /// No description provided for @helpEmergencyServices.
  ///
  /// In en, this message translates to:
  /// **'Emergency Services ({number})'**
  String helpEmergencyServices(String number);

  /// No description provided for @helpGoBack.
  ///
  /// In en, this message translates to:
  /// **'No, Go Back'**
  String get helpGoBack;

  /// No description provided for @helpMyContact.
  ///
  /// In en, this message translates to:
  /// **'My Contact'**
  String get helpMyContact;

  /// No description provided for @helpNoNumber.
  ///
  /// In en, this message translates to:
  /// **'No emergency phone number has been saved yet. Ask your caregiver to add one.'**
  String get helpNoNumber;

  /// No description provided for @helpQueued.
  ///
  /// In en, this message translates to:
  /// **'Your message will reach your caregiver once the phone is online. If it is urgent, please use the Call button.'**
  String get helpQueued;

  /// No description provided for @helpSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the message right now. Please use the Call button.'**
  String get helpSendFailed;

  /// No description provided for @helpSent.
  ///
  /// In en, this message translates to:
  /// **'Your caregiver has been told. Help is on the way.'**
  String get helpSent;

  /// No description provided for @helpSpeechNoContact.
  ///
  /// In en, this message translates to:
  /// **'You are safe. Tap Tell My Caregiver to send a message for help.'**
  String get helpSpeechNoContact;

  /// No description provided for @helpSpeechWithContact.
  ///
  /// In en, this message translates to:
  /// **'You are safe. Tap the big green button to call {name}. Or tap Tell My Caregiver to send a message for help.'**
  String helpSpeechWithContact(String name);

  /// No description provided for @helpStayCalm.
  ///
  /// In en, this message translates to:
  /// **'Stay calm. Help is one tap away.'**
  String get helpStayCalm;

  /// No description provided for @helpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Call caregiver or doctor'**
  String get helpSubtitle;

  /// No description provided for @helpTellCaregiver.
  ///
  /// In en, this message translates to:
  /// **'Tell My Caregiver I Need Help'**
  String get helpTellCaregiver;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & Emergency'**
  String get helpTitle;

  /// No description provided for @helpUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach your caregiver from the app. Please use the Call button.'**
  String get helpUnreachable;

  /// No description provided for @helpYesCall.
  ///
  /// In en, this message translates to:
  /// **'Yes, Call {number}'**
  String helpYesCall(String number);

  /// No description provided for @homeSpeech.
  ///
  /// In en, this message translates to:
  /// **'{greeting} Today is {date}. Tap a large button to open Memory Lane, My People, My Journal, Cognitive Games, Daily Schedule, Reminders, Profile, or Help and Emergency.'**
  String homeSpeech(String greeting, String date);

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'My Home'**
  String get homeTitle;

  /// No description provided for @iNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'I Need Help'**
  String get iNeedHelp;

  /// No description provided for @itemBicycle.
  ///
  /// In en, this message translates to:
  /// **'Bicycle'**
  String get itemBicycle;

  /// No description provided for @itemBook.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get itemBook;

  /// No description provided for @itemCake.
  ///
  /// In en, this message translates to:
  /// **'Cake'**
  String get itemCake;

  /// No description provided for @itemCar.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get itemCar;

  /// No description provided for @itemChair.
  ///
  /// In en, this message translates to:
  /// **'Chair'**
  String get itemChair;

  /// No description provided for @itemClock.
  ///
  /// In en, this message translates to:
  /// **'Clock'**
  String get itemClock;

  /// No description provided for @itemDog.
  ///
  /// In en, this message translates to:
  /// **'Dog'**
  String get itemDog;

  /// No description provided for @itemFlower.
  ///
  /// In en, this message translates to:
  /// **'Flower'**
  String get itemFlower;

  /// No description provided for @itemHeart.
  ///
  /// In en, this message translates to:
  /// **'Heart'**
  String get itemHeart;

  /// No description provided for @itemHouse.
  ///
  /// In en, this message translates to:
  /// **'House'**
  String get itemHouse;

  /// No description provided for @itemKey.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get itemKey;

  /// No description provided for @itemLeaf.
  ///
  /// In en, this message translates to:
  /// **'Leaf'**
  String get itemLeaf;

  /// No description provided for @itemMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get itemMusic;

  /// No description provided for @itemPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get itemPhone;

  /// No description provided for @itemStar.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get itemStar;

  /// No description provided for @itemSun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get itemSun;

  /// No description provided for @itemTeaCup.
  ///
  /// In en, this message translates to:
  /// **'Tea Cup'**
  String get itemTeaCup;

  /// No description provided for @itemUmbrella.
  ///
  /// In en, this message translates to:
  /// **'Umbrella'**
  String get itemUmbrella;

  /// No description provided for @journalAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add a photo'**
  String get journalAddPhoto;

  /// No description provided for @journalChangeEntry.
  ///
  /// In en, this message translates to:
  /// **'Change Entry'**
  String get journalChangeEntry;

  /// No description provided for @journalChoosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose from My Photos'**
  String get journalChoosePhoto;

  /// No description provided for @journalEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Write your first thought below. Only you and your caregiver can see it.'**
  String get journalEmptyMessage;

  /// No description provided for @journalEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Journal Is Empty'**
  String get journalEmptyTitle;

  /// No description provided for @journalEntryOptions.
  ///
  /// In en, this message translates to:
  /// **'Entry options'**
  String get journalEntryOptions;

  /// No description provided for @journalFromCaregiver.
  ///
  /// In en, this message translates to:
  /// **'From your caregiver'**
  String get journalFromCaregiver;

  /// No description provided for @journalHint.
  ///
  /// In en, this message translates to:
  /// **'Write a thought…'**
  String get journalHint;

  /// No description provided for @journalHowTo.
  ///
  /// In en, this message translates to:
  /// **'How to use My Journal'**
  String get journalHowTo;

  /// No description provided for @journalLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could Not Load Your Journal'**
  String get journalLoadErrorTitle;

  /// No description provided for @journalMicPermission.
  ///
  /// In en, this message translates to:
  /// **'Please allow the microphone to record a voice note.'**
  String get journalMicPermission;

  /// No description provided for @journalNotReadyMessage.
  ///
  /// In en, this message translates to:
  /// **'Your journal will be available once your caregiver finishes setting up your profile.'**
  String get journalNotReadyMessage;

  /// No description provided for @journalNotReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Journal Not Ready Yet'**
  String get journalNotReadyTitle;

  /// No description provided for @journalNothingToSave.
  ///
  /// In en, this message translates to:
  /// **'Write something, add a photo, or record your voice first.'**
  String get journalNothingToSave;

  /// No description provided for @journalPhotoAdded.
  ///
  /// In en, this message translates to:
  /// **'Photo added'**
  String get journalPhotoAdded;

  /// No description provided for @journalPhotoError.
  ///
  /// In en, this message translates to:
  /// **'Could not open photos. Please check the app permissions.'**
  String get journalPhotoError;

  /// No description provided for @journalPlayError.
  ///
  /// In en, this message translates to:
  /// **'Could not play this voice note.'**
  String get journalPlayError;

  /// No description provided for @journalPlayVoice.
  ///
  /// In en, this message translates to:
  /// **'Play Voice Note'**
  String get journalPlayVoice;

  /// No description provided for @journalPlayVoiceDuration.
  ///
  /// In en, this message translates to:
  /// **'Play Voice Note ({duration})'**
  String journalPlayVoiceDuration(String duration);

  /// No description provided for @journalQueuedUpload.
  ///
  /// In en, this message translates to:
  /// **'Saved. It will upload to your family when the phone is back online.'**
  String get journalQueuedUpload;

  /// No description provided for @journalRecordSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save the recording.'**
  String get journalRecordSaveError;

  /// No description provided for @journalRecordStartError.
  ///
  /// In en, this message translates to:
  /// **'Could not start recording on this device.'**
  String get journalRecordStartError;

  /// No description provided for @journalRecordVoice.
  ///
  /// In en, this message translates to:
  /// **'Record your voice'**
  String get journalRecordVoice;

  /// No description provided for @journalRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording… tap the red button to stop'**
  String get journalRecording;

  /// No description provided for @journalRemoveError.
  ///
  /// In en, this message translates to:
  /// **'Could not remove this entry.'**
  String get journalRemoveError;

  /// No description provided for @journalRemoveMessage.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from your journal.'**
  String get journalRemoveMessage;

  /// No description provided for @journalRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get journalRemovePhoto;

  /// No description provided for @journalRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove This Entry?'**
  String get journalRemoveTitle;

  /// No description provided for @journalRemoveVoice.
  ///
  /// In en, this message translates to:
  /// **'Remove voice note'**
  String get journalRemoveVoice;

  /// No description provided for @journalRemoved.
  ///
  /// In en, this message translates to:
  /// **'Entry removed.'**
  String get journalRemoved;

  /// No description provided for @journalSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save this entry. Please try again.'**
  String get journalSaveError;

  /// No description provided for @journalSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to your journal.'**
  String get journalSaved;

  /// No description provided for @journalSavedOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone.'**
  String get journalSavedOnPhone;

  /// No description provided for @journalSpeech.
  ///
  /// In en, this message translates to:
  /// **'My Journal. Write a thought in the box at the bottom, add a photo with the picture button, or tap the microphone to record your voice. Then tap Save.'**
  String get journalSpeech;

  /// No description provided for @journalStopRecording.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get journalStopRecording;

  /// No description provided for @journalTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a Photo'**
  String get journalTakePhoto;

  /// No description provided for @journalUpdateError.
  ///
  /// In en, this message translates to:
  /// **'Could not change this entry.'**
  String get journalUpdateError;

  /// No description provided for @journalUpdated.
  ///
  /// In en, this message translates to:
  /// **'Entry updated.'**
  String get journalUpdated;

  /// No description provided for @journalVoiceChip.
  ///
  /// In en, this message translates to:
  /// **'Voice note {duration}'**
  String journalVoiceChip(String duration);

  /// No description provided for @journalVoiceElsewhere.
  ///
  /// In en, this message translates to:
  /// **'This voice note is saved on another phone.'**
  String get journalVoiceElsewhere;

  /// No description provided for @keepIt.
  ///
  /// In en, this message translates to:
  /// **'Keep It'**
  String get keepIt;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSyncLater.
  ///
  /// In en, this message translates to:
  /// **'Language changed on this phone. It will sync later.'**
  String get languageSyncLater;

  /// No description provided for @levelEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get levelEasy;

  /// No description provided for @levelHarder.
  ///
  /// In en, this message translates to:
  /// **'Harder'**
  String get levelHarder;

  /// No description provided for @levelMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get levelMedium;

  /// No description provided for @listen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get listen;

  /// No description provided for @lockScreen.
  ///
  /// In en, this message translates to:
  /// **'Lock screen'**
  String get lockScreen;

  /// No description provided for @lockScreenButton.
  ///
  /// In en, this message translates to:
  /// **'Lock Screen'**
  String get lockScreenButton;

  /// No description provided for @matchingCardDown.
  ///
  /// In en, this message translates to:
  /// **'Card {position}, face down'**
  String matchingCardDown(int position);

  /// No description provided for @matchingCardFace.
  ///
  /// In en, this message translates to:
  /// **'Card {position}, {item}'**
  String matchingCardFace(int position, String item);

  /// No description provided for @matchingFindPair.
  ///
  /// In en, this message translates to:
  /// **'Now find the matching card.'**
  String get matchingFindPair;

  /// No description provided for @matchingMatch.
  ///
  /// In en, this message translates to:
  /// **'A match! Lovely.'**
  String get matchingMatch;

  /// No description provided for @matchingNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Not a match. Let\'s try again.'**
  String get matchingNoMatch;

  /// No description provided for @matchingPairsFound.
  ///
  /// In en, this message translates to:
  /// **'{found} of {total} pairs found'**
  String matchingPairsFound(int found, int total);

  /// No description provided for @matchingStart.
  ///
  /// In en, this message translates to:
  /// **'Tap any card to begin.'**
  String get matchingStart;

  /// No description provided for @matchingTapAnother.
  ///
  /// In en, this message translates to:
  /// **'Tap another card.'**
  String get matchingTapAnother;

  /// No description provided for @memoryAlbumEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Tap All Albums above to view your other family memories.'**
  String get memoryAlbumEmptyMessage;

  /// No description provided for @memoryAlbumEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Photos in This Album Yet'**
  String get memoryAlbumEmptyTitle;

  /// No description provided for @memoryAllAlbums.
  ///
  /// In en, this message translates to:
  /// **'All Albums'**
  String get memoryAllAlbums;

  /// No description provided for @memoryEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Ask your caregiver to add and approve family photos, familiar places, and stories.'**
  String get memoryEmptyMessage;

  /// No description provided for @memoryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Memory Lane Is Empty'**
  String get memoryEmptyTitle;

  /// No description provided for @memoryGentleThought.
  ///
  /// In en, this message translates to:
  /// **'Gentle thought: {prompt}'**
  String memoryGentleThought(String prompt);

  /// No description provided for @memoryLaneSpeech.
  ///
  /// In en, this message translates to:
  /// **'Memory Lane. Enjoy family photographs, life stories, and familiar places at your own pace.'**
  String get memoryLaneSpeech;

  /// No description provided for @memoryLaneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Family photos & stories'**
  String get memoryLaneSubtitle;

  /// No description provided for @memoryLaneTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory Lane'**
  String get memoryLaneTitle;

  /// No description provided for @memoryListen.
  ///
  /// In en, this message translates to:
  /// **'Listen to This Memory'**
  String get memoryListen;

  /// No description provided for @memoryLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could Not Load Memories'**
  String get memoryLoadErrorTitle;

  /// No description provided for @memoryNoAlbumsMessage.
  ///
  /// In en, this message translates to:
  /// **'Once a caregiver adds approved family photos and stories, they will appear here.'**
  String get memoryNoAlbumsMessage;

  /// No description provided for @memoryNoAlbumsTitle.
  ///
  /// In en, this message translates to:
  /// **'No Memory Albums Ready Yet'**
  String get memoryNoAlbumsTitle;

  /// No description provided for @memoryReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read Story Aloud'**
  String get memoryReadAloud;

  /// No description provided for @memoryYourRelation.
  ///
  /// In en, this message translates to:
  /// **'{name}, your {relationship}'**
  String memoryYourRelation(String name, String relationship);

  /// No description provided for @myJournalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notes & voice thoughts'**
  String get myJournalSubtitle;

  /// No description provided for @myJournalTitle.
  ///
  /// In en, this message translates to:
  /// **'My Journal'**
  String get myJournalTitle;

  /// No description provided for @myPeopleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Familiar faces'**
  String get myPeopleSubtitle;

  /// No description provided for @myPeopleTitle.
  ///
  /// In en, this message translates to:
  /// **'My People'**
  String get myPeopleTitle;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not Now'**
  String get notNow;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @peopleCategoryEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Tap All to see everyone.'**
  String get peopleCategoryEmptyMessage;

  /// No description provided for @peopleCategoryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No One in This Category'**
  String get peopleCategoryEmptyTitle;

  /// No description provided for @peopleEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Ask your caregiver to add photos of your family and friends.'**
  String get peopleEmptyMessage;

  /// No description provided for @peopleEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No Familiar People Yet'**
  String get peopleEmptyTitle;

  /// No description provided for @peopleHearName.
  ///
  /// In en, this message translates to:
  /// **'Hear Name & Relationship'**
  String get peopleHearName;

  /// No description provided for @peopleHowTo.
  ///
  /// In en, this message translates to:
  /// **'How to use My People'**
  String get peopleHowTo;

  /// No description provided for @peopleIndex.
  ///
  /// In en, this message translates to:
  /// **'Person {index} of {total}'**
  String peopleIndex(int index, int total);

  /// No description provided for @peopleLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could Not Load My People'**
  String get peopleLoadErrorTitle;

  /// No description provided for @peopleNextPerson.
  ///
  /// In en, this message translates to:
  /// **'Next Person'**
  String get peopleNextPerson;

  /// No description provided for @peopleNoneAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'Your caregiver can add family members and friends with photos and voice introductions.'**
  String get peopleNoneAddedMessage;

  /// No description provided for @peopleNoneAddedTitle.
  ///
  /// In en, this message translates to:
  /// **'No Familiar People Added Yet'**
  String get peopleNoneAddedTitle;

  /// No description provided for @peoplePlayIntro.
  ///
  /// In en, this message translates to:
  /// **'Play Voice Introduction'**
  String get peoplePlayIntro;

  /// No description provided for @peopleSpeech.
  ///
  /// In en, this message translates to:
  /// **'My People. Tap any photograph to hear their name and how you know them.'**
  String get peopleSpeech;

  /// No description provided for @peopleTapPhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Tap photo to hear {name}, your {relationship}'**
  String peopleTapPhotoHint(String name, String relationship);

  /// No description provided for @peopleTapToHear.
  ///
  /// In en, this message translates to:
  /// **'Tap to Hear'**
  String get peopleTapToHear;

  /// No description provided for @peopleThisIs.
  ///
  /// In en, this message translates to:
  /// **'This is {name}, your {relationship}.'**
  String peopleThisIs(String name, String relationship);

  /// No description provided for @photoGettingReady.
  ///
  /// In en, this message translates to:
  /// **'Getting the pictures ready…'**
  String get photoGettingReady;

  /// No description provided for @photoHintShown.
  ///
  /// In en, this message translates to:
  /// **'Look inside the glowing circle.'**
  String get photoHintShown;

  /// No description provided for @photoLevel.
  ///
  /// In en, this message translates to:
  /// **'Picture level {level} of 10'**
  String photoLevel(int level);

  /// No description provided for @photoPictureSemantics.
  ///
  /// In en, this message translates to:
  /// **'{picture}. Tap where something changed.'**
  String photoPictureSemantics(String picture);

  /// No description provided for @photoShowHint.
  ///
  /// In en, this message translates to:
  /// **'Show Me a Hint'**
  String get photoShowHint;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @profileSpeech.
  ///
  /// In en, this message translates to:
  /// **'Your profile, {name}. Here you can make the text bigger, use stronger colours, turn reading aloud on or off, and choose your language.'**
  String profileSpeech(String name);

  /// No description provided for @profileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Text size & language'**
  String get profileSubtitle;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @readAloud.
  ///
  /// In en, this message translates to:
  /// **'Read Aloud'**
  String get readAloud;

  /// No description provided for @readAloudHint.
  ///
  /// In en, this message translates to:
  /// **'Speak cards, reminders and instructions'**
  String get readAloudHint;

  /// No description provided for @readAloudOff.
  ///
  /// In en, this message translates to:
  /// **'Read aloud is turned off. You can turn it on in Profile.'**
  String get readAloudOff;

  /// No description provided for @readAloudOn.
  ///
  /// In en, this message translates to:
  /// **'Read aloud is on.'**
  String get readAloudOn;

  /// No description provided for @readAloudTooltip.
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get readAloudTooltip;

  /// No description provided for @readScreenAloud.
  ///
  /// In en, this message translates to:
  /// **'Read screen aloud'**
  String get readScreenAloud;

  /// No description provided for @reminderAtSpeech.
  ///
  /// In en, this message translates to:
  /// **'{message}. At {time}.'**
  String reminderAtSpeech(String message, String time);

  /// No description provided for @reminderSnoozeSpeech.
  ///
  /// In en, this message translates to:
  /// **'Okay. I will remind you again in 15 minutes.'**
  String get reminderSnoozeSpeech;

  /// No description provided for @reminderSpeech.
  ///
  /// In en, this message translates to:
  /// **'Reminder. {text}'**
  String reminderSpeech(String text);

  /// No description provided for @reminders15Min.
  ///
  /// In en, this message translates to:
  /// **'In 15 Min'**
  String get reminders15Min;

  /// No description provided for @remindersAllSetMessage.
  ///
  /// In en, this message translates to:
  /// **'There are no reminders right now.'**
  String get remindersAllSetMessage;

  /// No description provided for @remindersAllSetTitle.
  ///
  /// In en, this message translates to:
  /// **'You Are All Set'**
  String get remindersAllSetTitle;

  /// No description provided for @remindersComingUp.
  ///
  /// In en, this message translates to:
  /// **'Coming Up'**
  String get remindersComingUp;

  /// No description provided for @remindersDoneToday.
  ///
  /// In en, this message translates to:
  /// **'Done Today'**
  String get remindersDoneToday;

  /// No description provided for @remindersGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got It'**
  String get remindersGotIt;

  /// No description provided for @remindersListen.
  ///
  /// In en, this message translates to:
  /// **'Listen to reminder'**
  String get remindersListen;

  /// No description provided for @remindersLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could Not Load Reminders'**
  String get remindersLoadErrorTitle;

  /// No description provided for @remindersMovedLater.
  ///
  /// In en, this message translates to:
  /// **'Moved to later'**
  String get remindersMovedLater;

  /// No description provided for @remindersNoneMessage.
  ///
  /// In en, this message translates to:
  /// **'Your caregiver can set gentle reminders for you here.'**
  String get remindersNoneMessage;

  /// No description provided for @remindersNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'No Reminders Yet'**
  String get remindersNoneTitle;

  /// No description provided for @remindersNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get remindersNow;

  /// No description provided for @remindersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upcoming alerts'**
  String get remindersSubtitle;

  /// No description provided for @remindersTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get remindersTitle;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @routineCalling.
  ///
  /// In en, this message translates to:
  /// **'Calling Family'**
  String get routineCalling;

  /// No description provided for @routineMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning Routine'**
  String get routineMorning;

  /// No description provided for @routinePlanting.
  ///
  /// In en, this message translates to:
  /// **'Planting a Flower'**
  String get routinePlanting;

  /// No description provided for @routineTea.
  ///
  /// In en, this message translates to:
  /// **'Making Tea'**
  String get routineTea;

  /// No description provided for @routineWalk.
  ///
  /// In en, this message translates to:
  /// **'Going for a Walk'**
  String get routineWalk;

  /// No description provided for @safeAllowAllTheTime.
  ///
  /// In en, this message translates to:
  /// **'To keep you safe even when this app is closed, choose \"Allow all the time\" for Location in the next screen.'**
  String get safeAllowAllTheTime;

  /// No description provided for @safeConsentMessage.
  ///
  /// In en, this message translates to:
  /// **'Your family would like to know where you are when you go out, so they can help if you need them.'**
  String get safeConsentMessage;

  /// No description provided for @safeConsentQuestion.
  ///
  /// In en, this message translates to:
  /// **'{message} Is that all right?'**
  String safeConsentQuestion(String message);

  /// No description provided for @safeLocationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off for this app. A caregiver can help turn it on in Settings.'**
  String get safeLocationOff;

  /// No description provided for @safeOneMoreStep.
  ///
  /// In en, this message translates to:
  /// **'One More Step'**
  String get safeOneMoreStep;

  /// No description provided for @safeShareSwitch.
  ///
  /// In en, this message translates to:
  /// **'Share My Location'**
  String get safeShareSwitch;

  /// No description provided for @safeShareSwitchHint.
  ///
  /// In en, this message translates to:
  /// **'Lets your family know if you leave your safe area'**
  String get safeShareSwitchHint;

  /// No description provided for @safeSharingActive.
  ///
  /// In en, this message translates to:
  /// **'Sharing your location with your family. You can stop this in Profile.'**
  String get safeSharingActive;

  /// No description provided for @safeStayingSafe.
  ///
  /// In en, this message translates to:
  /// **'Staying Safe'**
  String get safeStayingSafe;

  /// No description provided for @safeYesShare.
  ///
  /// In en, this message translates to:
  /// **'Yes, Share My Location'**
  String get safeYesShare;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get saving;

  /// No description provided for @scheduleActivitySpeech.
  ///
  /// In en, this message translates to:
  /// **'At {time}, {activity}.'**
  String scheduleActivitySpeech(String time, String activity);

  /// No description provided for @scheduleDoneSpeech.
  ///
  /// In en, this message translates to:
  /// **'Well done. {activity} is marked as done.'**
  String scheduleDoneSpeech(String activity);

  /// No description provided for @scheduleHelpAsked.
  ///
  /// In en, this message translates to:
  /// **'Your caregiver has been asked to help.'**
  String get scheduleHelpAsked;

  /// No description provided for @scheduleLaterSpeech.
  ///
  /// In en, this message translates to:
  /// **'Okay. We will do {activity} a little later.'**
  String scheduleLaterSpeech(String activity);

  /// No description provided for @scheduleLoadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could Not Load Today’s Plan'**
  String get scheduleLoadErrorTitle;

  /// No description provided for @scheduleNextIs.
  ///
  /// In en, this message translates to:
  /// **'Next is {activity} at {time}.'**
  String scheduleNextIs(String activity, String time);

  /// No description provided for @scheduleNoneMessage.
  ///
  /// In en, this message translates to:
  /// **'Your caregiver can add your daily activities here.'**
  String get scheduleNoneMessage;

  /// No description provided for @scheduleNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'No Schedule Yet'**
  String get scheduleNoneTitle;

  /// No description provided for @scheduleNothingElse.
  ///
  /// In en, this message translates to:
  /// **'There is nothing else planned for today.'**
  String get scheduleNothingElse;

  /// No description provided for @scheduleNothingTodayMessage.
  ///
  /// In en, this message translates to:
  /// **'Enjoy a restful day.'**
  String get scheduleNothingTodayMessage;

  /// No description provided for @scheduleNothingTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing Planned Today'**
  String get scheduleNothingTodayTitle;

  /// No description provided for @scheduleReadPlan.
  ///
  /// In en, this message translates to:
  /// **'Read today’s plan aloud'**
  String get scheduleReadPlan;

  /// No description provided for @scheduleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Today’s activities'**
  String get scheduleSubtitle;

  /// No description provided for @scheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Schedule'**
  String get scheduleTitle;

  /// No description provided for @scheduleTodayIs.
  ///
  /// In en, this message translates to:
  /// **'Today is {date}. {next}'**
  String scheduleTodayIs(String date, String next);

  /// No description provided for @scheduleTodaysActivities.
  ///
  /// In en, this message translates to:
  /// **'Today’s Activities'**
  String get scheduleTodaysActivities;

  /// No description provided for @sequenceAllInOrder.
  ///
  /// In en, this message translates to:
  /// **'All in order!'**
  String get sequenceAllInOrder;

  /// No description provided for @sequenceChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose from these'**
  String get sequenceChoose;

  /// No description provided for @sequenceListen.
  ///
  /// In en, this message translates to:
  /// **'Listen to the Steps'**
  String get sequenceListen;

  /// No description provided for @sequenceLookAtSteps.
  ///
  /// In en, this message translates to:
  /// **'Look at these steps. Take as long as you like.'**
  String get sequenceLookAtSteps;

  /// No description provided for @sequenceNotQuite.
  ///
  /// In en, this message translates to:
  /// **'Not quite. Which step comes next?'**
  String get sequenceNotQuite;

  /// No description provided for @sequenceReady.
  ///
  /// In en, this message translates to:
  /// **'I\'m Ready'**
  String get sequenceReady;

  /// No description provided for @sequenceShowAgain.
  ///
  /// In en, this message translates to:
  /// **'Show Me the Steps Again'**
  String get sequenceShowAgain;

  /// No description provided for @sequenceStepSlot.
  ///
  /// In en, this message translates to:
  /// **'Step {number}'**
  String sequenceStepSlot(int number);

  /// No description provided for @sequenceStepSpeech.
  ///
  /// In en, this message translates to:
  /// **'Step {number}, {step}.'**
  String sequenceStepSpeech(int number, String step);

  /// No description provided for @sequenceTapFirst.
  ///
  /// In en, this message translates to:
  /// **'Tap the first step.'**
  String get sequenceTapFirst;

  /// No description provided for @sequenceWhatNext.
  ///
  /// In en, this message translates to:
  /// **'Yes! What comes next?'**
  String get sequenceWhatNext;

  /// No description provided for @sequenceYourOrder.
  ///
  /// In en, this message translates to:
  /// **'Your order'**
  String get sequenceYourOrder;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @statusLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get statusLater;

  /// No description provided for @statusMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get statusMissed;

  /// No description provided for @statusToDo.
  ///
  /// In en, this message translates to:
  /// **'To Do'**
  String get statusToDo;

  /// No description provided for @stepAddTea.
  ///
  /// In en, this message translates to:
  /// **'Add tea leaves'**
  String get stepAddTea;

  /// No description provided for @stepBath.
  ///
  /// In en, this message translates to:
  /// **'Take a bath'**
  String get stepBath;

  /// No description provided for @stepBoilWater.
  ///
  /// In en, this message translates to:
  /// **'Boil the water'**
  String get stepBoilWater;

  /// No description provided for @stepBreakfast.
  ///
  /// In en, this message translates to:
  /// **'Eat breakfast'**
  String get stepBreakfast;

  /// No description provided for @stepBrushTeeth.
  ///
  /// In en, this message translates to:
  /// **'Brush teeth'**
  String get stepBrushTeeth;

  /// No description provided for @stepComeHome.
  ///
  /// In en, this message translates to:
  /// **'Come back home'**
  String get stepComeHome;

  /// No description provided for @stepCoverSoil.
  ///
  /// In en, this message translates to:
  /// **'Cover with soil'**
  String get stepCoverSoil;

  /// No description provided for @stepDigHole.
  ///
  /// In en, this message translates to:
  /// **'Dig a hole'**
  String get stepDigHole;

  /// No description provided for @stepDressed.
  ///
  /// In en, this message translates to:
  /// **'Get dressed'**
  String get stepDressed;

  /// No description provided for @stepDrinkWater.
  ///
  /// In en, this message translates to:
  /// **'Drink some water'**
  String get stepDrinkWater;

  /// No description provided for @stepFillKettle.
  ///
  /// In en, this message translates to:
  /// **'Fill the kettle'**
  String get stepFillKettle;

  /// No description provided for @stepFindName.
  ///
  /// In en, this message translates to:
  /// **'Find the name'**
  String get stepFindName;

  /// No description provided for @stepFlowerBlooms.
  ///
  /// In en, this message translates to:
  /// **'Flower blooms'**
  String get stepFlowerBlooms;

  /// No description provided for @stepLockDoor.
  ///
  /// In en, this message translates to:
  /// **'Lock the door'**
  String get stepLockDoor;

  /// No description provided for @stepPickPhone.
  ///
  /// In en, this message translates to:
  /// **'Pick up the phone'**
  String get stepPickPhone;

  /// No description provided for @stepPlaceSeed.
  ///
  /// In en, this message translates to:
  /// **'Place the seed'**
  String get stepPlaceSeed;

  /// No description provided for @stepPourCup.
  ///
  /// In en, this message translates to:
  /// **'Pour into a cup'**
  String get stepPourCup;

  /// No description provided for @stepPressCall.
  ///
  /// In en, this message translates to:
  /// **'Press call'**
  String get stepPressCall;

  /// No description provided for @stepSayGoodbye.
  ///
  /// In en, this message translates to:
  /// **'Say goodbye'**
  String get stepSayGoodbye;

  /// No description provided for @stepSayHello.
  ///
  /// In en, this message translates to:
  /// **'Say hello'**
  String get stepSayHello;

  /// No description provided for @stepShoes.
  ///
  /// In en, this message translates to:
  /// **'Put on shoes'**
  String get stepShoes;

  /// No description provided for @stepSipEnjoy.
  ///
  /// In en, this message translates to:
  /// **'Sip and enjoy'**
  String get stepSipEnjoy;

  /// No description provided for @stepWakeUp.
  ///
  /// In en, this message translates to:
  /// **'Wake up'**
  String get stepWakeUp;

  /// No description provided for @stepWalkPark.
  ///
  /// In en, this message translates to:
  /// **'Walk in the park'**
  String get stepWalkPark;

  /// No description provided for @stepWaterSoil.
  ///
  /// In en, this message translates to:
  /// **'Water the soil'**
  String get stepWaterSoil;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @strongerColours.
  ///
  /// In en, this message translates to:
  /// **'Stronger Colours'**
  String get strongerColours;

  /// No description provided for @strongerColoursHint.
  ///
  /// In en, this message translates to:
  /// **'High contrast for easier reading'**
  String get strongerColoursHint;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @darkModeHint.
  ///
  /// In en, this message translates to:
  /// **'Dark background, softer on the eyes at night'**
  String get darkModeHint;

  /// No description provided for @syncFilesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file waiting} other{{count} files waiting}}'**
  String syncFilesWaiting(int count);

  /// No description provided for @syncOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline. Your changes are saved on this phone and will sync when you are back online.'**
  String get syncOffline;

  /// No description provided for @syncSaved.
  ///
  /// In en, this message translates to:
  /// **'All changes saved.'**
  String get syncSaved;

  /// No description provided for @syncStillWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file is still waiting to upload. Will retry.} other{{count} files are still waiting to upload. Will retry.}}'**
  String syncStillWaiting(int count);

  /// No description provided for @syncSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing your changes…'**
  String get syncSyncing;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text Size'**
  String get textSize;

  /// No description provided for @textSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get textSizeLarge;

  /// No description provided for @textSizeLargest.
  ///
  /// In en, this message translates to:
  /// **'Largest'**
  String get textSizeLargest;

  /// No description provided for @textSizeNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get textSizeNormal;

  /// No description provided for @thankYou.
  ///
  /// In en, this message translates to:
  /// **'Thank you.'**
  String get thankYou;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @toggleLargerText.
  ///
  /// In en, this message translates to:
  /// **'Toggle larger text'**
  String get toggleLargerText;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @healthTitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep & Activity'**
  String get healthTitle;

  /// No description provided for @healthIntro.
  ///
  /// In en, this message translates to:
  /// **'Share sleep and steps from your watch or band with your family. Your watch app (for example Fitbit, Samsung Health or Zepp) must save to Health Connect.'**
  String get healthIntro;

  /// No description provided for @healthConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get healthConnect;

  /// No description provided for @healthInstall.
  ///
  /// In en, this message translates to:
  /// **'Install Health Connect'**
  String get healthInstall;

  /// No description provided for @healthUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This works on Android phones that have Health Connect.'**
  String get healthUnsupported;

  /// No description provided for @healthUpdateNow.
  ///
  /// In en, this message translates to:
  /// **'Update Now'**
  String get healthUpdateNow;

  /// No description provided for @healthStop.
  ///
  /// In en, this message translates to:
  /// **'Stop Sharing'**
  String get healthStop;

  /// No description provided for @healthLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated {time}'**
  String healthLastUpdated(String time);

  /// No description provided for @healthLastNight.
  ///
  /// In en, this message translates to:
  /// **'Last night: {duration} of sleep'**
  String healthLastNight(String duration);

  /// No description provided for @healthStepsToday.
  ///
  /// In en, this message translates to:
  /// **'Today: {steps} steps'**
  String healthStepsToday(String steps);

  /// No description provided for @healthNoDataYet.
  ///
  /// In en, this message translates to:
  /// **'No sleep or steps found yet. Wear your watch, and check that its app saves to Health Connect.'**
  String get healthNoDataYet;

  /// No description provided for @healthNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Access was not allowed. Tap Connect again and turn on the switches in Health Connect.'**
  String get healthNotAllowed;

  /// No description provided for @healthSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update just now. It will try again later.'**
  String get healthSyncFailed;

  /// No description provided for @healthStopped.
  ///
  /// In en, this message translates to:
  /// **'Sharing stopped. To remove access fully, open Health Connect settings.'**
  String get healthStopped;

  /// No description provided for @sleepCardTitle.
  ///
  /// In en, this message translates to:
  /// **'How you are doing'**
  String get sleepCardTitle;

  /// No description provided for @sleepLastNight.
  ///
  /// In en, this message translates to:
  /// **'You slept {duration} last night'**
  String sleepLastNight(String duration);

  /// No description provided for @sleepDuration.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String sleepDuration(int hours, int minutes);

  /// No description provided for @sleepLevelGood.
  ///
  /// In en, this message translates to:
  /// **'Good sleep'**
  String get sleepLevelGood;

  /// No description provided for @sleepLevelSlightlyLow.
  ///
  /// In en, this message translates to:
  /// **'A little less sleep than usual'**
  String get sleepLevelSlightlyLow;

  /// No description provided for @sleepLevelLow.
  ///
  /// In en, this message translates to:
  /// **'Less sleep than usual'**
  String get sleepLevelLow;

  /// No description provided for @sleepLevelVeryLow.
  ///
  /// In en, this message translates to:
  /// **'Much less sleep than usual'**
  String get sleepLevelVeryLow;

  /// No description provided for @sleepTipGood.
  ///
  /// In en, this message translates to:
  /// **'Well done. Keep to your usual bedtime.'**
  String get sleepTipGood;

  /// No description provided for @sleepTipLow.
  ///
  /// In en, this message translates to:
  /// **'Take a short rest today, and go to bed at your usual time.'**
  String get sleepTipLow;

  /// No description provided for @sleepUsual.
  ///
  /// In en, this message translates to:
  /// **'You usually sleep {duration}'**
  String sleepUsual(String duration);

  /// No description provided for @sleepWeek.
  ///
  /// In en, this message translates to:
  /// **'Your sleep this week'**
  String get sleepWeek;

  /// No description provided for @sleepNoNightYet.
  ///
  /// In en, this message translates to:
  /// **'Last night\'s sleep has not arrived yet. Open your band\'s app to update it.'**
  String get sleepNoNightYet;

  /// No description provided for @sleepReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read my sleep aloud'**
  String get sleepReadAloud;

  /// No description provided for @healthMoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Share more from your band'**
  String get healthMoreTitle;

  /// No description provided for @healthMoreBody.
  ///
  /// In en, this message translates to:
  /// **'Your band can also share heart rate, blood oxygen, calories and more, and update every hour by itself.'**
  String get healthMoreBody;

  /// No description provided for @healthMoreAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get healthMoreAllow;

  /// No description provided for @healthMoreLater.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get healthMoreLater;

  /// No description provided for @genderLabel.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get genderLabel;

  /// No description provided for @genderFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get genderFemale;

  /// No description provided for @genderMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get genderMale;

  /// No description provided for @genderOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get genderOther;

  /// No description provided for @genderNotSaid.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get genderNotSaid;

  /// No description provided for @aboutMeTitle.
  ///
  /// In en, this message translates to:
  /// **'About Me'**
  String get aboutMeTitle;

  /// No description provided for @aboutMeIntro.
  ///
  /// In en, this message translates to:
  /// **'Things that help others know and care for me. Fill in only what you like.'**
  String get aboutMeIntro;

  /// No description provided for @aboutMeEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit About Me'**
  String get aboutMeEdit;

  /// No description provided for @aboutMeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing added yet. Tap Edit to tell people about yourself.'**
  String get aboutMeEmpty;

  /// No description provided for @aboutMeSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get aboutMeSaved;

  /// No description provided for @aboutMeSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get aboutMeSave;

  /// No description provided for @aboutMeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get aboutMeCancel;

  /// No description provided for @aboutHometown.
  ///
  /// In en, this message translates to:
  /// **'Where I grew up'**
  String get aboutHometown;

  /// No description provided for @aboutLanguages.
  ///
  /// In en, this message translates to:
  /// **'Languages I speak'**
  String get aboutLanguages;

  /// No description provided for @aboutWork.
  ///
  /// In en, this message translates to:
  /// **'Work I did'**
  String get aboutWork;

  /// No description provided for @aboutFamily.
  ///
  /// In en, this message translates to:
  /// **'People who matter to me'**
  String get aboutFamily;

  /// No description provided for @aboutInterests.
  ///
  /// In en, this message translates to:
  /// **'Things I enjoy'**
  String get aboutInterests;

  /// No description provided for @aboutMusic.
  ///
  /// In en, this message translates to:
  /// **'Music I love'**
  String get aboutMusic;

  /// No description provided for @aboutFood.
  ///
  /// In en, this message translates to:
  /// **'Food and drink I like'**
  String get aboutFood;

  /// No description provided for @aboutRoutine.
  ///
  /// In en, this message translates to:
  /// **'My daily routine'**
  String get aboutRoutine;

  /// No description provided for @aboutCalms.
  ///
  /// In en, this message translates to:
  /// **'What helps when I\'m upset'**
  String get aboutCalms;

  /// No description provided for @aboutUpsets.
  ///
  /// In en, this message translates to:
  /// **'What worries or upsets me'**
  String get aboutUpsets;

  /// No description provided for @aboutFaith.
  ///
  /// In en, this message translates to:
  /// **'Faith and festivals'**
  String get aboutFaith;

  /// No description provided for @aboutOther.
  ///
  /// In en, this message translates to:
  /// **'Anything else'**
  String get aboutOther;

  /// No description provided for @addOnsTitle.
  ///
  /// In en, this message translates to:
  /// **'Add-ons'**
  String get addOnsTitle;

  /// No description provided for @addOnsIntro.
  ///
  /// In en, this message translates to:
  /// **'Extra features that use a device, like a watch or tags. Turn on only what you have.'**
  String get addOnsIntro;

  /// No description provided for @addOnWatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch or band'**
  String get addOnWatchTitle;

  /// No description provided for @addOnWatchDesc.
  ///
  /// In en, this message translates to:
  /// **'Sleep and steps from your watch'**
  String get addOnWatchDesc;

  /// No description provided for @addOnNfcTitle.
  ///
  /// In en, this message translates to:
  /// **'Tap tags'**
  String get addOnNfcTitle;

  /// No description provided for @addOnNfcDesc.
  ///
  /// In en, this message translates to:
  /// **'Touch your phone to a tag for medicine, messages, music or help'**
  String get addOnNfcDesc;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @nfcReady.
  ///
  /// In en, this message translates to:
  /// **'Ready. Hold your phone near a tag.'**
  String get nfcReady;

  /// No description provided for @nfcOff.
  ///
  /// In en, this message translates to:
  /// **'NFC is off. Turn it on in your phone\'s settings.'**
  String get nfcOff;

  /// No description provided for @nfcUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This phone can\'t read tags.'**
  String get nfcUnsupported;

  /// No description provided for @nfcTagsSetUp.
  ///
  /// In en, this message translates to:
  /// **'{count} tags set up'**
  String nfcTagsSetUp(int count);

  /// No description provided for @nfcUnknownTag.
  ///
  /// In en, this message translates to:
  /// **'This tag isn\'t set up yet. Ask your family to set it up.'**
  String get nfcUnknownTag;

  /// No description provided for @nfcMedTitle.
  ///
  /// In en, this message translates to:
  /// **'Medicine'**
  String get nfcMedTitle;

  /// No description provided for @nfcMedTake.
  ///
  /// In en, this message translates to:
  /// **'Time for {name}'**
  String nfcMedTake(String name);

  /// No description provided for @nfcMedTookIt.
  ///
  /// In en, this message translates to:
  /// **'I Took It'**
  String get nfcMedTookIt;

  /// No description provided for @nfcMedNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not Now'**
  String get nfcMedNotNow;

  /// No description provided for @nfcMedLogged.
  ///
  /// In en, this message translates to:
  /// **'Well done. I\'ve noted it.'**
  String get nfcMedLogged;

  /// No description provided for @nfcMedAlreadyTaken.
  ///
  /// In en, this message translates to:
  /// **'You already took this at {time}. Please don\'t take it again now.'**
  String nfcMedAlreadyTaken(String time);

  /// No description provided for @nfcVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'A message for you'**
  String get nfcVoiceTitle;

  /// No description provided for @nfcPlay.
  ///
  /// In en, this message translates to:
  /// **'Play Again'**
  String get nfcPlay;

  /// No description provided for @nfcTextTitle.
  ///
  /// In en, this message translates to:
  /// **'A note for you'**
  String get nfcTextTitle;

  /// No description provided for @nfcReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read Aloud'**
  String get nfcReadAloud;

  /// No description provided for @nfcMusicTitle.
  ///
  /// In en, this message translates to:
  /// **'Your music'**
  String get nfcMusicTitle;

  /// No description provided for @nfcOpenMusic.
  ///
  /// In en, this message translates to:
  /// **'Play Music'**
  String get nfcOpenMusic;

  /// No description provided for @nfcEmergencyTitle.
  ///
  /// In en, this message translates to:
  /// **'If you need help'**
  String get nfcEmergencyTitle;

  /// No description provided for @nfcCallName.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String nfcCallName(String name);

  /// No description provided for @nfcCall112.
  ///
  /// In en, this message translates to:
  /// **'Call 112'**
  String get nfcCall112;

  /// No description provided for @nfcClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get nfcClose;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'kn'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'kn':
      return AppLocalizationsKn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
