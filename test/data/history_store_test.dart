import 'dart:convert';

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _chart = FloLink(FloLinkKind.chart, '3550');
const _channel = FloLink(FloLinkKind.channel, '51438');

Playlist _playlist(FloLink link, String name, {String? cover}) =>
    Playlist(link: link, name: name, coverUrl: cover, tracks: const []);

/// API double that answers every fetch with a fixed playlist or an error.
class _Api extends FloApi {
  _Api() : super(client: MockClient((_) async => http.Response('', 500)));

  Exception? error;
  int fetches = 0;

  @override
  Future<Playlist> fetch(FloLink link) async {
    fetches++;
    if (error != null) throw error!;
    return _playlist(link, 'name ${link.id}');
  }

  @override
  void close() {}
}

/// Memory backend whose reads of [failing] keys throw, as a broken
/// platform channel would. Records the keys it writes.
class _FailingReadBackend extends MemoryHistoryBackend {
  _FailingReadBackend(super.values, {required this.failing});

  final Set<String> failing;
  final writes = <String>[];

  @override
  Future<String?> read(String key) async {
    if (failing.contains(key)) throw Exception('read failed');
    return await super.read(key);
  }

  @override
  Future<void> write(String key, String value) async {
    writes.add(key);
    await super.write(key, value);
  }
}

/// Backend whose writes always fail.
class _BrokenBackend implements HistoryBackend {
  @override
  Future<String?> read(String key) async => 'not json';

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('disk full');
}

