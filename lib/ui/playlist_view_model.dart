import 'dart:async';

import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flutter/foundation.dart';

enum PlaylistStatus { loading, data, error }

enum TrackSort { position, title, artist, album, duration }

/// A track together with its place in the original list, so charts keep
/// their rank numbers while the list is filtered or sorted.
class PositionedTrack {
  const PositionedTrack(this.position, this.track);

  /// Zero-based index in [Playlist.tracks].
  final int position;
  final Track track;
}

/// State of one playlist screen: loading, data or error, plus a
/// [refreshing] flag and the search, new-only filter and sort settings.
///
/// One view model is one opening of the page. It records the playlist in
/// the repository's history once, when the opening load (or a retry after
/// it failed) settles with something on screen. Refreshes don't record.
class PlaylistViewModel extends ChangeNotifier {
  PlaylistViewModel({required this.repository, required this.link}) {
    final cached = repository.peek(link);
    if (cached != null) {
      _playlist = cached;
      _status = PlaylistStatus.data;
    }
    unawaited(_load(forceRefresh: false, quiet: cached != null));
  }

  final PlaylistRepository repository;
  final FloLink link;

  PlaylistStatus _status = PlaylistStatus.loading;
  PlaylistStatus get status => _status;

  Playlist? _playlist;
  Playlist? get playlist => _playlist;

  FloErrorKind? _error;
  FloErrorKind? get error => _error;

  bool _refreshing = false;
  bool get refreshing => _refreshing;

  String _query = '';
  String get query => _query;

  TrackSort _sort = TrackSort.position;
  TrackSort get sort => _sort;

  bool _ascending = true;
  bool get ascending => _ascending;

  bool _newOnly = false;

  /// Shows only chart entries marked NEW (`rank.newYn`), on top of search.
  bool get newOnly => _newOnly;

  /// True when the loaded list has at least one NEW entry, so a new-only
  /// filter can find something. Only charts carry rank data.
  bool get hasNewTracks => _playlist?.tracks.any(_isNew) ?? false;

  List<PositionedTrack>? _visible;
  bool _disposed = false;
  bool _recordedOpen = false;

  /// Number of the latest request started, and of the request whose data
  /// is on screen. A response older than the data shown is dropped, so a
  /// slow regular load cannot undo a newer forced refresh.
  int _requestSeq = 0;
  int _shownSeq = 0;

  /// Tracks after search, the new-only filter and sort.
  List<PositionedTrack> get visibleTracks =>
      _visible ??= _computeVisible(_playlist?.tracks ?? const []);

  /// Retry after an error: goes back to the loading state.
  Future<void> retry() => _load(forceRefresh: true, quiet: false);

  /// Pull-to-refresh or the refresh button: keeps the current data on
  /// screen and sets [refreshing] while the request runs. Returns the error
  /// kind when the refresh failed and the old data stays, null otherwise.
  /// A call while a refresh is running joins it instead of starting another.
  Future<FloErrorKind?> refresh() {
    if (_playlist == null) return retry().then((_) => null);
    // [_refreshing] is the guard, not the future: a repository that throws
    // synchronously ends the refresh before the future is stored.
    if (_refreshing) return _refreshFuture!;
    return _refreshFuture = _runRefresh();
  }

  Future<FloErrorKind?>? _refreshFuture;

  Future<FloErrorKind?> _runRefresh() async {
    _refreshing = true;
    _notify();
    final seq = ++_requestSeq;
    try {
      _setPlaylist(await repository.load(link, forceRefresh: true), seq);
      return null;
    } on Object catch (e) {
      return _kindOf(e);
    } finally {
      _refreshing = false;
      _notify();
    }
  }

  void setQuery(String value) {
    if (value == _query) return;
    _query = value;
    _visible = null;
    _notify();
  }

  void setNewOnly(bool value) {
    if (value == _newOnly) return;
    _newOnly = value;
    _visible = null;
    _notify();
  }

  void setSort(TrackSort value) {
    if (value == _sort) return;
    _sort = value;
    _visible = null;
    _notify();
  }

  void setAscending(bool value) {
    if (value == _ascending) return;
    _ascending = value;
    _visible = null;
    _notify();
  }

  Future<void> _load({required bool forceRefresh, required bool quiet}) async {
    final seq = ++_requestSeq;
    if (!quiet) {
      _status = PlaylistStatus.loading;
      _error = null;
      _notify();
    }
    try {
      _setPlaylist(
        await repository.load(link, forceRefresh: forceRefresh),
        seq,
      );
      _recordOpen();
    } on Object catch (e) {
      // A failed background check still counts as an open of cached data.
      _recordOpen();
      // A newer request owns the screen now.
      if (seq != _requestSeq) return;
      // A failed background check keeps the cached data on screen.
      if (quiet && _playlist != null) return;
      _status = PlaylistStatus.error;
      _error = _kindOf(e);
      _notify();
    }
  }

  /// Adds what is on screen to the history, once per view model. Nothing
  /// is recorded without data. A load that lands after the page was closed
  /// still counts: the user did open it.
  void _recordOpen() {
    final playlist = _playlist;
    final history = repository.history;
    if (_recordedOpen || playlist == null || history == null) {
      return;
    }
    _recordedOpen = true;
    unawaited(history.record(playlist));
  }

  void _setPlaylist(Playlist p, int seq) {
    if (seq < _shownSeq) return;
    _shownSeq = seq;
    _playlist = p;
    _status = PlaylistStatus.data;
    _error = null;
    _visible = null;
    _notify();
  }

  // Anything that is not a FloException (a parser bug, say) still has to
  // end in the error state rather than an endless skeleton.
  static FloErrorKind _kindOf(Object e) =>
      e is FloException ? e.kind : FloErrorKind.badResponse;

  List<PositionedTrack> _computeVisible(List<Track> tracks) {
    final needle = _query.trim().toLowerCase();
    final result = <PositionedTrack>[
      for (var i = 0; i < tracks.length; i++)
        if ((!_newOnly || _isNew(tracks[i])) &&
            (needle.isEmpty || _matches(tracks[i], needle)))
          PositionedTrack(i, tracks[i]),
    ];
    final sign = _ascending ? 1 : -1;
    result.sort((a, b) {
      // Tracks without a duration stay at the end in both directions.
      if (_sort == TrackSort.duration) {
        final da = a.track.duration;
        final db = b.track.duration;
        if (da == null && db == null) return a.position.compareTo(b.position);
        if (da == null) return 1;
        if (db == null) return -1;
      }
      final c = _compare(a.track, b.track);
      return sign * (c != 0 ? c : a.position.compareTo(b.position));
    });
    return result;
  }

  static bool _isNew(Track t) => t.rank?.trend == RankTrend.isNew;

  static bool _matches(Track t, String needle) =>
      t.title.toLowerCase().contains(needle) ||
      t.artist.toLowerCase().contains(needle) ||
      t.album.toLowerCase().contains(needle);

  int _compare(Track a, Track b) => switch (_sort) {
    TrackSort.position => 0,
    TrackSort.title => _text(a.title, b.title),
    TrackSort.artist => _text(a.artist, b.artist),
    TrackSort.album => _text(a.album, b.album),
    TrackSort.duration => a.duration!.compareTo(b.duration!),
  };

  // Hangul syllables are encoded in dictionary order, so a code unit
  // comparison sorts Korean titles the way FLO users expect.
  static int _text(String a, String b) =>
      a.toLowerCase().compareTo(b.toLowerCase());

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
