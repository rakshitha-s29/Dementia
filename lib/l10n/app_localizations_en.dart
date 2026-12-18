// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String ageValue(int age) {
    return 'Age $age';
  }

  @override
  String get askForHelp => 'Ask for Help';

  @override
  String get cancel => 'Cancel';

  @override
  String get categoryAll => 'All';

  @override
  String get categoryCarer => 'Carer';

  @override
  String get categoryDoctor => 'Doctor';

  @override
  String get categoryFamily => 'Family';

  @override
  String get categoryFriend => 'Friend';

  @override
  String get categoryNeighbour => 'Neighbour';

  @override
  String get categoryOther => 'Other';

  @override
  String get change => 'Change';

  @override
  String get checkConnection =>
      'Please check the internet connection and try again.';

  @override
  String get close => 'Close';

  @override
  String get couldNotSave => 'Could not save that just now. Please try again.';

  @override
  String get differenceAllFound => 'You found them all!';

  @override
  String differenceCount(int found, int total) {
    return '$found of $total differences found';
  }

  @override
  String differenceFoundSuffix(String item) {
    return '$item, found';
  }

  @override
  String differenceMoreToFind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Well spotted! $count more to find.',
      one: 'Well spotted! 1 more to find.',
    );
    return '$_temp0';
  }

  @override
  String get differencePicture1 => 'Picture 1';

  @override
  String get differencePicture2 => 'Picture 2 — what changed?';

  @override
  String get differenceSame =>
      'That one is the same in both pictures. Keep looking.';

  @override
  String get differenceStart =>
      'Tap the things that are different in the second picture.';

  @override
  String get friend => 'Friend';

  @override
  String get gameAllForToday => 'That is all the games for today. Well done!';

  @override
  String get gameBackToGames => 'Back to Games';

  @override
  String get gameBreakBody =>
      'That is perfectly fine. What would you like to do?';

  @override
  String get gameBreakTitle => 'Taking a Break';

  @override
  String get gameDifferenceInstructions =>
      'Look at the two pictures. Some things in the second picture are different. Tap the things that changed. Take your time. There is no rush.';

  @override
  String get gameDifferenceShort => 'Spot what changed between two pictures.';

  @override
  String get gameDifferenceTitle => 'Find the Difference';

  @override
  String get gameFeelTired => 'I Feel Tired';

  @override
  String gameFinishedSpeech(String game) {
    return 'Well done. You finished $game.';
  }

  @override
  String get gameHowToPlay => 'How to Play';

  @override
  String get gameKeepPlaying => 'Keep Playing';

  @override
  String get gameMatchingInstructions =>
      'Tap a card to turn it over. Then tap another card. If the two pictures are the same, they stay open. Take your time. There is no rush.';

  @override
  String get gameMatchingShort => 'Turn over cards to find matching pairs.';

  @override
  String get gameMatchingTitle => 'Matching Cards';

  @override
  String get gameNotFoundMessage =>
      'Please go back and choose a game from the list.';

  @override
  String get gameNotFoundTitle => 'Game Not Found';

  @override
  String get gameNotMedical =>
      'Games are for enjoyment and gentle practice. They are not a medical test.';

  @override
  String get gameNotSaved => 'This game could not be saved right now.';

  @override
  String get gamePlayAgain => 'Play Again';

  @override
  String get gamePlayedAllToday =>
      'You have played all of today’s games. You can play again tomorrow.';

  @override
  String get gamePlayedLessThanMinute => 'You played for less than a minute.';

  @override
  String gamePlayedMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'You played for about $minutes minutes.',
      one: 'You played for about 1 minute.',
    );
    return '$_temp0';
  }

  @override
  String get gameRestWell => 'Rest well. You can play again another time.';

  @override
  String get gameSequenceInstructions =>
      'First, look at the steps in order. When you are ready, tap the steps one by one in the same order. Take your time. There is no rush.';

  @override
  String get gameSequenceShort => 'Put everyday steps in the right order.';

  @override
  String get gameSequenceTitle => 'Sequence & Remember';

  @override
  String get gameStopForNow => 'Stop for Now';

  @override
  String get gameTakeBreak => 'Take a Break';

  @override
  String get gameTimeToRest => 'Time to Rest';

  @override
  String get gameWellDone => 'Well Done!';

  @override
  String gameYouFinished(String game) {
    return 'You finished $game.';
  }

  @override
  String get gamesAllDoneToday => 'All done for today';

  @override
  String get gamesAllPlayed =>
      'You have played all of today\'s games. Time to rest.';

  @override
  String gamesCanPlayMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You can play $count more games today.',
      one: 'You can play 1 more game today.',
    );
    return '$_temp0';
  }

  @override
  String get gamesChooseLevel => 'Choose a Level';

  @override
  String gamesGoodChoices(int correct, int attempts) {
    return '$correct good choices in $attempts tries';
  }

  @override
  String get gamesNotMedical =>
      'These games are for enjoyment and gentle practice. They are not a medical test.';

  @override
  String gamesPlayGame(String game) {
    return 'Play $game';
  }

  @override
  String gamesPlayGameLevel(String game, String level) {
    return 'Play $game ($level)';
  }

  @override
  String get gamesReadSuggestion => 'Read suggestion aloud';

  @override
  String get gamesRecent => 'Recent Games';

  @override
  String get gamesRestTomorrow =>
      'Lovely effort. Time to rest — you can play again tomorrow.';

  @override
  String get gamesShort => 'Games';

  @override
  String gamesSpeech(String games, String allowance) {
    return 'Games. Choose Easy, Medium or Harder, then tap Play on a game. The games are $games. $allowance These games are for fun, not a medical test.';
  }

  @override
  String get gamesStoppedEarly => 'Stopped early';

  @override
  String get gamesStoppedTired => 'Stopped — felt tired';

  @override
  String get gamesSubtitle => 'Gentle daily puzzles';

  @override
  String get gamesSuggested => 'Suggested for You';

  @override
  String get gamesTimeForRest => 'Time for a Rest';

  @override
  String get gamesTitle => 'Cognitive Games';

  @override
  String gamesTodayCount(int played, int limit) {
    return 'Games today: $played of $limit';
  }

  @override
  String get greeting => 'Good Day';

  @override
  String greetingNamed(String name) {
    return 'Good Day, $name';
  }

  @override
  String helpCallEmergencyBody(String number) {
    return 'This will call $number for an ambulance, police, or fire help.';
  }

  @override
  String get helpCallEmergencyTitle => 'Call Emergency Services?';

  @override
  String helpCallName(String name) {
    return 'Call $name';
  }

  @override
  String helpDialFailed(String number) {
    return 'Could not open the phone. Please dial $number.';
  }

  @override
  String helpEmergencyServices(String number) {
    return 'Emergency Services ($number)';
  }

  @override
  String get helpGoBack => 'No, Go Back';

  @override
  String get helpMyContact => 'My Contact';

  @override
  String get helpNoNumber =>
      'No emergency phone number has been saved yet. Ask your caregiver to add one.';

  @override
  String get helpQueued =>
      'Your message will reach your caregiver once the phone is online. If it is urgent, please use the Call button.';

  @override
  String get helpSendFailed =>
      'Could not send the message right now. Please use the Call button.';

  @override
  String get helpSent => 'Your caregiver has been told. Help is on the way.';

  @override
  String get helpSpeechNoContact =>
      'You are safe. Tap Tell My Caregiver to send a message for help.';

  @override
  String helpSpeechWithContact(String name) {
    return 'You are safe. Tap the big green button to call $name. Or tap Tell My Caregiver to send a message for help.';
  }

  @override
  String get helpStayCalm => 'Stay calm. Help is one tap away.';

  @override
  String get helpSubtitle => 'Call caregiver or doctor';

  @override
  String get helpTellCaregiver => 'Tell My Caregiver I Need Help';

  @override
  String get helpTitle => 'Help & Emergency';

  @override
  String get helpUnreachable =>
      'Could not reach your caregiver from the app. Please use the Call button.';

  @override
  String helpYesCall(String number) {
    return 'Yes, Call $number';
  }

  @override
  String homeSpeech(String greeting, String date) {
    return '$greeting Today is $date. Tap a large button to open Memory Lane, My People, My Journal, Cognitive Games, Daily Schedule, Reminders, Profile, or Help and Emergency.';
  }

  @override
  String get homeTitle => 'My Home';

  @override
  String get iNeedHelp => 'I Need Help';

  @override
  String get itemBicycle => 'Bicycle';

  @override
  String get itemBook => 'Book';

  @override
  String get itemCake => 'Cake';

  @override
  String get itemCar => 'Car';

  @override
  String get itemChair => 'Chair';

  @override
  String get itemClock => 'Clock';

  @override
  String get itemDog => 'Dog';

  @override
  String get itemFlower => 'Flower';

  @override
  String get itemHeart => 'Heart';

  @override
  String get itemHouse => 'House';

  @override
  String get itemKey => 'Key';

  @override
  String get itemLeaf => 'Leaf';

  @override
  String get itemMusic => 'Music';

  @override
  String get itemPhone => 'Phone';

  @override
  String get itemStar => 'Star';

  @override
  String get itemSun => 'Sun';

  @override
  String get itemTeaCup => 'Tea Cup';

  @override
  String get itemUmbrella => 'Umbrella';

  @override
  String get journalAddPhoto => 'Add a photo';

  @override
  String get journalChangeEntry => 'Change Entry';

  @override
  String get journalChoosePhoto => 'Choose from My Photos';

  @override
  String get journalEmptyMessage =>
      'Write your first thought below. Only you and your caregiver can see it.';

  @override
  String get journalEmptyTitle => 'Your Journal Is Empty';

  @override
  String get journalEntryOptions => 'Entry options';

  @override
  String get journalFromCaregiver => 'From your caregiver';

  @override
  String get journalHint => 'Write a thought…';

  @override
  String get journalHowTo => 'How to use My Journal';

  @override
  String get journalLoadErrorTitle => 'Could Not Load Your Journal';

  @override
  String get journalMicPermission =>
      'Please allow the microphone to record a voice note.';

  @override
  String get journalNotReadyMessage =>
      'Your journal will be available once your caregiver finishes setting up your profile.';

  @override
  String get journalNotReadyTitle => 'Journal Not Ready Yet';

  @override
  String get journalNothingToSave =>
      'Write something, add a photo, or record your voice first.';

  @override
  String get journalPhotoAdded => 'Photo added';

  @override
  String get journalPhotoError =>
      'Could not open photos. Please check the app permissions.';

  @override
  String get journalPlayError => 'Could not play this voice note.';

  @override
  String get journalPlayVoice => 'Play Voice Note';

  @override
  String journalPlayVoiceDuration(String duration) {
    return 'Play Voice Note ($duration)';
  }

  @override
  String get journalQueuedUpload =>
      'Saved. It will upload to your family when the phone is back online.';

  @override
  String get journalRecordSaveError => 'Could not save the recording.';

  @override
  String get journalRecordStartError =>
      'Could not start recording on this device.';

  @override
  String get journalRecordVoice => 'Record your voice';

  @override
  String get journalRecording => 'Recording… tap the red button to stop';

  @override
  String get journalRemoveError => 'Could not remove this entry.';

  @override
  String get journalRemoveMessage => 'It will be removed from your journal.';

  @override
  String get journalRemovePhoto => 'Remove photo';

  @override
  String get journalRemoveTitle => 'Remove This Entry?';

  @override
  String get journalRemoveVoice => 'Remove voice note';

  @override
  String get journalRemoved => 'Entry removed.';

  @override
  String get journalSaveError => 'Could not save this entry. Please try again.';

  @override
  String get journalSaved => 'Saved to your journal.';

  @override
  String get journalSavedOnPhone => 'Saved on this phone.';

  @override
  String get journalSpeech =>
      'My Journal. Write a thought in the box at the bottom, add a photo with the picture button, or tap the microphone to record your voice. Then tap Save.';

  @override
  String get journalStopRecording => 'Stop recording';

  @override
  String get journalTakePhoto => 'Take a Photo';

  @override
  String get journalUpdateError => 'Could not change this entry.';

  @override
  String get journalUpdated => 'Entry updated.';

  @override
  String journalVoiceChip(String duration) {
    return 'Voice note $duration';
  }

  @override
  String get journalVoiceElsewhere =>
      'This voice note is saved on another phone.';

  @override
  String get keepIt => 'Keep It';

  @override
  String get language => 'Language';

  @override
  String get languageSyncLater =>
      'Language changed on this phone. It will sync later.';

  @override
  String get levelEasy => 'Easy';

  @override
  String get levelHarder => 'Harder';

  @override
  String get levelMedium => 'Medium';

  @override
  String get listen => 'Listen';

  @override
  String get lockScreen => 'Lock screen';

  @override
  String get lockScreenButton => 'Lock Screen';

  @override
  String matchingCardDown(int position) {
    return 'Card $position, face down';
  }

  @override
  String matchingCardFace(int position, String item) {
    return 'Card $position, $item';
  }

  @override
  String get matchingFindPair => 'Now find the matching card.';

  @override
  String get matchingMatch => 'A match! Lovely.';

  @override
  String get matchingNoMatch => 'Not a match. Let\'s try again.';

  @override
  String matchingPairsFound(int found, int total) {
    return '$found of $total pairs found';
  }

  @override
  String get matchingStart => 'Tap any card to begin.';

  @override
  String get matchingTapAnother => 'Tap another card.';

  @override
  String get memoryAlbumEmptyMessage =>
      'Tap All Albums above to view your other family memories.';

  @override
  String get memoryAlbumEmptyTitle => 'No Photos in This Album Yet';

  @override
  String get memoryAllAlbums => 'All Albums';

  @override
  String get memoryEmptyMessage =>
      'Ask your caregiver to add and approve family photos, familiar places, and stories.';

  @override
  String get memoryEmptyTitle => 'Your Memory Lane Is Empty';

  @override
  String memoryGentleThought(String prompt) {
    return 'Gentle thought: $prompt';
  }

  @override
  String get memoryLaneSpeech =>
      'Memory Lane. Enjoy family photographs, life stories, and familiar places at your own pace.';

  @override
  String get memoryLaneSubtitle => 'Family photos & stories';

  @override
  String get memoryLaneTitle => 'Memory Lane';

  @override
  String get memoryListen => 'Listen to This Memory';

  @override
  String get memoryLoadErrorTitle => 'Could Not Load Memories';

  @override
  String get memoryNoAlbumsMessage =>
      'Once a caregiver adds approved family photos and stories, they will appear here.';

  @override
  String get memoryNoAlbumsTitle => 'No Memory Albums Ready Yet';

  @override
  String get memoryReadAloud => 'Read Story Aloud';

  @override
  String memoryYourRelation(String name, String relationship) {
    return '$name, your $relationship';
  }

  @override
  String get myJournalSubtitle => 'Notes & voice thoughts';

  @override
  String get myJournalTitle => 'My Journal';

  @override
  String get myPeopleSubtitle => 'Familiar faces';

  @override
  String get myPeopleTitle => 'My People';

  @override
  String get next => 'Next';

  @override
  String get notNow => 'Not Now';

  @override
  String get openSettings => 'Open Settings';

  @override
  String get peopleCategoryEmptyMessage => 'Tap All to see everyone.';

  @override
  String get peopleCategoryEmptyTitle => 'No One in This Category';

  @override
  String get peopleEmptyMessage =>
      'Ask your caregiver to add photos of your family and friends.';

  @override
  String get peopleEmptyTitle => 'No Familiar People Yet';

  @override
  String get peopleHearName => 'Hear Name & Relationship';

  @override
  String get peopleHowTo => 'How to use My People';

  @override
  String peopleIndex(int index, int total) {
    return 'Person $index of $total';
  }

  @override
  String get peopleLoadErrorTitle => 'Could Not Load My People';

  @override
  String get peopleNextPerson => 'Next Person';

  @override
  String get peopleNoneAddedMessage =>
      'Your caregiver can add family members and friends with photos and voice introductions.';

  @override
  String get peopleNoneAddedTitle => 'No Familiar People Added Yet';

  @override
  String get peoplePlayIntro => 'Play Voice Introduction';

  @override
  String get peopleSpeech =>
      'My People. Tap any photograph to hear their name and how you know them.';

  @override
  String peopleTapPhotoHint(String name, String relationship) {
    return 'Tap photo to hear $name, your $relationship';
  }

  @override
  String get peopleTapToHear => 'Tap to Hear';

  @override
  String peopleThisIs(String name, String relationship) {
    return 'This is $name, your $relationship.';
  }

  @override
  String get photoGettingReady => 'Getting the pictures ready…';

  @override
  String get photoHintShown => 'Look inside the glowing circle.';

  @override
  String photoLevel(int level) {
    return 'Picture level $level of 10';
  }

  @override
  String photoPictureSemantics(String picture) {
    return '$picture. Tap where something changed.';
  }

  @override
  String get photoShowHint => 'Show Me a Hint';

  @override
  String get previous => 'Previous';

  @override
  String profileSpeech(String name) {
    return 'Your profile, $name. Here you can make the text bigger, use stronger colours, turn reading aloud on or off, and choose your language.';
  }

  @override
  String get profileSubtitle => 'Text size & language';

  @override
  String get profileTitle => 'Profile';

  @override
  String get readAloud => 'Read Aloud';

  @override
  String get readAloudHint => 'Speak cards, reminders and instructions';

  @override
  String get readAloudOff =>
      'Read aloud is turned off. You can turn it on in Profile.';

  @override
  String get readAloudOn => 'Read aloud is on.';

  @override
  String get readAloudTooltip => 'Read aloud';

  @override
  String get readScreenAloud => 'Read screen aloud';

  @override
  String reminderAtSpeech(String message, String time) {
    return '$message. At $time.';
  }

  @override
  String get reminderSnoozeSpeech =>
      'Okay. I will remind you again in 15 minutes.';

  @override
  String reminderSpeech(String text) {
    return 'Reminder. $text';
  }

  @override
  String get reminders15Min => 'In 15 Min';

  @override
  String get remindersAllSetMessage => 'There are no reminders right now.';

  @override
  String get remindersAllSetTitle => 'You Are All Set';

  @override
  String get remindersComingUp => 'Coming Up';

  @override
  String get remindersDoneToday => 'Done Today';

  @override
  String get remindersGotIt => 'Got It';

  @override
  String get remindersListen => 'Listen to reminder';

  @override
  String get remindersLoadErrorTitle => 'Could Not Load Reminders';

  @override
  String get remindersMovedLater => 'Moved to later';

  @override
  String get remindersNoneMessage =>
      'Your caregiver can set gentle reminders for you here.';

  @override
  String get remindersNoneTitle => 'No Reminders Yet';

  @override
  String get remindersNow => 'Now';

  @override
  String get remindersSubtitle => 'Upcoming alerts';

  @override
  String get remindersTitle => 'Reminders';

  @override
  String get remove => 'Remove';

  @override
  String get routineCalling => 'Calling Family';

  @override
  String get routineMorning => 'Morning Routine';

  @override
  String get routinePlanting => 'Planting a Flower';

  @override
  String get routineTea => 'Making Tea';

  @override
  String get routineWalk => 'Going for a Walk';

  @override
  String get safeAllowAllTheTime =>
      'To keep you safe even when this app is closed, choose \"Allow all the time\" for Location in the next screen.';

  @override
  String get safeConsentMessage =>
      'Your family would like to know where you are when you go out, so they can help if you need them.';

  @override
  String safeConsentQuestion(String message) {
    return '$message Is that all right?';
  }

  @override
  String get safeLocationOff =>
      'Location is turned off for this app. A caregiver can help turn it on in Settings.';

  @override
  String get safeOneMoreStep => 'One More Step';

  @override
  String get safeShareSwitch => 'Share My Location';

  @override
  String get safeShareSwitchHint =>
      'Lets your family know if you leave your safe area';

  @override
  String get safeSharingActive =>
      'Sharing your location with your family. You can stop this in Profile.';

  @override
  String get safeStayingSafe => 'Staying Safe';

  @override
  String get safeYesShare => 'Yes, Share My Location';

  @override
  String get save => 'Save';

  @override
  String get saving => 'Saving…';

  @override
  String scheduleActivitySpeech(String time, String activity) {
    return 'At $time, $activity.';
  }

  @override
  String scheduleDoneSpeech(String activity) {
    return 'Well done. $activity is marked as done.';
  }

  @override
  String get scheduleHelpAsked => 'Your caregiver has been asked to help.';

  @override
  String scheduleLaterSpeech(String activity) {
    return 'Okay. We will do $activity a little later.';
  }

  @override
  String get scheduleLoadErrorTitle => 'Could Not Load Today’s Plan';

  @override
  String scheduleNextIs(String activity, String time) {
    return 'Next is $activity at $time.';
  }

  @override
  String get scheduleNoneMessage =>
      'Your caregiver can add your daily activities here.';

  @override
  String get scheduleNoneTitle => 'No Schedule Yet';

  @override
  String get scheduleNothingElse => 'There is nothing else planned for today.';

  @override
  String get scheduleNothingTodayMessage => 'Enjoy a restful day.';

  @override
  String get scheduleNothingTodayTitle => 'Nothing Planned Today';

  @override
  String get scheduleReadPlan => 'Read today’s plan aloud';

  @override
  String get scheduleSubtitle => 'Today’s activities';

  @override
  String get scheduleTitle => 'Daily Schedule';

  @override
  String scheduleTodayIs(String date, String next) {
    return 'Today is $date. $next';
  }

  @override
  String get scheduleTodaysActivities => 'Today’s Activities';

  @override
  String get sequenceAllInOrder => 'All in order!';

  @override
  String get sequenceChoose => 'Choose from these';

  @override
  String get sequenceListen => 'Listen to the Steps';

  @override
  String get sequenceLookAtSteps =>
      'Look at these steps. Take as long as you like.';

  @override
  String get sequenceNotQuite => 'Not quite. Which step comes next?';

  @override
  String get sequenceReady => 'I\'m Ready';

  @override
  String get sequenceShowAgain => 'Show Me the Steps Again';

  @override
  String sequenceStepSlot(int number) {
    return 'Step $number';
  }

  @override
  String sequenceStepSpeech(int number, String step) {
    return 'Step $number, $step.';
  }

  @override
  String get sequenceTapFirst => 'Tap the first step.';

  @override
  String get sequenceWhatNext => 'Yes! What comes next?';

  @override
  String get sequenceYourOrder => 'Your order';

  @override
  String get statusDone => 'Done';

  @override
  String get statusLater => 'Later';

  @override
  String get statusMissed => 'Missed';

  @override
  String get statusToDo => 'To Do';

  @override
  String get stepAddTea => 'Add tea leaves';

  @override
  String get stepBath => 'Take a bath';

  @override
  String get stepBoilWater => 'Boil the water';

  @override
  String get stepBreakfast => 'Eat breakfast';

  @override
  String get stepBrushTeeth => 'Brush teeth';

  @override
  String get stepComeHome => 'Come back home';

  @override
  String get stepCoverSoil => 'Cover with soil';

  @override
  String get stepDigHole => 'Dig a hole';

  @override
  String get stepDressed => 'Get dressed';

  @override
  String get stepDrinkWater => 'Drink some water';

  @override
  String get stepFillKettle => 'Fill the kettle';

  @override
  String get stepFindName => 'Find the name';

  @override
  String get stepFlowerBlooms => 'Flower blooms';

  @override
  String get stepLockDoor => 'Lock the door';

  @override
  String get stepPickPhone => 'Pick up the phone';

  @override
  String get stepPlaceSeed => 'Place the seed';

  @override
  String get stepPourCup => 'Pour into a cup';

  @override
  String get stepPressCall => 'Press call';

  @override
  String get stepSayGoodbye => 'Say goodbye';

  @override
  String get stepSayHello => 'Say hello';

  @override
  String get stepShoes => 'Put on shoes';

  @override
  String get stepSipEnjoy => 'Sip and enjoy';

  @override
  String get stepWakeUp => 'Wake up';

  @override
  String get stepWalkPark => 'Walk in the park';

  @override
  String get stepWaterSoil => 'Water the soil';

  @override
  String get stop => 'Stop';

  @override
  String get strongerColours => 'Stronger Colours';

  @override
  String get strongerColoursHint => 'High contrast for easier reading';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get darkModeHint => 'Dark background, softer on the eyes at night';

  @override
  String syncFilesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files waiting',
      one: '1 file waiting',
    );
    return '$_temp0';
  }

  @override
  String get syncOffline =>
      'Offline. Your changes are saved on this phone and will sync when you are back online.';

  @override
  String get syncSaved => 'All changes saved.';

  @override
  String syncStillWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files are still waiting to upload. Will retry.',
      one: '1 file is still waiting to upload. Will retry.',
    );
    return '$_temp0';
  }

  @override
  String get syncSyncing => 'Syncing your changes…';

  @override
  String get textSize => 'Text Size';

  @override
  String get textSizeLarge => 'Large';

  @override
  String get textSizeLargest => 'Largest';

  @override
  String get textSizeNormal => 'Normal';

  @override
  String get thankYou => 'Thank you.';

  @override
  String get today => 'Today';

  @override
  String get toggleLargerText => 'Toggle larger text';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get healthTitle => 'Sleep & Activity';

  @override
  String get healthIntro =>
      'Share sleep and steps from your watch or band with your family. Your watch app (for example Fitbit, Samsung Health or Zepp) must save to Health Connect.';

  @override
  String get healthConnect => 'Connect';

  @override
  String get healthInstall => 'Install Health Connect';

  @override
  String get healthUnsupported =>
      'This works on Android phones that have Health Connect.';

  @override
  String get healthUpdateNow => 'Update Now';

  @override
  String get healthStop => 'Stop Sharing';

  @override
  String healthLastUpdated(String time) {
    return 'Last updated $time';
  }

  @override
  String healthLastNight(String duration) {
    return 'Last night: $duration of sleep';
  }

  @override
  String healthStepsToday(String steps) {
    return 'Today: $steps steps';
  }

  @override
  String get healthNoDataYet =>
      'No sleep or steps found yet. Wear your watch, and check that its app saves to Health Connect.';

  @override
  String get healthNotAllowed =>
      'Access was not allowed. Tap Connect again and turn on the switches in Health Connect.';

  @override
  String get healthSyncFailed =>
      'Could not update just now. It will try again later.';

  @override
  String get healthStopped =>
      'Sharing stopped. To remove access fully, open Health Connect settings.';

  @override
  String get sleepCardTitle => 'How you are doing';

  @override
  String sleepLastNight(String duration) {
    return 'You slept $duration last night';
  }

  @override
  String sleepDuration(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get sleepLevelGood => 'Good sleep';

  @override
  String get sleepLevelSlightlyLow => 'A little less sleep than usual';

  @override
  String get sleepLevelLow => 'Less sleep than usual';

  @override
  String get sleepLevelVeryLow => 'Much less sleep than usual';

  @override
  String get sleepTipGood => 'Well done. Keep to your usual bedtime.';

  @override
  String get sleepTipLow =>
      'Take a short rest today, and go to bed at your usual time.';

  @override
  String sleepUsual(String duration) {
    return 'You usually sleep $duration';
  }

  @override
  String get sleepWeek => 'Your sleep this week';

  @override
  String get sleepNoNightYet =>
      'Last night\'s sleep has not arrived yet. Open your band\'s app to update it.';

  @override
  String get sleepReadAloud => 'Read my sleep aloud';

  @override
  String get healthMoreTitle => 'Share more from your band';

  @override
  String get healthMoreBody =>
      'Your band can also share heart rate, blood oxygen, calories and more, and update every hour by itself.';

  @override
  String get healthMoreAllow => 'Allow';

  @override
  String get healthMoreLater => 'Not now';

  @override
  String get genderLabel => 'Gender';

  @override
  String get genderFemale => 'Female';

  @override
  String get genderMale => 'Male';

  @override
  String get genderOther => 'Other';

  @override
  String get genderNotSaid => 'Prefer not to say';

  @override
  String get aboutMeTitle => 'About Me';

  @override
  String get aboutMeIntro =>
      'Things that help others know and care for me. Fill in only what you like.';

  @override
  String get aboutMeEdit => 'Edit About Me';

  @override
  String get aboutMeEmpty =>
      'Nothing added yet. Tap Edit to tell people about yourself.';

  @override
  String get aboutMeSaved => 'Saved.';

  @override
  String get aboutMeSave => 'Save';

  @override
  String get aboutMeCancel => 'Cancel';

  @override
  String get aboutHometown => 'Where I grew up';

  @override
  String get aboutLanguages => 'Languages I speak';

  @override
  String get aboutWork => 'Work I did';

  @override
  String get aboutFamily => 'People who matter to me';

  @override
  String get aboutInterests => 'Things I enjoy';

  @override
  String get aboutMusic => 'Music I love';

  @override
  String get aboutFood => 'Food and drink I like';

  @override
  String get aboutRoutine => 'My daily routine';

  @override
  String get aboutCalms => 'What helps when I\'m upset';

  @override
  String get aboutUpsets => 'What worries or upsets me';

  @override
  String get aboutFaith => 'Faith and festivals';

  @override
  String get aboutOther => 'Anything else';

  @override
  String get addOnsTitle => 'Add-ons';

  @override
  String get addOnsIntro =>
      'Extra features that use a device, like a watch or tags. Turn on only what you have.';

  @override
  String get addOnWatchTitle => 'Watch or band';

  @override
  String get addOnWatchDesc => 'Sleep and steps from your watch';

  @override
  String get addOnNfcTitle => 'Tap tags';

  @override
  String get addOnNfcDesc =>
      'Touch your phone to a tag for medicine, messages, music or help';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get nfcReady => 'Ready. Hold your phone near a tag.';

  @override
  String get nfcOff => 'NFC is off. Turn it on in your phone\'s settings.';

  @override
  String get nfcUnsupported => 'This phone can\'t read tags.';

  @override
  String nfcTagsSetUp(int count) {
    return '$count tags set up';
  }

  @override
  String get nfcUnknownTag =>
      'This tag isn\'t set up yet. Ask your family to set it up.';

  @override
  String get nfcMedTitle => 'Medicine';

  @override
  String nfcMedTake(String name) {
    return 'Time for $name';
  }

  @override
  String get nfcMedTookIt => 'I Took It';

  @override
  String get nfcMedNotNow => 'Not Now';

  @override
  String get nfcMedLogged => 'Well done. I\'ve noted it.';

  @override
  String nfcMedAlreadyTaken(String time) {
    return 'You already took this at $time. Please don\'t take it again now.';
  }

  @override
  String get nfcVoiceTitle => 'A message for you';

  @override
  String get nfcPlay => 'Play Again';

  @override
  String get nfcTextTitle => 'A note for you';

  @override
  String get nfcReadAloud => 'Read Aloud';

  @override
  String get nfcMusicTitle => 'Your music';

  @override
  String get nfcOpenMusic => 'Play Music';

  @override
  String get nfcEmergencyTitle => 'If you need help';

  @override
  String nfcCallName(String name) {
    return 'Call $name';
  }

  @override
  String get nfcCall112 => 'Call 112';

  @override
  String get nfcClose => 'Close';
}
