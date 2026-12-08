// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_ru.dart';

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
    Locale('ko'),
    Locale('ru'),
  ];

  /// App name shown on the home screen and in the task switcher.
  ///
  /// In en, this message translates to:
  /// **'FLO Playlists'**
  String get appTitle;

  /// No description provided for @homeIntro.
  ///
  /// In en, this message translates to:
  /// **'Paste a chart or playlist link from music-flo.com, or text shared from the FLO app.'**
  String get homeIntro;

  /// No description provided for @linkFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Playlist link'**
  String get linkFieldLabel;

  /// No description provided for @linkFieldHint.
  ///
  /// In en, this message translates to:
  /// **'https://www.music-flo.com/detail/chart/3550'**
  String get linkFieldHint;

  /// No description provided for @clearTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearTooltip;

  /// No description provided for @pasteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get pasteTooltip;

  /// Tooltip of the globe button on the home screen that opens the interface language menu.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTooltip;

  /// Language menu item that follows the device language.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @showTracks.
  ///
  /// In en, this message translates to:
  /// **'Show tracks'**
  String get showTracks;

  /// No description provided for @examplesTitle.
  ///
  /// In en, this message translates to:
  /// **'Or try one of these'**
  String get examplesTitle;

  /// No description provided for @exampleBalladChart.
  ///
  /// In en, this message translates to:
  /// **'Korean ballad chart'**
  String get exampleBalladChart;

  /// No description provided for @exampleFloChart.
  ///
  /// In en, this message translates to:
  /// **'FLO chart'**
  String get exampleFloChart;

  /// No description provided for @exampleWinterPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Winter acoustic playlist'**
  String get exampleWinterPlaylist;

  /// No description provided for @errorEmptyLink.
  ///
  /// In en, this message translates to:
  /// **'Paste a link to a FLO chart or playlist'**
  String get errorEmptyLink;

  /// No description provided for @errorInvalidLink.
  ///
  /// In en, this message translates to:
  /// **'That\'s not a FLO chart or playlist link'**
  String get errorInvalidLink;

  /// No description provided for @clipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Clipboard is empty'**
  String get clipboardEmpty;

  /// No description provided for @clipboardPasteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the clipboard'**
  String get clipboardPasteFailed;

  /// No description provided for @clipboardCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy to the clipboard'**
  String get clipboardCopyFailed;

  /// No description provided for @sharedTextHasNoLink.
  ///
  /// In en, this message translates to:
  /// **'The shared text has no FLO chart or playlist link'**
  String get sharedTextHasNoLink;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @openInFlo.
  ///
  /// In en, this message translates to:
  /// **'Open in FLO'**
  String get openInFlo;

  /// No description provided for @openInFloFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open FLO'**
  String get openInFloFailed;

  /// No description provided for @loadingPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Loading playlist'**
  String get loadingPlaylist;

  /// No description provided for @notFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Playlist not found'**
  String get notFoundTitle;

  /// No description provided for @loadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load playlist'**
  String get loadErrorTitle;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach FLO. Check your connection and try again.'**
  String get errorNetwork;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'FLO is taking too long to respond.'**
  String get errorTimeout;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This playlist doesn\'t exist or is no longer available.'**
  String get errorNotFound;

  /// No description provided for @errorBadResponse.
  ///
  /// In en, this message translates to:
  /// **'FLO returned an unexpected response.'**
  String get errorBadResponse;

  /// No description provided for @tryAnotherLink.
  ///
  /// In en, this message translates to:
  /// **'Try another link'**
  String get tryAnotherLink;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @refreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh: {reason}'**
  String refreshFailed(String reason);

  /// No description provided for @invalidRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Link not supported'**
  String get invalidRouteTitle;

  /// No description provided for @invalidRouteMessage.
  ///
  /// In en, this message translates to:
  /// **'This address doesn\'t point to a FLO chart or playlist.'**
  String get invalidRouteMessage;

  /// No description provided for @goHome.
  ///
  /// In en, this message translates to:
  /// **'Go to home'**
  String get goHome;

  /// No description provided for @noTracksTitle.
  ///
  /// In en, this message translates to:
  /// **'No tracks'**
  String get noTracksTitle;

  /// No description provided for @noTracksMessage.
  ///
  /// In en, this message translates to:
  /// **'This playlist is empty right now.'**
  String get noTracksMessage;

  /// No description provided for @noResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get noResultsTitle;

  /// No description provided for @noResultsMessage.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches \"{query}\".'**
  String noResultsMessage(String query);

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @chartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'FLO chart'**
  String get chartSubtitle;

  /// No description provided for @playlistSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get playlistSubtitle;

  /// No description provided for @playlistBy.
  ///
  /// In en, this message translates to:
  /// **'Playlist by {creator}'**
  String playlistBy(String creator);

  /// No description provided for @chartPeriod.
  ///
  /// In en, this message translates to:
  /// **'Based on plays from {period}'**
  String chartPeriod(String period);

  /// No description provided for @playlistUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String playlistUpdated(DateTime date);

  /// No description provided for @coverOf.
  ///
  /// In en, this message translates to:
  /// **'Cover of {name}'**
  String coverOf(String name);

  /// No description provided for @trackCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track} other{{count} tracks}}'**
  String trackCount(int count);

  /// No description provided for @hoursShort.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} hr}}'**
  String hoursShort(int count);

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} min}}'**
  String minutesShort(int count);

  /// No description provided for @minutesLong.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String minutesLong(int count);

  /// No description provided for @secondsLong.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 second} other{{count} seconds}}'**
  String secondsLong(int count);

  /// No description provided for @columnTitle.
  ///
  /// In en, this message translates to:
  /// **'TITLE'**
  String get columnTitle;

  /// No description provided for @columnAlbum.
  ///
  /// In en, this message translates to:
  /// **'ALBUM'**
  String get columnAlbum;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title, artist, album'**
  String get searchHint;

  /// No description provided for @sortTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortTooltip;

  /// No description provided for @sortChartOrder.
  ///
  /// In en, this message translates to:
  /// **'Chart order'**
  String get sortChartOrder;

  /// No description provided for @sortOriginalOrder.
  ///
  /// In en, this message translates to:
  /// **'Playlist order'**
  String get sortOriginalOrder;

  /// No description provided for @sortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get sortTitle;

  /// No description provided for @sortArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get sortArtist;

  /// No description provided for @sortAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get sortAlbum;

  /// No description provided for @sortDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get sortDuration;

  /// No description provided for @rankNew.
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get rankNew;

  /// No description provided for @rankSameSemantics.
  ///
  /// In en, this message translates to:
  /// **'no change'**
  String get rankSameSemantics;

  /// No description provided for @rankNewSemantics.
  ///
  /// In en, this message translates to:
  /// **'new entry'**
  String get rankNewSemantics;

  /// No description provided for @rankRisingSemantics.
  ///
  /// In en, this message translates to:
  /// **'rising fast'**
  String get rankRisingSemantics;

  /// No description provided for @rankUpSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{up 1 place} other{up {count} places}}'**
  String rankUpSemantics(int count);

  /// No description provided for @rankDownSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{down 1 place} other{down {count} places}}'**
  String rankDownSemantics(int count);

  /// No description provided for @trackPosition.
  ///
  /// In en, this message translates to:
  /// **'Number {position}'**
  String trackPosition(int position);

  /// No description provided for @byArtist.
  ///
  /// In en, this message translates to:
  /// **'by {artist}'**
  String byArtist(String artist);

  /// No description provided for @albumSemantics.
  ///
  /// In en, this message translates to:
  /// **'album {album}'**
  String albumSemantics(String album);

  /// No description provided for @refreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshTooltip;

  /// No description provided for @chartPosition.
  ///
  /// In en, this message translates to:
  /// **'Rank {position}'**
  String chartPosition(int position);

  /// No description provided for @sortSwitchToAscending.
  ///
  /// In en, this message translates to:
  /// **'Sort ascending'**
  String get sortSwitchToAscending;

  /// No description provided for @sortSwitchToDescending.
  ///
  /// In en, this message translates to:
  /// **'Sort descending'**
  String get sortSwitchToDescending;

  /// No description provided for @searchLabel.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchLabel;

  /// No description provided for @chartsTitle.
  ///
  /// In en, this message translates to:
  /// **'Charts'**
  String get chartsTitle;

  /// No description provided for @chartsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the chart list'**
  String get chartsLoadFailed;

  /// No description provided for @exportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportTooltip;

  /// No description provided for @exportCopyText.
  ///
  /// In en, this message translates to:
  /// **'Copy as text'**
  String get exportCopyText;

  /// No description provided for @exportCopyMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Copy as Markdown'**
  String get exportCopyMarkdown;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Save as CSV'**
  String get exportCsv;

  /// No description provided for @exportShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get exportShare;

  /// No description provided for @exportCopied.
  ///
  /// In en, this message translates to:
  /// **'Track list copied'**
  String get exportCopied;

  /// No description provided for @exportSaved.
  ///
  /// In en, this message translates to:
  /// **'CSV saved'**
  String get exportSaved;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t export'**
  String get exportFailed;

  /// No description provided for @trackDetails.
  ///
  /// In en, this message translates to:
  /// **'Track details'**
  String get trackDetails;

  /// No description provided for @trackAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get trackAlbum;

  /// No description provided for @trackArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get trackArtist;

  /// No description provided for @trackDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get trackDuration;

  /// No description provided for @openTrackInFlo.
  ///
  /// In en, this message translates to:
  /// **'Open track in FLO'**
  String get openTrackInFlo;

  /// No description provided for @copyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy title'**
  String get copyTitle;

  /// No description provided for @titleCopied.
  ///
  /// In en, this message translates to:
  /// **'Title copied'**
  String get titleCopied;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get historyTitle;

  /// No description provided for @favoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoritesTitle;

  /// No description provided for @addFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addFavorite;

  /// No description provided for @removeFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFavorite;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// No description provided for @removeFromHistory.
  ///
  /// In en, this message translates to:
  /// **'Remove from recent'**
  String get removeFromHistory;

  /// No description provided for @chartUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String chartUpdated(String time);

  /// No description provided for @filterNewOnly.
  ///
  /// In en, this message translates to:
  /// **'New entries only'**
  String get filterNewOnly;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @noNewTracksMessage.
  ///
  /// In en, this message translates to:
  /// **'No new entries in this list right now.'**
  String get noNewTracksMessage;

  /// No description provided for @showAllTracks.
  ///
  /// In en, this message translates to:
  /// **'Show all tracks'**
  String get showAllTracks;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear search and filter'**
  String get clearFilters;

  /// No description provided for @historyCleared.
  ///
  /// In en, this message translates to:
  /// **'History cleared'**
  String get historyCleared;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// Snack bar after Save as CSV on Linux, where files cannot be shared and the CSV text goes to the clipboard instead.
  ///
  /// In en, this message translates to:
  /// **'CSV copied to clipboard'**
  String get exportCsvCopied;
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
      <String>['en', 'ko', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
