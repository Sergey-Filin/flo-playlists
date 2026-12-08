import 'dart:async';

import 'flo_api.dart';
import 'flo_link.dart';
import 'history_store.dart';
import 'models.dart';

/// Source of truth for playlists: wraps [FloApi] with a short in-memory
/// cache.
///
/// Entries are fresh for [ttl], measured with the injected clock. Concurrent
/// loads of the same link share one request. Failures are never cached and
/// never evict the last good value.
///
/// Every successful [load], cached or not, is recorded in [history] when
/// one is given. The repository does not own [history] and never disposes
/// it.
class PlaylistRepository {
  PlaylistRepository(
    this.api, {
    this.ttl = const Duration(minutes: 10),
    this.history,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final FloApi api;
  final Duration ttl;
  final HistoryStore? history;
  final DateTime Function() _clock;

  final _cache = <FloLink, _Entry>{};

  /// Any in-flight request per link, the latest one started.
  final _pending = <FloLink, Future<Playlist>>{};

  /// In-flight requests started with forceRefresh.
  final _pendingForced = <FloLink, Future<Playlist>>{};

  /// Monotonic request counter, so a slow older response never overwrites
  /// a newer one in the cache.
  var _seq = 0;

  /// Set by [dispose]; late responses are then returned but not cached.
  var _disposed = false;

  /// Returns a cached playlist when fresh, unless [forceRefresh].
  /// Throws [FloException] on any failure.
  ///
  /// A forced load joins an in-flight forced load of the same link, but not
  /// a regular one: that request may have started before the refresh was
  /// asked for.
  Future<Playlist> load(FloLink link, {bool forceRefresh = false}) {
    if (forceRefresh) {
      return _pendingForced[link] ?? _start(link, forced: true);
    }
    final entry = _cache[link];
    if (entry != null && _clock().difference(entry.fetchedAt) < ttl) {
      _record(entry.playlist);
      return Future.value(entry.playlist);
    }
    return _pending[link] ?? _start(link, forced: false);
  }

  /// Cached value, fresh or stale, without a network call.
  Playlist? peek(FloLink link) => _cache[link]?.playlist;

  /// Clears the cache and closes [api]. Requests still in flight complete
  /// for their callers but are no longer stored.
  void dispose() {
    _disposed = true;
    _cache.clear();
    _pending.clear();
    _pendingForced.clear();
    api.close();
  }

  Future<Playlist> _start(FloLink link, {required bool forced}) {
    final seq = ++_seq;
    late final Future<Playlist> future;
    future = _fetch(link, seq).whenComplete(() {
      if (identical(_pending[link], future)) _pending.remove(link);
      if (identical(_pendingForced[link], future)) _pendingForced.remove(link);
    });
    _pending[link] = future;
    if (forced) _pendingForced[link] = future;
    return future;
  }

  Future<Playlist> _fetch(FloLink link, int seq) async {
    final playlist = await api.fetch(link);
    if (_disposed) return playlist;
    _record(playlist);
    final current = _cache[link];
    if (current == null || current.seq < seq) {
      _cache[link] = _Entry(playlist, _clock(), seq);
    }
    return playlist;
  }

  void _record(Playlist playlist) {
    final history = this.history;
    if (history != null) unawaited(history.record(playlist));
  }
}

class _Entry {
  const _Entry(this.playlist, this.fetchedAt, this.seq);

  final Playlist playlist;
  final DateTime fetchedAt;
  final int seq;
}
