import 'dart:async';

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/models.dart';

/// Source of truth for playlists: wraps [FloApi] with a short in-memory
/// cache.
///
/// Entries are fresh for [ttl], measured with the injected clock. At most
/// [maxEntries] links are kept; past that the least recently used one is
/// dropped. Concurrent loads of the same link share one request. Failures
/// are never cached and never evict the last good value.
///
/// [history] is only carried here so screens can reach it: the repository
/// never writes to it (the playlist screen records an open), does not own
/// it and never disposes it.
class PlaylistRepository {
  PlaylistRepository(
    this.api, {
    this.ttl = const Duration(minutes: 10),
    this.maxEntries = 30,
    this.history,
    DateTime Function()? clock,
  }) : assert(maxEntries > 0, 'maxEntries must be positive'),
       _clock = clock ?? DateTime.now;

  final FloApi api;
  final Duration ttl;

  /// Cache size limit, in links.
  final int maxEntries;

  final HistoryStore? history;
  final DateTime Function() _clock;

  /// Insertion order is the LRU order: a hit moves the entry to the end,
  /// eviction takes the first one.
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
    final entry = _touch(link);
    if (entry != null && _clock().difference(entry.fetchedAt) < ttl) {
      return Future.syncValue(entry.playlist);
    }
    return _pending[link] ?? _start(link, forced: false);
  }

  /// Cached value, fresh or stale, without a network call. Counts as a use
  /// for the LRU order.
  Playlist? peek(FloLink link) => _touch(link)?.playlist;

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
      if (identical(_pending[link], future)) unawaited(_pending.remove(link));
      if (identical(_pendingForced[link], future)) {
        unawaited(_pendingForced.remove(link));
      }
    });
    _pending[link] = future;
    if (forced) _pendingForced[link] = future;
    return future;
  }

  Future<Playlist> _fetch(FloLink link, int seq) async {
    final playlist = await api.fetch(link);
    if (_disposed) return playlist;
    final current = _cache.remove(link);
    _cache[link] = current == null || current.seq < seq
        ? _Entry(playlist, _clock(), seq)
        : current;
    while (_cache.length > maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    return playlist;
  }

  /// Returns the entry for [link] and marks it as the most recently used.
  _Entry? _touch(FloLink link) {
    final entry = _cache.remove(link);
    if (entry != null) _cache[link] = entry;
    return entry;
  }
}

class _Entry {
  const _Entry(this.playlist, this.fetchedAt, this.seq);

  final Playlist playlist;
  final DateTime fetchedAt;
  final int seq;
}
