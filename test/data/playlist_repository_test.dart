import 'dart:async';

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

/// Fake API: each fetch takes the next queued completer, or answers
/// immediately with a playlist named after the call number. The super
/// constructor gets a [MockClient], so no real HTTP client is ever opened.
class FakeApi extends FloApi {
  FakeApi()
    : super(
        client: MockClient(
          (_) async => throw StateError('FakeApi must not hit the network'),
        ),
      );

  int calls = 0;
  bool closed = false;
  final queue = <Completer<Playlist>>[];
  Object? failWith;

  @override
  Future<Playlist> fetch(FloLink link) {
    calls++;
    if (queue.isNotEmpty) return queue.removeAt(0).future;
    if (failWith != null) return Future.error(failWith!);
    return Future.syncValue(playlist(link, 'v$calls'));
  }

  @override
  void close() => closed = true;
}

Playlist playlist(FloLink link, String name) =>
    Playlist(link: link, name: name, tracks: const []);

const chart = FloLink(FloLinkKind.chart, '3550');
const channel = FloLink(FloLinkKind.channel, '1');

void main() {
  late FakeApi api;
  late DateTime now;
  late PlaylistRepository repo;

  setUp(() {
    api = FakeApi();
    now = DateTime(2026, 12, 8, 12);
    repo = PlaylistRepository(api, clock: () => now);
  });

  group('TTL', () {
    test('second load within ttl hits the cache', () async {
      final a = await repo.load(chart);
      now = now.add(const Duration(minutes: 9, seconds: 59));
      final b = await repo.load(chart);
      expect(api.calls, 1);
      expect(identical(a, b), isTrue);
    });

    test('load after ttl refetches', () async {
      await repo.load(chart);
      now = now.add(const Duration(minutes: 10));
      final b = await repo.load(chart);
      expect(api.calls, 2);
      expect(b.name, 'v2');
    });

    test('links are cached separately', () async {
      await repo.load(chart);
      await repo.load(channel);
      expect(api.calls, 2);
      expect(repo.peek(chart)!.link, chart);
      expect(repo.peek(channel)!.link, channel);
    });
  });

  group('forceRefresh', () {
    test('bypasses a fresh cache and updates it', () async {
      await repo.load(chart);
      final b = await repo.load(chart, forceRefresh: true);
      expect(api.calls, 2);
      expect(b.name, 'v2');
      expect((await repo.load(chart)).name, 'v2');
      expect(api.calls, 2);
    });

    test('dedupes with an in-flight forced load', () async {
      final c = Completer<Playlist>();
      api.queue.add(c);
      final f1 = repo.load(chart, forceRefresh: true);
      final f2 = repo.load(chart, forceRefresh: true);
      expect(identical(f1, f2), isTrue);
      expect(api.calls, 1);
      c.complete(playlist(chart, 'forced'));
      expect((await f1).name, 'forced');
    });

    test('regular load joins an in-flight forced load', () async {
      await repo.load(chart);
      final c = Completer<Playlist>();
      api.queue.add(c);
      final forced = repo.load(chart, forceRefresh: true);
      now = now.add(const Duration(minutes: 11));
      final regular = repo.load(chart);
      expect(identical(forced, regular), isTrue);
      expect(api.calls, 2);
      c.complete(playlist(chart, 'forced'));
      await forced;
    });

    test(
      'older regular response does not overwrite a newer forced one',
      () async {
        final slow = Completer<Playlist>();
        final fast = Completer<Playlist>();
        api.queue
          ..add(slow)
          ..add(fast);
        final regular = repo.load(chart);
        final forced = repo.load(chart, forceRefresh: true);
        expect(api.calls, 2);
        fast.complete(playlist(chart, 'new'));
        await forced;
        slow.complete(playlist(chart, 'old'));
        expect((await regular).name, 'old');
        expect(repo.peek(chart)!.name, 'new');
      },
    );
  });

  group('dedupe', () {
    test('concurrent loads share one request and one future', () async {
      final c = Completer<Playlist>();
      api.queue.add(c);
      final f1 = repo.load(chart);
      final f2 = repo.load(chart);
      expect(identical(f1, f2), isTrue);
      expect(api.calls, 1);
      c.complete(playlist(chart, 'one'));
      expect((await f1).name, 'one');
      expect((await f2).name, 'one');
    });

    test('a new request starts after the previous one finished', () async {
      await repo.load(chart);
      now = now.add(const Duration(hours: 1));
      await repo.load(chart);
      expect(api.calls, 2);
    });
  });

  group('errors', () {
    test('failure is not cached', () async {
      api.failWith = const FloException(FloErrorKind.network);
      await expectLater(repo.load(chart), throwsA(isA<FloException>()));
      expect(repo.peek(chart), isNull);
      api.failWith = null;
      expect((await repo.load(chart)).name, 'v2');
      expect(api.calls, 2);
    });

    test('concurrent callers all get the error, then a retry works', () async {
      final c = Completer<Playlist>();
      api.queue.add(c);
      final f1 = repo.load(chart);
      final f2 = repo.load(chart);
      c.completeError(const FloException(FloErrorKind.timeout));
      await expectLater(f1, throwsA(isA<FloException>()));
      await expectLater(f2, throwsA(isA<FloException>()));
      await repo.load(chart);
      expect(api.calls, 2);
    });

    test('failed refresh keeps the last good value', () async {
      await repo.load(chart);
      api.failWith = const FloException(FloErrorKind.network);
      await expectLater(
        repo.load(chart, forceRefresh: true),
        throwsA(isA<FloException>()),
      );
      expect(repo.peek(chart)!.name, 'v1');
      // Still fresh, so a regular load is served from the cache.
      expect((await repo.load(chart)).name, 'v1');
    });
  });

  group('peek', () {
    test('is null before any load and makes no call', () {
      expect(repo.peek(chart), isNull);
      expect(api.calls, 0);
    });

    test('returns a stale value', () async {
      await repo.load(chart);
      now = now.add(const Duration(days: 1));
      expect(repo.peek(chart)!.name, 'v1');
      expect(api.calls, 1);
    });

    test('returns a stale value after a failed reload', () async {
      await repo.load(chart);
      now = now.add(const Duration(days: 1));
      api.failWith = const FloException(FloErrorKind.network);
      await expectLater(repo.load(chart), throwsA(isA<FloException>()));
      expect(repo.peek(chart)!.name, 'v1');
    });
  });

  group('LRU cap', () {
    FloLink link(int i) => FloLink(FloLinkKind.chart, '$i');

    test('defaults to 30 entries', () {
      expect(PlaylistRepository(api).maxEntries, 30);
    });

    test('drops the least recently used link past maxEntries', () async {
      final small = PlaylistRepository(api, maxEntries: 3, clock: () => now);
      for (var i = 1; i <= 3; i++) {
        await small.load(link(i));
      }
      // A cache hit makes 1 the most recent, so 2 is the oldest now.
      await small.load(link(1));
      expect(api.calls, 3);
      await small.load(link(4));

      expect(small.peek(link(2)), isNull);
      for (final i in [1, 3, 4]) {
        expect(small.peek(link(i)), isNotNull, reason: '$i');
      }
    });

    test('peek also counts as a use', () async {
      final small = PlaylistRepository(api, maxEntries: 2, clock: () => now);
      await small.load(link(1));
      await small.load(link(2));
      small.peek(link(1));
      await small.load(link(3));
      expect(small.peek(link(2)), isNull);
      expect(small.peek(link(1)), isNotNull);
    });

    test('a refetch of a cached link does not grow the cache', () async {
      final small = PlaylistRepository(api, maxEntries: 2, clock: () => now);
      await small.load(link(1));
      await small.load(link(2));
      await small.load(link(2), forceRefresh: true);
      await small.load(link(1), forceRefresh: true);
      expect(small.peek(link(1))!.name, 'v4');
      expect(small.peek(link(2))!.name, 'v3');
    });
  });

  test('dispose closes the api', () {
    repo.dispose();
    expect(api.closed, isTrue);
  });
}