void main() {
  late DateTime now;
  HistoryStore store(HistoryBackend backend, {int historyLimit = 20}) =>
      HistoryStore(backend, historyLimit: historyLimit, clock: () => now);

  setUp(() => now = DateTime(2026, 12, 8, 12));

  test('record puts the newest first, one entry per link', () async {
    final s = store(MemoryHistoryBackend());
    await s.record(_playlist(_chart, 'Ballads'));
    now = now.add(const Duration(minutes: 1));
    await s.record(_playlist(_channel, 'Winter'));
    now = now.add(const Duration(minutes: 1));
    await s.record(_playlist(_chart, 'Ballads 2'));

    expect(s.history.map((e) => e.link), [_chart, _channel]);
    expect(s.history.first.name, 'Ballads 2');
    expect(s.history.first.openedAt, now);
  });

  test('history keeps only the latest historyLimit entries', () async {
    final s = store(MemoryHistoryBackend(), historyLimit: 3);
    for (var i = 1; i <= 5; i++) {
      await s.record(_playlist(FloLink(FloLinkKind.chart, '$i'), 'c$i'));
    }
    expect(s.history.map((e) => e.link.id), ['5', '4', '3']);
  });

  test('lists survive a new store over the same backend', () async {
    final backend = MemoryHistoryBackend();
    final first = store(backend);
    await first.record(_playlist(_chart, 'Ballads', cover: 'https://c/1.jpg'));
    await first.toggleFavorite(first.history.single);

    final second = store(backend);
    await second.load();
    expect(second.history.single.link, _chart);
    expect(second.history.single.coverUrl, 'https://c/1.jpg');
    expect(second.favorites.single.name, 'Ballads');
    expect(second.isFavorite(_chart), isTrue);
  });

  test('a change made before load finishes is not lost', () async {
    final backend = MemoryHistoryBackend({
      HistoryStore.historyKey: jsonEncode([
        {'kind': 'channel', 'id': '51438', 'name': 'Winter', 'at': 0},
      ]),
    });
    final s = store(backend);
    // No explicit load: record waits for it.
    await s.record(_playlist(_chart, 'Ballads'));
    expect(s.history.map((e) => e.link), [_chart, _channel]);
  });

  test('toggleFavorite adds, then removes', () async {
    final s = store(MemoryHistoryBackend());
    await s.record(_playlist(_chart, 'Ballads'));
    final entry = s.history.single;

    await s.toggleFavorite(entry);
    expect(s.isFavorite(_chart), isTrue);
    await s.toggleFavorite(entry);
    expect(s.isFavorite(_chart), isFalse);
    expect(s.favorites, isEmpty);
  });

  test('record renames a matching favorite', () async {
    final s = store(MemoryHistoryBackend());
    await s.record(_playlist(_chart, 'Old'));
    await s.toggleFavorite(s.history.single);
    await s.record(_playlist(_chart, 'New', cover: 'https://c/2.jpg'));
    expect(s.favorites.single.name, 'New');
    expect(s.favorites.single.coverUrl, 'https://c/2.jpg');
  });

  test('removeFromHistory and clearHistory keep favorites', () async {
    final s = store(MemoryHistoryBackend());
    await s.record(_playlist(_chart, 'Ballads'));
    await s.record(_playlist(_channel, 'Winter'));
    await s.toggleFavorite(s.history.last);

    await s.removeFromHistory(_channel);
    expect(s.history.map((e) => e.link), [_chart]);
    await s.clearHistory();
    expect(s.history, isEmpty);
    expect(s.favorites.single.link, _chart);
  });

  test('bad stored data is ignored entry by entry', () async {
    final backend = MemoryHistoryBackend({
      HistoryStore.historyKey: jsonEncode([
        {'kind': 'chart', 'id': '3550', 'name': 'Ballads', 'at': 1},
        {'kind': 'album', 'id': '1', 'name': 'x', 'at': 1},
        {'kind': 'chart', 'name': 'no id', 'at': 1},
        'garbage',
        {'kind': 'chart', 'id': '3550', 'name': 'duplicate', 'at': 2},
      ]),
      HistoryStore.favoritesKey: '{not json',
    });
    final s = store(backend);
    await s.load();
    expect(s.history.single.name, 'Ballads');
    expect(s.favorites, isEmpty);
  });

  test('a key whose read failed is never overwritten', () async {
    final backend = _FailingReadBackend(
      {
        HistoryStore.historyKey: jsonEncode([
          {'kind': 'chart', 'id': '1', 'name': 'old', 'at': 1},
        ]),
        HistoryStore.favoritesKey: jsonEncode([
          {'kind': 'chart', 'id': '2', 'name': 'old fav', 'at': 1},
        ]),
      },
      failing: {HistoryStore.historyKey},
    );
    final s = store(backend);
    await s.record(_playlist(_chart, 'Ballads'));
    await s.toggleFavorite(s.history.single);

    // Kept in memory for the session.
    expect(s.history.single.link, _chart);
    expect(s.favorites.map((e) => e.name), ['Ballads', 'old fav']);
    // The unreadable history stays as it was; favorites were read fine
    // and are saved as usual.
    expect(backend.writes, [HistoryStore.favoritesKey]);
    expect(backend.values[HistoryStore.historyKey], contains('"name":"old"'));
  });

  test('a date out of range drops one entry, not the list', () async {
    final s = store(
      MemoryHistoryBackend({
        HistoryStore.historyKey: jsonEncode([
          {'kind': 'chart', 'id': '1', 'name': 'bad', 'at': 9000000000000000},
          {'kind': 'chart', 'id': '3550', 'name': 'Ballads', 'at': 1},
        ]),
      }),
    );
    await s.load();
    expect(s.history.single.name, 'Ballads');
  });

  test('storage errors do not break the in-memory lists', () async {
    final s = store(_BrokenBackend());
    await s.record(_playlist(_chart, 'Ballads'));
    await s.toggleFavorite(s.history.single);
    expect(s.history.single.link, _chart);
    expect(s.isFavorite(_chart), isTrue);
  });

  test('notifies listeners on changes, not after dispose', () async {
    final s = store(MemoryHistoryBackend());
    var notified = 0;
    s.addListener(() => notified++);
    await s.load();
    await s.record(_playlist(_chart, 'Ballads'));
    expect(notified, 2);

    s.dispose();
    // Must not throw "used after being disposed".
    await s.record(_playlist(_channel, 'Winter'));
  });

  group('PlaylistRepository', () {
    // Recording an open is the playlist screen's job, see
    // playlist_view_model_test.dart. The repository only carries the store.
    test('carries the store but never records loads', () async {
      final api = _Api();
      final s = store(MemoryHistoryBackend());
      final repo = PlaylistRepository(api, history: s, clock: () => now);
      expect(identical(repo.history, s), isTrue);

      await repo.load(_chart);
      await repo.load(_channel);
      // Cache hit and forced refresh.
      await repo.load(_chart);
      await repo.load(_chart, forceRefresh: true);
      api.error = Exception('offline');
      await expectLater(
        repo.load(const FloLink(FloLinkKind.chart, '1')),
        throwsException,
      );
      await pumpEventQueue();
      expect(api.fetches, 4);
      expect(s.history, isEmpty);
    });

    test('works without a history store', () async {
      final repo = PlaylistRepository(_Api());
      expect((await repo.load(_chart)).name, 'name 3550');
    });
  });
}
