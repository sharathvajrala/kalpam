import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('te'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Kalpam'**
  String get appTitle;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Your sankalpam — every day, every vratam'**
  String get tagline;

  /// No description provided for @tabToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get tabToday;

  /// No description provided for @tabSannidhanam.
  ///
  /// In en, this message translates to:
  /// **'Sannidhanam'**
  String get tabSannidhanam;

  /// No description provided for @tabGrantham.
  ///
  /// In en, this message translates to:
  /// **'Grantham'**
  String get tabGrantham;

  /// No description provided for @tabBhajans.
  ///
  /// In en, this message translates to:
  /// **'Bhajans'**
  String get tabBhajans;

  /// No description provided for @tabGroups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get tabGroups;

  /// No description provided for @tabEvents.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get tabEvents;

  /// No description provided for @eventsDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Temple and community listings near your city. Kalpam lists, does not organize.'**
  String get eventsDisclaimer;

  /// No description provided for @eventsNoListings.
  ///
  /// In en, this message translates to:
  /// **'No listings for this city yet.'**
  String get eventsNoListings;

  /// No description provided for @eventsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Events could not be loaded. Please check your connection.'**
  String get eventsLoadFailed;

  /// No description provided for @eventsRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get eventsRetry;

  /// No description provided for @eventsCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get eventsCall;

  /// No description provided for @eventsCalendar.
  ///
  /// In en, this message translates to:
  /// **'Add to Calendar'**
  String get eventsCalendar;

  /// No description provided for @eventsShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get eventsShare;

  /// No description provided for @eventsSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get eventsSource;

  /// No description provided for @eventsSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit an Event'**
  String get eventsSubmit;

  /// No description provided for @eventsSubmitDesc.
  ///
  /// In en, this message translates to:
  /// **'Know of a temple event? Tell us — we verify it before listing.'**
  String get eventsSubmitDesc;

  /// No description provided for @tabNews.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get tabNews;

  /// No description provided for @newsDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Temple news from official temple sources, summarised by Kalpam. Tap any item to read the original.'**
  String get newsDisclaimer;

  /// No description provided for @newsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No temple news right now.'**
  String get newsEmpty;

  /// No description provided for @newsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'News could not be loaded. Please check your connection.'**
  String get newsLoadFailed;

  /// No description provided for @newsRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get newsRetry;

  /// No description provided for @newsSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get newsSource;

  /// No description provided for @newsLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest news'**
  String get newsLatest;

  /// No description provided for @newsNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newsNew;

  /// No description provided for @briefTitle.
  ///
  /// In en, this message translates to:
  /// **'Ghanta Naadam — Temple News'**
  String get briefTitle;

  /// No description provided for @briefOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to listen'**
  String get briefOffline;

  /// No description provided for @subhodayam.
  ///
  /// In en, this message translates to:
  /// **'Subhodayam'**
  String get subhodayam;

  /// No description provided for @subhaSayantram.
  ///
  /// In en, this message translates to:
  /// **'Subha Sayantram'**
  String get subhaSayantram;

  /// No description provided for @myGod.
  ///
  /// In en, this message translates to:
  /// **'My God'**
  String get myGod;

  /// No description provided for @dailyPooja.
  ///
  /// In en, this message translates to:
  /// **'Daily Pooja'**
  String get dailyPooja;

  /// No description provided for @chanting.
  ///
  /// In en, this message translates to:
  /// **'Chanting'**
  String get chanting;

  /// No description provided for @joinSankalpam.
  ///
  /// In en, this message translates to:
  /// **'Join the Sankalpam'**
  String get joinSankalpam;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @dayOf.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of {total}'**
  String dayOf(int day, int total);

  /// No description provided for @daysToPeak.
  ///
  /// In en, this message translates to:
  /// **'{days} days to {peak}'**
  String daysToPeak(int days, String peak);

  /// No description provided for @peakToday.
  ///
  /// In en, this message translates to:
  /// **'{peak} is today'**
  String peakToday(String peak);

  /// No description provided for @startsIn.
  ///
  /// In en, this message translates to:
  /// **'Begins in {days} days'**
  String startsIn(int days);

  /// No description provided for @seasonClosing.
  ///
  /// In en, this message translates to:
  /// **'Season complete — Udyapanam'**
  String get seasonClosing;

  /// No description provided for @nextFlagship.
  ///
  /// In en, this message translates to:
  /// **'Next: {name}'**
  String nextFlagship(String name);

  /// No description provided for @todayKatha.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Katha'**
  String get todayKatha;

  /// No description provided for @todayBhajan.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Bhajan'**
  String get todayBhajan;

  /// No description provided for @seasonPooja.
  ///
  /// In en, this message translates to:
  /// **'Season Pooja'**
  String get seasonPooja;

  /// No description provided for @samagriChecklist.
  ///
  /// In en, this message translates to:
  /// **'Samagri checklist'**
  String get samagriChecklist;

  /// No description provided for @panchangam.
  ///
  /// In en, this message translates to:
  /// **'Panchangam'**
  String get panchangam;

  /// No description provided for @tithi.
  ///
  /// In en, this message translates to:
  /// **'Tithi'**
  String get tithi;

  /// No description provided for @nakshatram.
  ///
  /// In en, this message translates to:
  /// **'Nakshatram'**
  String get nakshatram;

  /// No description provided for @yogam.
  ///
  /// In en, this message translates to:
  /// **'Yogam'**
  String get yogam;

  /// No description provided for @karanam.
  ///
  /// In en, this message translates to:
  /// **'Karanam'**
  String get karanam;

  /// No description provided for @masam.
  ///
  /// In en, this message translates to:
  /// **'Masam'**
  String get masam;

  /// No description provided for @samvatsaram.
  ///
  /// In en, this message translates to:
  /// **'Samvatsaram'**
  String get samvatsaram;

  /// No description provided for @sunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get sunrise;

  /// No description provided for @sunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get sunset;

  /// No description provided for @rahuKalam.
  ///
  /// In en, this message translates to:
  /// **'Rahu Kalam'**
  String get rahuKalam;

  /// No description provided for @yamagandam.
  ///
  /// In en, this message translates to:
  /// **'Yamagandam'**
  String get yamagandam;

  /// No description provided for @gulikaKalam.
  ///
  /// In en, this message translates to:
  /// **'Gulika Kalam'**
  String get gulikaKalam;

  /// No description provided for @until.
  ///
  /// In en, this message translates to:
  /// **'until {time}'**
  String until(String time);

  /// No description provided for @todayVratam.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Vratam'**
  String get todayVratam;

  /// No description provided for @weekdayGod.
  ///
  /// In en, this message translates to:
  /// **'Today\'s God'**
  String get weekdayGod;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @joined.
  ///
  /// In en, this message translates to:
  /// **'Joined'**
  String get joined;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @chooseCity.
  ///
  /// In en, this message translates to:
  /// **'Choose your city'**
  String get chooseCity;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @elderMode.
  ///
  /// In en, this message translates to:
  /// **'Elder Mode'**
  String get elderMode;

  /// No description provided for @elderModeDesc.
  ///
  /// In en, this message translates to:
  /// **'Bigger text, spoken guidance and Watch Mode by default'**
  String get elderModeDesc;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @gotra.
  ///
  /// In en, this message translates to:
  /// **'Gotra'**
  String get gotra;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @chooseGod.
  ///
  /// In en, this message translates to:
  /// **'Choose your God'**
  String get chooseGod;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Kalpam'**
  String get welcome;

  /// No description provided for @begin.
  ///
  /// In en, this message translates to:
  /// **'Begin'**
  String get begin;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'optional'**
  String get optional;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @aboutYou.
  ///
  /// In en, this message translates to:
  /// **'For your Sankalpam'**
  String get aboutYou;

  /// No description provided for @aboutYouDesc.
  ///
  /// In en, this message translates to:
  /// **'Your name, gotra and city are spoken in every Sankalpam. They stay on this phone.'**
  String get aboutYouDesc;

  /// No description provided for @modeHandsOn.
  ///
  /// In en, this message translates to:
  /// **'Hands-on Pooja'**
  String get modeHandsOn;

  /// No description provided for @modeHandsOnDesc.
  ///
  /// In en, this message translates to:
  /// **'Perform every upachara yourself'**
  String get modeHandsOnDesc;

  /// No description provided for @modeWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch Mode'**
  String get modeWatch;

  /// No description provided for @modeWatchDesc.
  ///
  /// In en, this message translates to:
  /// **'The pooja is performed for you, like a temple deeparadhana'**
  String get modeWatchDesc;

  /// No description provided for @chooseLength.
  ///
  /// In en, this message translates to:
  /// **'Pooja length'**
  String get chooseLength;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String minutes(int n);

  /// No description provided for @choosePooja.
  ///
  /// In en, this message translates to:
  /// **'Choose your pooja'**
  String get choosePooja;

  /// No description provided for @ayyappaPooja.
  ///
  /// In en, this message translates to:
  /// **'Ayyappa Pooja'**
  String get ayyappaPooja;

  /// No description provided for @iconDeepam.
  ///
  /// In en, this message translates to:
  /// **'Deepam'**
  String get iconDeepam;

  /// No description provided for @iconPushpam.
  ///
  /// In en, this message translates to:
  /// **'Pushpam'**
  String get iconPushpam;

  /// No description provided for @iconAbhishekam.
  ///
  /// In en, this message translates to:
  /// **'Abhishekam'**
  String get iconAbhishekam;

  /// No description provided for @iconDhoopam.
  ///
  /// In en, this message translates to:
  /// **'Dhoopam'**
  String get iconDhoopam;

  /// No description provided for @iconAarathi.
  ///
  /// In en, this message translates to:
  /// **'Aarathi'**
  String get iconAarathi;

  /// No description provided for @iconBell.
  ///
  /// In en, this message translates to:
  /// **'Bell'**
  String get iconBell;

  /// No description provided for @iconShankham.
  ///
  /// In en, this message translates to:
  /// **'Shankham'**
  String get iconShankham;

  /// No description provided for @iconCoconut.
  ///
  /// In en, this message translates to:
  /// **'Coconut'**
  String get iconCoconut;

  /// No description provided for @iconNaivedyam.
  ///
  /// In en, this message translates to:
  /// **'Naivedyam'**
  String get iconNaivedyam;

  /// No description provided for @iconOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get iconOffer;

  /// No description provided for @hintTapIcon.
  ///
  /// In en, this message translates to:
  /// **'Tap the glowing icon'**
  String get hintTapIcon;

  /// No description provided for @actionStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get actionStop;

  /// No description provided for @actionRunning.
  ///
  /// In en, this message translates to:
  /// **'{name}: offering now'**
  String actionRunning(String name);

  /// No description provided for @tapWait.
  ///
  /// In en, this message translates to:
  /// **'Please wait, or tap Stop'**
  String get tapWait;

  /// No description provided for @hintNamePause.
  ///
  /// In en, this message translates to:
  /// **'Say your gotram and name now'**
  String get hintNamePause;

  /// No description provided for @seekBack10.
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get seekBack10;

  /// No description provided for @seekForward10.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get seekForward10;

  /// No description provided for @stopPooja.
  ///
  /// In en, this message translates to:
  /// **'Stop pooja'**
  String get stopPooja;

  /// No description provided for @preparingSanctum.
  ///
  /// In en, this message translates to:
  /// **'Preparing your Sannidhanam…'**
  String get preparingSanctum;

  /// No description provided for @loopForever.
  ///
  /// In en, this message translates to:
  /// **'Loop'**
  String get loopForever;

  /// No description provided for @playsLabel.
  ///
  /// In en, this message translates to:
  /// **'Plays'**
  String get playsLabel;

  /// No description provided for @poojaStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped. Press play to continue from this step.'**
  String get poojaStopped;

  /// No description provided for @playRitual.
  ///
  /// In en, this message translates to:
  /// **'Play the morning ritual'**
  String get playRitual;

  /// No description provided for @sankalpamCompleted.
  ///
  /// In en, this message translates to:
  /// **'Sankalpam completed'**
  String get sankalpamCompleted;

  /// No description provided for @archanaCompletedClosing.
  ///
  /// In en, this message translates to:
  /// **'Sarve Jana Sukhino Bhavantu — Archana completed'**
  String get archanaCompletedClosing;

  /// No description provided for @archanaCompleted.
  ///
  /// In en, this message translates to:
  /// **'Archana completed'**
  String get archanaCompleted;

  /// No description provided for @hintAartiArmed.
  ///
  /// In en, this message translates to:
  /// **'Move the aarti plate in circles around Swamy'**
  String get hintAartiArmed;

  /// No description provided for @beginPooja.
  ///
  /// In en, this message translates to:
  /// **'Begin Pooja'**
  String get beginPooja;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {n} of {total}'**
  String stepOf(int n, int total);

  /// No description provided for @doItForMe.
  ///
  /// In en, this message translates to:
  /// **'Do this for me'**
  String get doItForMe;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @endPooja.
  ///
  /// In en, this message translates to:
  /// **'End pooja'**
  String get endPooja;

  /// No description provided for @poojaComplete.
  ///
  /// In en, this message translates to:
  /// **'Pooja complete'**
  String get poojaComplete;

  /// No description provided for @poojaCompleteMsg.
  ///
  /// In en, this message translates to:
  /// **'May {god} bless you and your family.'**
  String poojaCompleteMsg(String god);

  /// No description provided for @yourSankalpam.
  ///
  /// In en, this message translates to:
  /// **'Your Sankalpam'**
  String get yourSankalpam;

  /// No description provided for @listen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get listen;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @placeholderSanctum.
  ///
  /// In en, this message translates to:
  /// **'Preview sanctum — 3D idol coming soon'**
  String get placeholderSanctum;

  /// No description provided for @placeholderIdol3d.
  ///
  /// In en, this message translates to:
  /// **'3D sanctum — idol art is a placeholder'**
  String get placeholderIdol3d;

  /// No description provided for @recordingSoon.
  ///
  /// In en, this message translates to:
  /// **'Recording coming soon'**
  String get recordingSoon;

  /// No description provided for @parayanamToday.
  ///
  /// In en, this message translates to:
  /// **'Parayanam today'**
  String get parayanamToday;

  /// No description provided for @allStotras.
  ///
  /// In en, this message translates to:
  /// **'All stotras'**
  String get allStotras;

  /// No description provided for @poojaVidhanams.
  ///
  /// In en, this message translates to:
  /// **'Pooja Vidhanams'**
  String get poojaVidhanams;

  /// No description provided for @sung.
  ///
  /// In en, this message translates to:
  /// **'Sung'**
  String get sung;

  /// No description provided for @learnMode.
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get learnMode;

  /// No description provided for @repeatLine.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeatLine;

  /// No description provided for @japaCounter.
  ///
  /// In en, this message translates to:
  /// **'Japa'**
  String get japaCounter;

  /// No description provided for @meaning.
  ///
  /// In en, this message translates to:
  /// **'Meaning'**
  String get meaning;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @malaDone.
  ///
  /// In en, this message translates to:
  /// **'Mala complete · {count}'**
  String malaDone(int count);

  /// No description provided for @sampleText.
  ///
  /// In en, this message translates to:
  /// **'Sample text — full verified text coming soon'**
  String get sampleText;

  /// No description provided for @seasonPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Season playlist'**
  String get seasonPlaylist;

  /// No description provided for @lyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get lyrics;

  /// No description provided for @allBhajans.
  ///
  /// In en, this message translates to:
  /// **'All bhajans'**
  String get allBhajans;

  /// No description provided for @familyCircles.
  ///
  /// In en, this message translates to:
  /// **'Family Circles'**
  String get familyCircles;

  /// No description provided for @familyCirclesDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep a vratam or mala together and see each other\'s day count.'**
  String get familyCirclesDesc;

  /// No description provided for @guruswamyGroups.
  ///
  /// In en, this message translates to:
  /// **'Guruswamy Groups'**
  String get guruswamyGroups;

  /// No description provided for @guruswamyDesc.
  ///
  /// In en, this message translates to:
  /// **'Deeksha day counts, announcements, yatra poll, Virtual Queue list and expense split.'**
  String get guruswamyDesc;

  /// No description provided for @voiceComingShort.
  ///
  /// In en, this message translates to:
  /// **'Voice coming'**
  String get voiceComingShort;

  /// No description provided for @shortRecordingNote.
  ///
  /// In en, this message translates to:
  /// **'Guruswamy recites the Archana names in this recording. The saranam text below has no recording yet.'**
  String get shortRecordingNote;

  /// No description provided for @sannidhanamWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to the Sannidhanam. Your pooja begins here.'**
  String get sannidhanamWelcome;

  /// No description provided for @stopDeeksha.
  ///
  /// In en, this message translates to:
  /// **'Stop this deeksha'**
  String get stopDeeksha;

  /// No description provided for @stopDeekshaConfirm.
  ///
  /// In en, this message translates to:
  /// **'Stop this deeksha? The days and checks kept so far are cleared.'**
  String get stopDeekshaConfirm;

  /// No description provided for @groupsOpening.
  ///
  /// In en, this message translates to:
  /// **'Groups open with Makaravilakku, 14 Jan. Pooja, chanting and trackers never need an account.'**
  String get groupsOpening;

  /// No description provided for @notifyMe.
  ///
  /// In en, this message translates to:
  /// **'Tell me when Groups open'**
  String get notifyMe;

  /// No description provided for @katha.
  ///
  /// In en, this message translates to:
  /// **'Katha'**
  String get katha;

  /// No description provided for @samagri.
  ///
  /// In en, this message translates to:
  /// **'Samagri'**
  String get samagri;

  /// No description provided for @sankalpam.
  ///
  /// In en, this message translates to:
  /// **'Sankalpam'**
  String get sankalpam;

  /// No description provided for @vidhanam.
  ///
  /// In en, this message translates to:
  /// **'Vidhanam'**
  String get vidhanam;

  /// No description provided for @tracker.
  ///
  /// In en, this message translates to:
  /// **'Tracker'**
  String get tracker;

  /// No description provided for @udyapanam.
  ///
  /// In en, this message translates to:
  /// **'Udyapanam'**
  String get udyapanam;

  /// No description provided for @udyapanamIntro.
  ///
  /// In en, this message translates to:
  /// **'The Udyapanam is the conclusion of the vratam. Its closing steps are the last steps of the Vidhanam itself — when the Vidhanam is complete, the vratam is complete.'**
  String get udyapanamIntro;

  /// No description provided for @udyapanamClosingIntro.
  ///
  /// In en, this message translates to:
  /// **'The Udyapanam is the conclusion of the deeksha. When the vratam\'s days are complete, perform these closing steps here — with them, the deeksha is complete.'**
  String get udyapanamClosingIntro;

  /// No description provided for @fasting.
  ///
  /// In en, this message translates to:
  /// **'Fasting'**
  String get fasting;

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'Deeksha rules'**
  String get rules;

  /// No description provided for @morning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get morning;

  /// No description provided for @evening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get evening;

  /// No description provided for @irumudi.
  ///
  /// In en, this message translates to:
  /// **'Irumudi'**
  String get irumudi;

  /// No description provided for @irumudiFront.
  ///
  /// In en, this message translates to:
  /// **'Front pouch (Mun Kettu)'**
  String get irumudiFront;

  /// No description provided for @irumudiBack.
  ///
  /// In en, this message translates to:
  /// **'Back pouch (Pin Kettu)'**
  String get irumudiBack;

  /// No description provided for @maladharana.
  ///
  /// In en, this message translates to:
  /// **'Maladharana Mantram'**
  String get maladharana;

  /// No description provided for @startDeeksha.
  ///
  /// In en, this message translates to:
  /// **'Start my deeksha'**
  String get startDeeksha;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @deekshaDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get deekshaDays;

  /// No description provided for @deekshaDay.
  ///
  /// In en, this message translates to:
  /// **'Day {n}'**
  String deekshaDay(int n);

  /// No description provided for @streak.
  ///
  /// In en, this message translates to:
  /// **'{n} days kept in a row'**
  String streak(int n);

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{n} days left'**
  String daysLeft(int n);

  /// No description provided for @sabarimalaLive.
  ///
  /// In en, this message translates to:
  /// **'Sabarimala Live'**
  String get sabarimalaLive;

  /// No description provided for @nadaOpen.
  ///
  /// In en, this message translates to:
  /// **'Nada open'**
  String get nadaOpen;

  /// No description provided for @nadaClosed.
  ///
  /// In en, this message translates to:
  /// **'Nada closed'**
  String get nadaClosed;

  /// No description provided for @nowPooja.
  ///
  /// In en, this message translates to:
  /// **'Now: {name}'**
  String nowPooja(String name);

  /// No description provided for @nextPooja.
  ///
  /// In en, this message translates to:
  /// **'Next: {name} at {time}'**
  String nextPooja(String name, String time);

  /// No description provided for @scheduleNote.
  ///
  /// In en, this message translates to:
  /// **'Typical season schedule. Always check official TDB notices.'**
  String get scheduleNote;

  /// No description provided for @virtualQueue.
  ///
  /// In en, this message translates to:
  /// **'Book Virtual Queue on the official site'**
  String get virtualQueue;

  /// No description provided for @noVip.
  ///
  /// In en, this message translates to:
  /// **'Kalpam never sells darshan. Booking is free on the official site.'**
  String get noVip;

  /// No description provided for @annadanam.
  ///
  /// In en, this message translates to:
  /// **'Annadanam near you'**
  String get annadanam;

  /// No description provided for @templesNear.
  ///
  /// In en, this message translates to:
  /// **'Ayyappa temples and Padi Poojas'**
  String get templesNear;

  /// No description provided for @feedPending.
  ///
  /// In en, this message translates to:
  /// **'Live listings appear here once verified organisers publish them for your city.'**
  String get feedPending;

  /// No description provided for @beginUdyapanam.
  ///
  /// In en, this message translates to:
  /// **'Begin Udyapanam'**
  String get beginUdyapanam;

  /// No description provided for @certificate.
  ///
  /// In en, this message translates to:
  /// **'Completion certificate'**
  String get certificate;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @chapter.
  ///
  /// In en, this message translates to:
  /// **'Chapter {n}'**
  String chapter(int n);

  /// No description provided for @certificateText.
  ///
  /// In en, this message translates to:
  /// **'{name} completed the {vratam} of {days} days.'**
  String certificateText(int days, String name, String vratam);

  /// No description provided for @notStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get notStarted;

  /// No description provided for @openVratam.
  ///
  /// In en, this message translates to:
  /// **'Open vratam'**
  String get openVratam;

  /// No description provided for @voiceGuide.
  ///
  /// In en, this message translates to:
  /// **'Voice guide'**
  String get voiceGuide;

  /// No description provided for @devotee.
  ///
  /// In en, this message translates to:
  /// **'Devotee'**
  String get devotee;

  /// No description provided for @allGods.
  ///
  /// In en, this message translates to:
  /// **'All Gods'**
  String get allGods;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// No description provided for @gpsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your location. Please search for your city.'**
  String get gpsFailed;

  /// No description provided for @cityWhy.
  ///
  /// In en, this message translates to:
  /// **'Sunrise, tithi, Rahu Kalam and your Sankalpam are calculated for this city.'**
  String get cityWhy;

  /// No description provided for @cityNotSet.
  ///
  /// In en, this message translates to:
  /// **'Set your city'**
  String get cityNotSet;

  /// No description provided for @gotraHelp.
  ///
  /// In en, this message translates to:
  /// **'Spoken in your Sankalpam'**
  String get gotraHelp;

  /// No description provided for @janmaNakshatram.
  ///
  /// In en, this message translates to:
  /// **'Janma nakshatram'**
  String get janmaNakshatram;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @reminders.
  ///
  /// In en, this message translates to:
  /// **'Daily reminders'**
  String get reminders;

  /// No description provided for @remindersDesc.
  ///
  /// In en, this message translates to:
  /// **'A gentle reminder for your morning and evening pooja. Never during a pooja.'**
  String get remindersDesc;

  /// No description provided for @morningReminder.
  ///
  /// In en, this message translates to:
  /// **'Morning pooja'**
  String get morningReminder;

  /// No description provided for @eveningReminder.
  ///
  /// In en, this message translates to:
  /// **'Evening deepam'**
  String get eveningReminder;

  /// No description provided for @familyProfiles.
  ///
  /// In en, this message translates to:
  /// **'Family profiles'**
  String get familyProfiles;

  /// No description provided for @familyProfilesDesc.
  ///
  /// In en, this message translates to:
  /// **'Choose whose name and gotram are spoken in the Sankalpam.'**
  String get familyProfilesDesc;

  /// No description provided for @addProfile.
  ///
  /// In en, this message translates to:
  /// **'Add family member'**
  String get addProfile;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @sankalpamFor.
  ///
  /// In en, this message translates to:
  /// **'Sankalpam for {name}'**
  String sankalpamFor(String name);

  /// No description provided for @yourData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get yourData;

  /// No description provided for @yourDataDesc.
  ///
  /// In en, this message translates to:
  /// **'Everything stays on this phone. Nothing is synced unless you create an account.'**
  String get yourDataDesc;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Export my data'**
  String get exportData;

  /// No description provided for @deleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all my data'**
  String get deleteAll;

  /// No description provided for @deleteAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your profiles, trackers and settings from this phone.'**
  String get deleteAllConfirm;

  /// No description provided for @poojaHow.
  ///
  /// In en, this message translates to:
  /// **'How would you like to do the pooja?'**
  String get poojaHow;

  /// No description provided for @archana.
  ///
  /// In en, this message translates to:
  /// **'Archana'**
  String get archana;

  /// No description provided for @archanaDesc.
  ///
  /// In en, this message translates to:
  /// **'One flower for each name of Swamy'**
  String get archanaDesc;

  /// No description provided for @archanaOff.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get archanaOff;

  /// No description provided for @archanaShort.
  ///
  /// In en, this message translates to:
  /// **'Short · {n}'**
  String archanaShort(int n);

  /// No description provided for @archanaFull.
  ///
  /// In en, this message translates to:
  /// **'Full · {n}'**
  String archanaFull(int n);

  /// No description provided for @nameOf.
  ///
  /// In en, this message translates to:
  /// **'Name {n} of {total}'**
  String nameOf(int n, int total);

  /// No description provided for @countOf.
  ///
  /// In en, this message translates to:
  /// **'{n} of {total}'**
  String countOf(int n, int total);

  /// No description provided for @beingPerformed.
  ///
  /// In en, this message translates to:
  /// **'Being performed for you'**
  String get beingPerformed;

  /// No description provided for @backToToday.
  ///
  /// In en, this message translates to:
  /// **'Back to Today'**
  String get backToToday;

  /// No description provided for @sanctumPlateComing.
  ///
  /// In en, this message translates to:
  /// **'{god}\'s painted sanctum is still being prepared. Until it arrives, {god}\'s pooja runs in the simple sanctum — with {god}\'s own mantrams and steps.'**
  String sanctumPlateComing(String god);

  /// No description provided for @liquidWater.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get liquidWater;

  /// No description provided for @liquidMilk.
  ///
  /// In en, this message translates to:
  /// **'Milk'**
  String get liquidMilk;

  /// No description provided for @liquidPanchamrutam.
  ///
  /// In en, this message translates to:
  /// **'Panchamrutam'**
  String get liquidPanchamrutam;

  /// No description provided for @liquidGhee.
  ///
  /// In en, this message translates to:
  /// **'Ghee'**
  String get liquidGhee;

  /// No description provided for @hintTap.
  ///
  /// In en, this message translates to:
  /// **'Tap the sanctum'**
  String get hintTap;

  /// No description provided for @hintCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle the plate clockwise around Swamy'**
  String get hintCircle;

  /// No description provided for @hintShower.
  ///
  /// In en, this message translates to:
  /// **'Swipe up to shower flowers'**
  String get hintShower;

  /// No description provided for @hintPour.
  ///
  /// In en, this message translates to:
  /// **'Drag down, or tilt the phone, to pour'**
  String get hintPour;

  /// No description provided for @hintSwipeDown.
  ///
  /// In en, this message translates to:
  /// **'Swipe down firmly to break the coconut'**
  String get hintSwipeDown;

  /// No description provided for @hintShake.
  ///
  /// In en, this message translates to:
  /// **'Shake the phone, or tap, to ring the bell'**
  String get hintShake;

  /// No description provided for @hintBlow.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to blow the shankh'**
  String get hintBlow;

  /// No description provided for @hintWalk.
  ///
  /// In en, this message translates to:
  /// **'Sweep left and right to walk around Swamy'**
  String get hintWalk;

  /// No description provided for @hintArchana.
  ///
  /// In en, this message translates to:
  /// **'Tap or flick up to offer a flower'**
  String get hintArchana;

  /// No description provided for @dayGodTitle.
  ///
  /// In en, this message translates to:
  /// **'Day God — a god for each day'**
  String get dayGodTitle;

  /// No description provided for @dayGodDefault.
  ///
  /// In en, this message translates to:
  /// **'Recommended. Daily pooja, chanting, archana and Sankalpam follow that day\'s god.'**
  String get dayGodDefault;

  /// No description provided for @chooseMyGod.
  ///
  /// In en, this message translates to:
  /// **'Choose my god instead'**
  String get chooseMyGod;

  /// No description provided for @yourGod.
  ///
  /// In en, this message translates to:
  /// **'Your god'**
  String get yourGod;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @aboutYouOptional.
  ///
  /// In en, this message translates to:
  /// **'Both are optional. Without them the Sankalpam says \"I, your devotee\".'**
  String get aboutYouOptional;

  /// No description provided for @devoteeN.
  ///
  /// In en, this message translates to:
  /// **'Devotee {n}'**
  String devoteeN(int n);

  /// No description provided for @reminderAt.
  ///
  /// In en, this message translates to:
  /// **'Reminder {time}'**
  String reminderAt(String time);

  /// No description provided for @sankalpamForGod.
  ///
  /// In en, this message translates to:
  /// **'Sankalpam for {god}'**
  String sankalpamForGod(String god);

  /// No description provided for @speakSankalpam.
  ///
  /// In en, this message translates to:
  /// **'Speak the Sankalpam'**
  String get speakSankalpam;

  /// No description provided for @reciteArchana.
  ///
  /// In en, this message translates to:
  /// **'Read all {n} names aloud'**
  String reciteArchana(int n);

  /// No description provided for @chantingVoice.
  ///
  /// In en, this message translates to:
  /// **'Chanting voice'**
  String get chantingVoice;

  /// No description provided for @chantingVoiceDesc.
  ///
  /// In en, this message translates to:
  /// **'Used only until each recording arrives.'**
  String get chantingVoiceDesc;

  /// No description provided for @audioCredits.
  ///
  /// In en, this message translates to:
  /// **'Audio credits'**
  String get audioCredits;

  /// No description provided for @feedback.
  ///
  /// In en, this message translates to:
  /// **'Feedback'**
  String get feedback;

  /// No description provided for @placeholderVoice.
  ///
  /// In en, this message translates to:
  /// **'Guruswamy\'s voice for this is coming. Follow the text on screen.'**
  String get placeholderVoice;

  /// No description provided for @guruswamyFinishing.
  ///
  /// In en, this message translates to:
  /// **'Guruswamy is finishing this step…'**
  String get guruswamyFinishing;

  /// No description provided for @morningIncludes.
  ///
  /// In en, this message translates to:
  /// **'Sankalpam for {god} · Archana {n} names'**
  String morningIncludes(String god, int n);

  /// No description provided for @chooseByDay.
  ///
  /// In en, this message translates to:
  /// **'Choose for me by day'**
  String get chooseByDay;

  /// No description provided for @chooseByDayDesc.
  ///
  /// In en, this message translates to:
  /// **'Mon Shiva · Tue Hanuman · Wed Ayyappa · Thu Sai Baba · Fri Lakshmi · Sat Venkateswara · Sun Surya'**
  String get chooseByDayDesc;

  /// No description provided for @godByDay.
  ///
  /// In en, this message translates to:
  /// **'Today\'s God · by the day'**
  String get godByDay;

  /// No description provided for @morningRitual.
  ///
  /// In en, this message translates to:
  /// **'Morning Nitya Archana'**
  String get morningRitual;

  /// No description provided for @eveningRitual.
  ///
  /// In en, this message translates to:
  /// **'Evening Deeparadhana'**
  String get eveningRitual;

  /// No description provided for @dailyRituals.
  ///
  /// In en, this message translates to:
  /// **'Daily rituals'**
  String get dailyRituals;

  /// No description provided for @atSunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise {time}'**
  String atSunrise(String time);

  /// No description provided for @atSunset.
  ///
  /// In en, this message translates to:
  /// **'Sunset {time}'**
  String atSunset(String time);

  /// No description provided for @doneToday.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get doneToday;

  /// No description provided for @archanaFullN.
  ///
  /// In en, this message translates to:
  /// **'Full · {n} names'**
  String archanaFullN(int n);

  /// No description provided for @archanaShortN.
  ///
  /// In en, this message translates to:
  /// **'Short · {n} names'**
  String archanaShortN(int n);

  /// No description provided for @suprabhatam.
  ///
  /// In en, this message translates to:
  /// **'Suprabhatam'**
  String get suprabhatam;

  /// No description provided for @deepam.
  ///
  /// In en, this message translates to:
  /// **'Deepam'**
  String get deepam;

  /// No description provided for @aarti.
  ///
  /// In en, this message translates to:
  /// **'Aarti'**
  String get aarti;

  /// No description provided for @closingPrayer.
  ///
  /// In en, this message translates to:
  /// **'Closing prayer'**
  String get closingPrayer;

  /// No description provided for @arghyam.
  ///
  /// In en, this message translates to:
  /// **'Surya Arghyam'**
  String get arghyam;

  /// No description provided for @arghyamDesc.
  ///
  /// In en, this message translates to:
  /// **'Face the sun and offer water from cupped hands three times, then bow.'**
  String get arghyamDesc;

  /// No description provided for @deepamDesc.
  ///
  /// In en, this message translates to:
  /// **'Light the lamp before the god.'**
  String get deepamDesc;

  /// No description provided for @aartiDesc.
  ///
  /// In en, this message translates to:
  /// **'Wave the aarti in three clockwise circles.'**
  String get aartiDesc;

  /// No description provided for @closingDesc.
  ///
  /// In en, this message translates to:
  /// **'Bow down and close the day\'s worship.'**
  String get closingDesc;

  /// No description provided for @sankalpamDesc.
  ///
  /// In en, this message translates to:
  /// **'Hold akshatas in your right palm and take the day\'s Sankalpam.'**
  String get sankalpamDesc;

  /// No description provided for @offerFlower.
  ///
  /// In en, this message translates to:
  /// **'Offer a flower'**
  String get offerFlower;

  /// No description provided for @markDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get markDone;

  /// No description provided for @performInSannidhanam.
  ///
  /// In en, this message translates to:
  /// **'Perform in Sannidhanam'**
  String get performInSannidhanam;

  /// No description provided for @ritualComplete.
  ///
  /// In en, this message translates to:
  /// **'Ritual complete'**
  String get ritualComplete;

  /// No description provided for @eveningAnchor.
  ///
  /// In en, this message translates to:
  /// **'Evening reminder at'**
  String get eveningAnchor;

  /// No description provided for @anchorTime.
  ///
  /// In en, this message translates to:
  /// **'My time'**
  String get anchorTime;

  /// No description provided for @anchorSunset.
  ///
  /// In en, this message translates to:
  /// **'Local sunset'**
  String get anchorSunset;

  /// No description provided for @byGod.
  ///
  /// In en, this message translates to:
  /// **'By god'**
  String get byGod;

  /// No description provided for @byCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get byCategory;

  /// No description provided for @catSahasranamam.
  ///
  /// In en, this message translates to:
  /// **'Sahasranamam'**
  String get catSahasranamam;

  /// No description provided for @catAshtottaram.
  ///
  /// In en, this message translates to:
  /// **'Ashtottaram'**
  String get catAshtottaram;

  /// No description provided for @catChalisa.
  ///
  /// In en, this message translates to:
  /// **'Chalisa'**
  String get catChalisa;

  /// No description provided for @catStotram.
  ///
  /// In en, this message translates to:
  /// **'Stotram'**
  String get catStotram;

  /// No description provided for @catSuprabhatam.
  ///
  /// In en, this message translates to:
  /// **'Suprabhatam'**
  String get catSuprabhatam;

  /// No description provided for @catSaranam.
  ///
  /// In en, this message translates to:
  /// **'Saranam'**
  String get catSaranam;

  /// No description provided for @catKeertana.
  ///
  /// In en, this message translates to:
  /// **'Keertana'**
  String get catKeertana;

  /// No description provided for @catMantram.
  ///
  /// In en, this message translates to:
  /// **'Mantram'**
  String get catMantram;

  /// No description provided for @catNamavali.
  ///
  /// In en, this message translates to:
  /// **'Namavali'**
  String get catNamavali;

  /// No description provided for @catNamajapam.
  ///
  /// In en, this message translates to:
  /// **'Namajapam'**
  String get catNamajapam;

  /// No description provided for @linesCount.
  ///
  /// In en, this message translates to:
  /// **'{n} lines'**
  String linesCount(int n);

  /// No description provided for @sampleShort.
  ///
  /// In en, this message translates to:
  /// **'Sample'**
  String get sampleShort;

  /// No description provided for @lineOf.
  ///
  /// In en, this message translates to:
  /// **'Line {n} of {total}'**
  String lineOf(int n, int total);

  /// No description provided for @repeatOf.
  ///
  /// In en, this message translates to:
  /// **'Repeat {n} of {total}'**
  String repeatOf(int n, int total);

  /// No description provided for @tapToCount.
  ///
  /// In en, this message translates to:
  /// **'Tap to count'**
  String get tapToCount;

  /// No description provided for @malasCount.
  ///
  /// In en, this message translates to:
  /// **'{n} malas'**
  String malasCount(int n);

  /// No description provided for @countRepeats.
  ///
  /// In en, this message translates to:
  /// **'Count each repeat on the mala'**
  String get countRepeats;

  /// No description provided for @voiceReads.
  ///
  /// In en, this message translates to:
  /// **'Recording coming soon. The voice guide reads each line meanwhile.'**
  String get voiceReads;

  /// No description provided for @japaTarget.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get japaTarget;

  /// No description provided for @sourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceLabel;

  /// No description provided for @chantComplete.
  ///
  /// In en, this message translates to:
  /// **'Parayanam complete'**
  String get chantComplete;

  /// No description provided for @playAll.
  ///
  /// In en, this message translates to:
  /// **'Play all'**
  String get playAll;

  /// No description provided for @loopPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Repeat playlist'**
  String get loopPlaylist;

  /// No description provided for @upNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get upNext;

  /// No description provided for @aboutMin.
  ///
  /// In en, this message translates to:
  /// **'~{n} min'**
  String aboutMin(int n);

  /// No description provided for @bhajanOf.
  ///
  /// In en, this message translates to:
  /// **'Bhajan {n} of {total}'**
  String bhajanOf(int n, int total);

  /// No description provided for @lyricsSample.
  ///
  /// In en, this message translates to:
  /// **'Lyrics pending verification'**
  String get lyricsSample;

  /// No description provided for @offlineLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics work offline'**
  String get offlineLyrics;

  /// No description provided for @nSubhodayamTitle.
  ///
  /// In en, this message translates to:
  /// **'Subhodayam · {god}'**
  String nSubhodayamTitle(String god);

  /// No description provided for @nSunLine.
  ///
  /// In en, this message translates to:
  /// **'Sunrise {rise} · Sunset {dusk}'**
  String nSunLine(String dusk, String rise);

  /// No description provided for @nTodayIs.
  ///
  /// In en, this message translates to:
  /// **'Today: {name}'**
  String nTodayIs(String name);

  /// No description provided for @nMorningBody.
  ///
  /// In en, this message translates to:
  /// **'Your morning archana for {god} is ready whenever you are.'**
  String nMorningBody(String god);

  /// No description provided for @nEveningTitle.
  ///
  /// In en, this message translates to:
  /// **'Sandhya time'**
  String get nEveningTitle;

  /// No description provided for @nEveningBody.
  ///
  /// In en, this message translates to:
  /// **'Light the evening deepam and offer aarti to {god}. Sunset {time}.'**
  String nEveningBody(String god, String time);

  /// No description provided for @nTomorrowTitle.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow: {name}'**
  String nTomorrowTitle(String name);

  /// No description provided for @nTomorrowBody.
  ///
  /// In en, this message translates to:
  /// **'Keep the samagri ready tonight. Tap for the checklist.'**
  String get nTomorrowBody;

  /// No description provided for @nFestivalBody.
  ///
  /// In en, this message translates to:
  /// **'Today\'s special pooja and archana for {god} are ready.'**
  String nFestivalBody(String god);

  /// No description provided for @nPeakBody.
  ///
  /// In en, this message translates to:
  /// **'Special pooja today, and the live aarti at {time}.'**
  String nPeakBody(String time);

  /// No description provided for @nInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} begins in {days} days'**
  String nInviteTitle(int days, String name);

  /// No description provided for @nInviteBody.
  ///
  /// In en, this message translates to:
  /// **'Join the Sankalpam and observe it together with devotees everywhere.'**
  String get nInviteBody;

  /// No description provided for @nClosingTitle.
  ///
  /// In en, this message translates to:
  /// **'Udyapanam · {name}'**
  String nClosingTitle(String name);

  /// No description provided for @nClosingBody.
  ///
  /// In en, this message translates to:
  /// **'Close the season with the Udyapanam pooja and your thanks.'**
  String get nClosingBody;

  /// No description provided for @nChecklistSummary.
  ///
  /// In en, this message translates to:
  /// **'Today: {items}'**
  String nChecklistSummary(String items);

  /// No description provided for @nHalfwayTitle.
  ///
  /// In en, this message translates to:
  /// **'Halfway · Day {day} of {total}'**
  String nHalfwayTitle(int day, int total);

  /// No description provided for @nFinalTitle.
  ///
  /// In en, this message translates to:
  /// **'Final day · Day {day} of {total}'**
  String nFinalTitle(int day, int total);

  /// No description provided for @nFinalBody.
  ///
  /// In en, this message translates to:
  /// **'Today is the Udyapanam. Complete your {vratam} with gratitude.'**
  String nFinalBody(String vratam);

  /// No description provided for @nResumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back · Day {day} of {total}'**
  String nResumeTitle(int day, int total);

  /// No description provided for @nResumeBody.
  ///
  /// In en, this message translates to:
  /// **'Every day is a fresh offering. Continue whenever you are ready.'**
  String get nResumeBody;

  /// No description provided for @nNudgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Evening observances'**
  String get nNudgeTitle;

  /// No description provided for @nNudgeBody.
  ///
  /// In en, this message translates to:
  /// **'{count} left on today\'s checklist, whenever you are ready.'**
  String nNudgeBody(int count);

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsDesc.
  ///
  /// In en, this message translates to:
  /// **'Gentle reminders, scheduled on this phone. Nothing arrives during a pooja.'**
  String get notificationsDesc;

  /// No description provided for @nTypeSubhodayam.
  ///
  /// In en, this message translates to:
  /// **'Subhodayam Panchangam at sunrise'**
  String get nTypeSubhodayam;

  /// No description provided for @nTypeMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning ritual reminder'**
  String get nTypeMorning;

  /// No description provided for @nTypeEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening Sandhya reminder'**
  String get nTypeEvening;

  /// No description provided for @nTypeFestivals.
  ///
  /// In en, this message translates to:
  /// **'Festivals and special days'**
  String get nTypeFestivals;

  /// No description provided for @nTypeVratam.
  ///
  /// In en, this message translates to:
  /// **'Mala and vratam check-ins'**
  String get nTypeVratam;

  /// No description provided for @quietHours.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get quietHours;

  /// No description provided for @fromTime.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromTime;

  /// No description provided for @toTime.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toTime;

  /// No description provided for @subhodayamTime.
  ///
  /// In en, this message translates to:
  /// **'Subhodayam time'**
  String get subhodayamTime;

  /// No description provided for @atSunriseShort.
  ///
  /// In en, this message translates to:
  /// **'At sunrise'**
  String get atSunriseShort;

  /// No description provided for @minAfterSunrise.
  ///
  /// In en, this message translates to:
  /// **'+{n} min'**
  String minAfterSunrise(int n);

  /// No description provided for @comingUp.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get comingUp;

  /// No description provided for @nothingScheduled.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled in the coming week.'**
  String get nothingScheduled;

  /// No description provided for @exactTitle.
  ///
  /// In en, this message translates to:
  /// **'On-time reminders'**
  String get exactTitle;

  /// No description provided for @exactDesc.
  ///
  /// In en, this message translates to:
  /// **'Android may delay reminders to save battery. For Subhodayam to arrive right at sunrise, allow exact timing. If reminders still come late, set Kalpam\'s battery use to Unrestricted in Android settings. Kalpam works fully either way.'**
  String get exactDesc;

  /// No description provided for @allowExact.
  ///
  /// In en, this message translates to:
  /// **'Allow exact timing'**
  String get allowExact;

  /// No description provided for @allowNotifications.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get allowNotifications;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @joinDaysTitle.
  ///
  /// In en, this message translates to:
  /// **'How many days will you keep it?'**
  String get joinDaysTitle;

  /// No description provided for @joinDaysStandard.
  ///
  /// In en, this message translates to:
  /// **'The standard count is {n} days.'**
  String joinDaysStandard(int n);

  /// No description provided for @nDays.
  ///
  /// In en, this message translates to:
  /// **'{n} days'**
  String nDays(int n);

  /// No description provided for @startsOn.
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get startsOn;

  /// No description provided for @checkInTime.
  ///
  /// In en, this message translates to:
  /// **'Daily check-in time'**
  String get checkInTime;

  /// No description provided for @beginSankalpam.
  ///
  /// In en, this message translates to:
  /// **'Begin the Sankalpam'**
  String get beginSankalpam;

  /// No description provided for @elderTodayPooja.
  ///
  /// In en, this message translates to:
  /// **'Today\'s pooja'**
  String get elderTodayPooja;

  /// No description provided for @elderBeginPooja.
  ///
  /// In en, this message translates to:
  /// **'Begin today\'s pooja'**
  String get elderBeginPooja;

  /// No description provided for @elderWatchFor.
  ///
  /// In en, this message translates to:
  /// **'Watch Mode · {god}'**
  String elderWatchFor(String god);

  /// No description provided for @elderGuidedFor.
  ///
  /// In en, this message translates to:
  /// **'Guided with voice · {god}'**
  String elderGuidedFor(String god);

  /// No description provided for @listenToday.
  ///
  /// In en, this message translates to:
  /// **'Listen to today'**
  String get listenToday;

  /// No description provided for @speakCommand.
  ///
  /// In en, this message translates to:
  /// **'Speak a command'**
  String get speakCommand;

  /// No description provided for @listening.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get listening;

  /// No description provided for @heard.
  ///
  /// In en, this message translates to:
  /// **'Heard: {name}'**
  String heard(String name);

  /// No description provided for @voiceHelp.
  ///
  /// In en, this message translates to:
  /// **'Say: Pooja, Morning, Evening, Panchangam, Chanting, Bhajans, Today, or Stop.'**
  String get voiceHelp;

  /// No description provided for @voiceNotUnderstood.
  ///
  /// In en, this message translates to:
  /// **'Sorry, I did not catch that.'**
  String get voiceNotUnderstood;

  /// No description provided for @micUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice commands are not available on this device. Every button also reads aloud.'**
  String get micUnavailable;

  /// No description provided for @digestGreeting.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}.'**
  String digestGreeting(String greeting, String name);

  /// No description provided for @digestDay.
  ///
  /// In en, this message translates to:
  /// **'Today is {weekday}: {tithi}, {nakshatram} nakshatram.'**
  String digestDay(String nakshatram, String tithi, String weekday);

  /// No description provided for @digestSun.
  ///
  /// In en, this message translates to:
  /// **'Sunrise {rise}, sunset {dusk}.'**
  String digestSun(String dusk, String rise);

  /// No description provided for @digestGod.
  ///
  /// In en, this message translates to:
  /// **'Today\'s god: {god}.'**
  String digestGod(String god);

  /// No description provided for @digestPending.
  ///
  /// In en, this message translates to:
  /// **'Your {ritual} is ready whenever you are.'**
  String digestPending(String ritual);

  /// No description provided for @digestAllDone.
  ///
  /// In en, this message translates to:
  /// **'Today\'s rituals are complete. Blessings.'**
  String get digestAllDone;

  /// No description provided for @daySong.
  ///
  /// In en, this message translates to:
  /// **'Today\'s song'**
  String get daySong;

  /// No description provided for @moolaMantram.
  ///
  /// In en, this message translates to:
  /// **'Moola Mantram'**
  String get moolaMantram;

  /// No description provided for @daySongDesc.
  ///
  /// In en, this message translates to:
  /// **'A real recording plays after the Archana.'**
  String get daySongDesc;

  /// No description provided for @recordingPending.
  ///
  /// In en, this message translates to:
  /// **'Recording to come. Mark done to continue.'**
  String get recordingPending;

  /// No description provided for @lyricsToFollow.
  ///
  /// In en, this message translates to:
  /// **'Lyrics to follow after verification. The recording plays in full.'**
  String get lyricsToFollow;

  /// No description provided for @recordingLabel.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get recordingLabel;

  /// No description provided for @recordingN.
  ///
  /// In en, this message translates to:
  /// **'Version {n}'**
  String recordingN(int n);

  /// No description provided for @nextSong.
  ///
  /// In en, this message translates to:
  /// **'Next song'**
  String get nextSong;

  /// No description provided for @aboutKalpam.
  ///
  /// In en, this message translates to:
  /// **'About Kalpam'**
  String get aboutKalpam;

  /// No description provided for @audioCreditsDesc.
  ///
  /// In en, this message translates to:
  /// **'Every recording, its artist and licence'**
  String get audioCreditsDesc;

  /// No description provided for @feedbackDesc.
  ///
  /// In en, this message translates to:
  /// **'Tell us what to fix or improve'**
  String get feedbackDesc;

  /// No description provided for @elderModeOnboard.
  ///
  /// In en, this message translates to:
  /// **'Larger text and voice guidance?'**
  String get elderModeOnboard;

  /// No description provided for @tabTemples.
  ///
  /// In en, this message translates to:
  /// **'Temples'**
  String get tabTemples;

  /// No description provided for @vratamsTitle.
  ///
  /// In en, this message translates to:
  /// **'Vratams'**
  String get vratamsTitle;

  /// No description provided for @vratamNextPournami.
  ///
  /// In en, this message translates to:
  /// **'Next Pournami · {date}'**
  String vratamNextPournami(String date);

  /// No description provided for @vratamPournamiToday.
  ///
  /// In en, this message translates to:
  /// **'Pournami today'**
  String get vratamPournamiToday;

  /// No description provided for @padiTitle.
  ///
  /// In en, this message translates to:
  /// **'Padi Pooja'**
  String get padiTitle;

  /// No description provided for @padiCardDesc.
  ///
  /// In en, this message translates to:
  /// **'The worship of the 18 sacred steps, in Guruswamy\'s voice'**
  String get padiCardDesc;

  /// No description provided for @sharanaluTitle.
  ///
  /// In en, this message translates to:
  /// **'Sharanalu'**
  String get sharanaluTitle;

  /// No description provided for @sharanaluCardDesc.
  ///
  /// In en, this message translates to:
  /// **'The 108 Sharanalu as a song — chant along, name by name'**
  String get sharanaluCardDesc;

  /// No description provided for @padiSankalpam.
  ///
  /// In en, this message translates to:
  /// **'Sankalpam'**
  String get padiSankalpam;

  /// No description provided for @padiSongPhase.
  ///
  /// In en, this message translates to:
  /// **'The Padi Pooja song'**
  String get padiSongPhase;

  /// No description provided for @padiSongCredit.
  ///
  /// In en, this message translates to:
  /// **'Padi Pooja song — sung live by the Guruswamy and devotees at the Maha Padi Pooja (Mana Stars broadcast)'**
  String get padiSongCredit;

  /// No description provided for @padiSkipSong.
  ///
  /// In en, this message translates to:
  /// **'Skip song'**
  String get padiSkipSong;

  /// No description provided for @padiClosingPhase.
  ///
  /// In en, this message translates to:
  /// **'Closing'**
  String get padiClosingPhase;

  /// No description provided for @padiAbhishekamPhase.
  ///
  /// In en, this message translates to:
  /// **'Ayyappa Abhishekam'**
  String get padiAbhishekamPhase;

  /// No description provided for @padiArchanaPhase.
  ///
  /// In en, this message translates to:
  /// **'Ayyappa Pooja — Archana'**
  String get padiArchanaPhase;

  /// No description provided for @padiNaivedyamPhase.
  ///
  /// In en, this message translates to:
  /// **'Naivedyam'**
  String get padiNaivedyamPhase;

  /// No description provided for @padiBhajansPhase.
  ///
  /// In en, this message translates to:
  /// **'Bhajans and Sharana Ghosha'**
  String get padiBhajansPhase;

  /// No description provided for @padiMakeOffering.
  ///
  /// In en, this message translates to:
  /// **'Make the offering'**
  String get padiMakeOffering;

  /// No description provided for @padiCompleteMsg.
  ///
  /// In en, this message translates to:
  /// **'Padi Pooja complete — Swamiye Saranam Ayyappa'**
  String get padiCompleteMsg;

  /// No description provided for @padiPreviousStep.
  ///
  /// In en, this message translates to:
  /// **'Previous step'**
  String get padiPreviousStep;

  /// No description provided for @padiStopped.
  ///
  /// In en, this message translates to:
  /// **'Pooja stopped'**
  String get padiStopped;

  /// No description provided for @padiTapStepHint.
  ///
  /// In en, this message translates to:
  /// **'Tap step {step} on the staircase'**
  String padiTapStepHint(int step);

  /// No description provided for @padiStepLabel.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of 18'**
  String padiStepLabel(int step);

  /// No description provided for @templesDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Timings, sevas and prices from each temple\'s official sources. Kalpam lists — it does not organize or book.'**
  String get templesDisclaimer;

  /// No description provided for @templesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Temples could not be loaded. Please check your connection.'**
  String get templesLoadFailed;

  /// No description provided for @templesOpenNow.
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get templesOpenNow;

  /// No description provided for @templesDarshanam.
  ///
  /// In en, this message translates to:
  /// **'Darshanam'**
  String get templesDarshanam;

  /// No description provided for @templesSevas.
  ///
  /// In en, this message translates to:
  /// **'Sevas'**
  String get templesSevas;

  /// No description provided for @templesPrasadam.
  ///
  /// In en, this message translates to:
  /// **'Prasadam'**
  String get templesPrasadam;

  /// No description provided for @templesGoodToKnow.
  ///
  /// In en, this message translates to:
  /// **'Good to know'**
  String get templesGoodToKnow;

  /// No description provided for @templesFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get templesFree;

  /// No description provided for @templesSeeOfficial.
  ///
  /// In en, this message translates to:
  /// **'See official site'**
  String get templesSeeOfficial;

  /// No description provided for @templesVerifiedOn.
  ///
  /// In en, this message translates to:
  /// **'Verified on {date}'**
  String templesVerifiedOn(String date);

  /// No description provided for @templesWeekday.
  ///
  /// In en, this message translates to:
  /// **'Weekday'**
  String get templesWeekday;

  /// No description provided for @templesWeekendFestival.
  ///
  /// In en, this message translates to:
  /// **'Weekend / festival'**
  String get templesWeekendFestival;

  /// No description provided for @templesBookOfficial.
  ///
  /// In en, this message translates to:
  /// **'Book on the official site'**
  String get templesBookOfficial;

  /// No description provided for @templesDarshanHours.
  ///
  /// In en, this message translates to:
  /// **'Darshanam hours'**
  String get templesDarshanHours;

  /// No description provided for @templesDressCode.
  ///
  /// In en, this message translates to:
  /// **'Dress code'**
  String get templesDressCode;

  /// No description provided for @templesBestTime.
  ///
  /// In en, this message translates to:
  /// **'Best time to visit'**
  String get templesBestTime;

  /// No description provided for @templesCrowdNote.
  ///
  /// In en, this message translates to:
  /// **'Crowds'**
  String get templesCrowdNote;

  /// No description provided for @templesSpecialQuotas.
  ///
  /// In en, this message translates to:
  /// **'Special quotas'**
  String get templesSpecialQuotas;

  /// No description provided for @templesPerPerson.
  ///
  /// In en, this message translates to:
  /// **'per person'**
  String get templesPerPerson;

  /// No description provided for @templesPerCouple.
  ///
  /// In en, this message translates to:
  /// **'per couple'**
  String get templesPerCouple;

  /// No description provided for @templesWaitLabel.
  ///
  /// In en, this message translates to:
  /// **'Typical wait'**
  String get templesWaitLabel;

  /// No description provided for @templesDarshanFrom.
  ///
  /// In en, this message translates to:
  /// **'Darshan from {price}'**
  String templesDarshanFrom(String price);

  /// No description provided for @doneButton.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneButton;

  /// No description provided for @templesClosedNow.
  ///
  /// In en, this message translates to:
  /// **'Closed now'**
  String get templesClosedNow;

  /// No description provided for @templesNextSeva.
  ///
  /// In en, this message translates to:
  /// **'Next Seva'**
  String get templesNextSeva;

  /// No description provided for @templesAllCountries.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get templesAllCountries;

  /// No description provided for @granthamCardDesc.
  ///
  /// In en, this message translates to:
  /// **'Stotras, sahasranamams and daily parayanam — the sacred library'**
  String get granthamCardDesc;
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
      <String>['en', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
