// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'FLO Playlists';

  @override
  String get homeIntro =>
      'Paste a chart or playlist link from music-flo.com, or text shared from the FLO app.';

  @override
  String get linkFieldLabel => 'Playlist link';

  @override
  String get linkFieldHint => 'https://www.music-flo.com/detail/chart/3550';

  @override
  String get clearTooltip => 'Clear';

  @override
  String get pasteTooltip => 'Paste';

  @override
  String get languageTooltip => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get showTracks => 'Show tracks';

  @override
  String get examplesTitle => 'Or try one of these';

  @override
  String get exampleBalladChart => 'Korean ballad chart';

  @override
  String get exampleFloChart => 'FLO chart';

  @override
  String get exampleWinterPlaylist => 'Winter acoustic playlist';

  @override
  String get errorEmptyLink => 'Paste a link to a FLO chart or playlist';

  @override
  String get errorInvalidLink => 'That\'s not a FLO chart or playlist link';

  @override
  String get clipboardEmpty => 'Clipboard is empty';

  @override
  String get clipboardPasteFailed => 'Couldn\'t read the clipboard';

  @override
  String get clipboardCopyFailed => 'Couldn\'t copy to the clipboard';

  @override
  String get sharedTextHasNoLink =>
      'The shared text has no FLO chart or playlist link';

  @override
  String get copyLink => 'Copy link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get openInFlo => 'Open in FLO';

  @override
  String get openInFloFailed => 'Couldn\'t open FLO';

  @override
  String get loadingPlaylist => 'Loading playlist';

  @override
  String get notFoundTitle => 'Playlist not found';

  @override
  String get loadErrorTitle => 'Couldn\'t load playlist';

  @override
  String get errorNetwork =>
      'Couldn\'t reach FLO. Check your connection and try again.';

  @override
  String get errorTimeout => 'FLO is taking too long to respond.';

  @override
  String get errorNotFound =>
      'This playlist doesn\'t exist or is no longer available.';

  @override
  String get errorBadResponse => 'FLO returned an unexpected response.';

  @override
  String get tryAnotherLink => 'Try another link';

  @override
  String get tryAgain => 'Try again';

  @override
  String refreshFailed(String reason) {
    return 'Couldn\'t refresh: $reason';
  }

  @override
  String get invalidRouteTitle => 'Link not supported';

  @override
  String get invalidRouteMessage =>
      'This address doesn\'t point to a FLO chart or playlist.';

  @override
  String get goHome => 'Go to home';

  @override
  String get noTracksTitle => 'No tracks';

  @override
  String get noTracksMessage => 'This playlist is empty right now.';

  @override
  String get noResultsTitle => 'No matches';

  @override
  String noResultsMessage(String query) {
    return 'Nothing matches \"$query\".';
  }

  @override
  String get clearSearch => 'Clear search';

  @override
  String get chartSubtitle => 'FLO chart';

  @override
  String get playlistSubtitle => 'Playlist';

  @override
  String playlistBy(String creator) {
    return 'Playlist by $creator';
  }

  @override
  String chartPeriod(String period) {
    return 'Based on plays from $period';
  }

  @override
  String playlistUpdated(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Updated $dateString';
  }

  @override
  String coverOf(String name) {
    return 'Cover of $name';
  }

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0';
  }

  @override
  String hoursShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hr',
    );
    return '$_temp0';
  }

  @override
  String minutesShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count min',
    );
    return '$_temp0';
  }

  @override
  String minutesLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String secondsLong(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String get columnTitle => 'TITLE';

  @override
  String get columnAlbum => 'ALBUM';

  @override
  String get searchHint => 'Search title, artist, album';

  @override
  String get sortTooltip => 'Sort';

  @override
  String get sortChartOrder => 'Chart order';

  @override
  String get sortOriginalOrder => 'Playlist order';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortArtist => 'Artist';

  @override
  String get sortAlbum => 'Album';

  @override
  String get sortDuration => 'Duration';

  @override
  String get rankNew => 'NEW';

  @override
  String get rankSameSemantics => 'no change';

  @override
  String get rankNewSemantics => 'new entry';

  @override
  String get rankRisingSemantics => 'rising fast';

  @override
  String rankUpSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'up $count places',
      one: 'up 1 place',
    );
    return '$_temp0';
  }

  @override
  String rankDownSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'down $count places',
      one: 'down 1 place',
    );
    return '$_temp0';
  }

  @override
  String trackPosition(int position) {
    return 'Number $position';
  }

  @override
  String byArtist(String artist) {
    return 'by $artist';
  }

  @override
  String albumSemantics(String album) {
    return 'album $album';
  }

  @override
  String get refreshTooltip => 'Refresh';

  @override
  String chartPosition(int position) {
    return 'Rank $position';
  }

  @override
  String get sortSwitchToAscending => 'Sort ascending';

  @override
  String get sortSwitchToDescending => 'Sort descending';

  @override
  String get searchLabel => 'Search';

  @override
  String get chartsTitle => 'Charts';

  @override
  String get chartsLoadFailed => 'Couldn\'t load the chart list';

  @override
  String get exportTooltip => 'Export';

  @override
  String get exportCopyText => 'Copy as text';

  @override
  String get exportCopyMarkdown => 'Copy as Markdown';

  @override
  String get exportCsv => 'Save as CSV';

  @override
  String get exportShare => 'Share';

  @override
  String get exportCopied => 'Track list copied';

  @override
  String get exportSaved => 'CSV saved';

  @override
  String get exportFailed => 'Couldn\'t export';

  @override
  String get trackDetails => 'Track details';

  @override
  String get trackAlbum => 'Album';

  @override
  String get trackArtist => 'Artist';

  @override
  String get trackDuration => 'Duration';

  @override
  String get openTrackInFlo => 'Open track in FLO';

  @override
  String get copyTitle => 'Copy title';

  @override
  String get titleCopied => 'Title copied';

  @override
  String get historyTitle => 'Recent';

  @override
  String get favoritesTitle => 'Favorites';

  @override
  String get addFavorite => 'Add to favorites';

  @override
  String get removeFavorite => 'Remove from favorites';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get removeFromHistory => 'Remove from recent';

  @override
  String chartUpdated(String time) {
    return 'Updated $time';
  }

  @override
  String get filterNewOnly => 'New entries only';

  @override
  String get moreActions => 'More actions';

  @override
  String get noNewTracksMessage => 'No new entries in this list right now.';

  @override
  String get showAllTracks => 'Show all tracks';

  @override
  String get clearFilters => 'Clear search and filter';

  @override
  String get historyCleared => 'History cleared';

  @override
  String get undo => 'Undo';

  @override
  String get exportCsvCopied => 'CSV copied to clipboard';
}
