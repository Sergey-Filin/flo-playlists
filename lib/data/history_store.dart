import 'dart:async';
import 'dart:convert';

import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A chart or playlist the user opened or starred.
@immutable
class HistoryEntry {
  const HistoryEntry({
    required this.link,
    required this.name,
    required this.openedAt,
    this.coverUrl,
  });
  factory HistoryEntry.fromPlaylist(Playlist playlist, DateTime openedAt) =>
      HistoryEntry(
        link: playlist.link,
        name: playlist.name,
        coverUrl: playlist.coverUrl,
        openedAt: openedAt,
      );

  final FloLink link;
  final String name;
  final String? coverUrl;
  final DateTime openedAt;

  Map<String, Object?> toJson() => {
    'kind': link.kind.name,
    'id': link.id,
    'name': name,
    if (coverUrl != null) 'cover': coverUrl,
    'at': openedAt.millisecondsSinceEpoch,
  };

  /// Null for anything that is not a valid stored entry.
  static HistoryEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final kind = json['kind'];
    final id = json['id'];
    final name = json['name'];
    final cover = json['cover'];
    final at = json['at'];
    if (kind is! String || id is! String || name is! String || at is! int) {
      return null;
    }
    // DateTime's range; beyond it fromMillisecondsSinceEpoch throws.
    if (at.abs() > 8640000000000000) return null;
    final link = FloLink.fromAppPath(kind, id);
    if (link == null) return null;
    return HistoryEntry(
      link: link,
      name: name,
      coverUrl: cover is String ? cover : null,
      openedAt: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// Where [HistoryStore] keeps its two lists, as JSON strings.
abstract class HistoryBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Device storage: shared_preferences (localStorage on the web).
class SharedPreferencesHistoryBackend implements HistoryBackend {
  SharedPreferencesHistoryBackend([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  @override
  Future<String?> read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) => _prefs.setString(key, value);
}

/// Keeps everything in memory. For tests.
class MemoryHistoryBackend implements HistoryBackend {
  MemoryHistoryBackend([Map<String, String>? values]) : values = values ?? {};

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

/// Recently opened charts and playlists plus the user's favorites.
///
/// History holds the [historyLimit] latest entries, newest first, one per
/// link. Favorites keep the order they were added in, newest first.
/// Storage errors are swallowed: losing history is not worth an error on
/// screen. A list whose read failed is kept in memory only: it is never
/// written back, so a one-item list can't replace the stored one.
class HistoryStore extends ChangeNotifier {
  HistoryStore(
    this._backend, {
    this.historyLimit = 20,
    this.favoritesLimit = 100,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const historyKey = 'history.v1';
  static const favoritesKey = 'favorites.v1';

  final HistoryBackend _backend;
  final int historyLimit;
  final int favoritesLimit;
  final DateTime Function() _clock;

  var _history = const <HistoryEntry>[];
  var _favorites = const <HistoryEntry>[];
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  var _disposed = false;

  /// Keys whose read threw. Their stored value is unknown, so they are not
  /// overwritten for the rest of this session.
  final _unreadable = <String>{};

  List<HistoryEntry> get history => _history;
  List<HistoryEntry> get favorites => _favorites;

  bool isFavorite(FloLink link) => _favorites.any((e) => e.link == link);

  /// Reads both lists from storage. Safe to call more than once; later
  /// calls return the first read. Changes made before it finishes wait
  /// for it, so they are applied on top of the stored lists.
  Future<void> load() => _loading ??= _read();

  Future<void> _read() async {
    final history = await _readList(historyKey);
    final favorites = await _readList(favoritesKey);
    if (_disposed) return;
    _history = history.take(historyLimit).toList(growable: false);
    _favorites = favorites.take(favoritesLimit).toList(growable: false);
    notifyListeners();
  }

  Future<List<HistoryEntry>> _readList(String key) async {
    final String? raw;
    try {
      raw = await _backend.read(key);
    } on Object {
      _unreadable.add(key);
      return const [];
    }
    if (raw == null) return const [];
    // Broken JSON is treated as empty and may be overwritten.
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final seen = <FloLink>{};
      return [
        for (final item in decoded.map(HistoryEntry.fromJson))
          if (item != null && seen.add(item.link)) item,
      ];
    } on Object {
      return const [];
    }
  }

  /// Puts [playlist] at the top of the history. Updates the name and cover
  /// of a matching favorite too, since FLO may rename a playlist.
  Future<void> record(Playlist playlist) async {
    await load();
    if (_disposed) return;
    final entry = HistoryEntry.fromPlaylist(playlist, _clock());
    _history = [
      entry,
      ..._history.where((e) => e.link != entry.link),
    ].take(historyLimit).toList(growable: false);
    final i = _favorites.indexWhere((f) => f.link == entry.link);
    final favoritesChanged =
        i >= 0 &&
        (_favorites[i].name != entry.name ||
            _favorites[i].coverUrl != entry.coverUrl);
    if (favoritesChanged) {
      _favorites = List.of(_favorites, growable: false)
        ..[i] = HistoryEntry(
          link: entry.link,
          name: entry.name,
          coverUrl: entry.coverUrl,
          openedAt: _favorites[i].openedAt,
        );
    }
    notifyListeners();
    await _save(historyKey, _history);
    if (favoritesChanged) await _save(favoritesKey, _favorites);
  }

  Future<void> removeFromHistory(FloLink link) async {
    await load();
    if (_disposed) return;
    _history = _history.where((e) => e.link != link).toList(growable: false);
    notifyListeners();
    await _save(historyKey, _history);
  }

  Future<void> clearHistory() async {
    await load();
    if (_disposed) return;
    _history = const [];
    notifyListeners();
    await _save(historyKey, _history);
  }

  /// Stars [entry] if it is not a favorite yet, otherwise unstars it.
  Future<void> toggleFavorite(HistoryEntry entry) async {
    await load();
    if (_disposed) return;
    if (isFavorite(entry.link)) {
      _favorites = _favorites
          .where((e) => e.link != entry.link)
          .toList(growable: false);
    } else {
      final starred = HistoryEntry(
        link: entry.link,
        name: entry.name,
        coverUrl: entry.coverUrl,
        openedAt: _clock(),
      );
      _favorites = [
        starred,
        ..._favorites,
      ].take(favoritesLimit).toList(growable: false);
    }
    notifyListeners();
    await _save(favoritesKey, _favorites);
  }

  /// Writes run one after another, so an older list never lands last.
  Future<void> _save(String key, List<HistoryEntry> entries) {
    if (_unreadable.contains(key)) return _writes;
    final json = jsonEncode([for (final e in entries) e.toJson()]);
    return _writes = _writes.then((_) async {
      try {
        await _backend.write(key, json);
      } on Object {
        // Kept in memory for this session anyway.
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
