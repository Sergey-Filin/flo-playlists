import 'dart:async';

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flo_playlists/ui/playlist_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

/// API whose every fetch waits for the next queued completer.
class _ControlledApi extends FloApi {
  _ControlledApi()
    : super(client: MockClient((_) async => http.Response('', 500)));

  final queue = <Completer<Playlist>>[];

  @override
  Future<Playlist> fetch(FloLink link) {
    final c = Completer<Playlist>();
    queue.add(c);
    return c.future;
  }
}

/// [FakeRepository] that hands out a history store, like the app's
/// repository does.
class _HistoryRepository extends FakeRepository {
  _HistoryRepository(this.store, {super.handler, super.cached});

  final HistoryStore store;

  @override
  HistoryStore? get history => store;
}

void main() {
  test('starts loading, then has data', () async {
    final vm = PlaylistViewModel(repository: FakeRepository(), link: chartLink);
    addTearDown(vm.dispose);
    expect(vm.status, PlaylistStatus.loading);
    await pumpEventQueue();
    expect(vm.status, PlaylistStatus.data);
    expect(vm.visibleTracks.map((e) => e.position), [0, 1, 2, 3, 4]);
  });

  test('peeked data is shown at once and a failed background check keeps '
      'it', () async {
    final repo = FakeRepository(
      cached: samplePlaylist(name: 'Cached'),
      handler: (_, _) async => throw const FloException(FloErrorKind.network),
    );
    final vm = PlaylistViewModel(repository: repo, link: chartLink);
    addTearDown(vm.dispose);
    expect(vm.status, PlaylistStatus.data);
    await pumpEventQueue();
    expect(vm.status, PlaylistStatus.data);
    expect(vm.playlist!.name, 'Cached');
  });

  test('any error ends in the error state', () async {
    final repo = FakeRepository(
      handler: (_, _) async => throw const FormatException('bad'),
    );
    final vm = PlaylistViewModel(repository: repo, link: chartLink);
    addTearDown(vm.dispose);
    await pumpEventQueue();
    expect(vm.status, PlaylistStatus.error);
    expect(vm.error, FloErrorKind.badResponse);
  });

  test('refresh sets the flag, keeps data on failure', () async {
    final repo = FakeRepository();
    final vm = PlaylistViewModel(repository: repo, link: chartLink);
    addTearDown(vm.dispose);
    await pumpEventQueue();

    final pending = Completer<Playlist>();
    repo.handler = (_, _) => pending.future;
    final result = vm.refresh();
    expect(vm.refreshing, isTrue);
    expect(vm.status, PlaylistStatus.data);
    pending.completeError(const FloException(FloErrorKind.timeout));
    expect(await result, FloErrorKind.timeout);
    expect(vm.refreshing, isFalse);
    expect(vm.status, PlaylistStatus.data);
    expect(vm.playlist, isNotNull);
  });

  test('a refresh while one is running joins it', () async {
    final repo = FakeRepository();
    final vm = PlaylistViewModel(repository: repo, link: chartLink);
    addTearDown(vm.dispose);
    await pumpEventQueue();
    final callsBefore = repo.calls.length;

    final pending = Completer<Playlist>();
    repo.handler = (_, _) => pending.future;
    final first = vm.refresh();
    final second = vm.refresh();
    expect(repo.calls.length, callsBefore + 1);
    expect(identical(first, second), isTrue);
    pending.completeError(const FloException(FloErrorKind.network));
    expect(await second, FloErrorKind.network);
    expect(vm.refreshing, isFalse);

    // After it ends, the next refresh is a new request.
    repo.handler = (link, _) async => samplePlaylist(link: link, name: 'New');
    expect(await vm.refresh(), isNull);
    expect(repo.calls.length, callsBefore + 2);
    expect(vm.playlist!.name, 'New');
  });

  test(
    'a repository that throws synchronously does not stick the refresh',
    () async {
      final repo = FakeRepository();
      final vm = PlaylistViewModel(repository: repo, link: chartLink);
      addTearDown(vm.dispose);
      await pumpEventQueue();

      repo.handler = (_, _) => throw const FloException(FloErrorKind.network);
      expect(await vm.refresh(), FloErrorKind.network);
      expect(vm.refreshing, isFalse);
      repo.handler = (link, _) async => samplePlaylist(link: link, name: 'New');
      expect(await vm.refresh(), isNull);
      expect(vm.playlist!.name, 'New');
    },
  );

  test(
    'a slow regular load does not overwrite a newer forced refresh',
    () async {
      var now = DateTime(2026, 12, 8);
      final api = _ControlledApi();
      final repo = PlaylistRepository(api, clock: () => now);
      addTearDown(repo.dispose);

      // Stale cache entry: the page shows it and starts a quiet regular load.
      final first = repo.load(chartLink);
      api.queue.removeAt(0).complete(samplePlaylist(name: 'cached'));
      await first;
      now = now.add(const Duration(hours: 1));

      final vm = PlaylistViewModel(repository: repo, link: chartLink);
      addTearDown(vm.dispose);
      expect(vm.playlist!.name, 'cached');
      final slow = api.queue.removeAt(0);

      final refresh = vm.refresh();
      api.queue.removeAt(0).complete(samplePlaylist(name: 'new'));
      expect(await refresh, isNull);
      expect(vm.playlist!.name, 'new');

      slow.complete(samplePlaylist(name: 'old'));
      await pumpEventQueue();
      expect(vm.playlist!.name, 'new');
      expect(repo.peek(chartLink)!.name, 'new');
    },
  );

  test('search is case-insensitive and works for Korean', () async {
    final vm = PlaylistViewModel(repository: FakeRepository(), link: chartLink);
    addTearDown(vm.dispose);
    await pumpEventQueue();

    vm.setQuery('밤을');
    expect(vm.visibleTracks.single.position, 0);
    vm.setQuery('  plave ');
    expect(vm.visibleTracks.single.track.artist, 'PLAVE');
    vm.setQuery('PIECES');
    expect(vm.visibleTracks.single.position, 2);
  });

  test('sorts by duration with unknown durations last', () async {
    final vm = PlaylistViewModel(repository: FakeRepository(), link: chartLink);
    addTearDown(vm.dispose);
    await pumpEventQueue();

    vm.setSort(TrackSort.duration);
    expect(vm.visibleTracks.map((e) => e.position), [2, 0, 1, 3, 4]);
    vm.setAscending(false);
    expect(vm.visibleTracks.map((e) => e.position), [3, 1, 0, 2, 4]);
    vm.setSort(TrackSort.position);
    expect(vm.visibleTracks.map((e) => e.position), [4, 3, 2, 1, 0]);
    vm
      ..setAscending(true)
      ..setSort(TrackSort.artist);
    expect(vm.visibleTracks.map((e) => e.track.artist), [
      'Ahn Ye Eun',
      'Akmu',
      'BIBI',
      'IU',
      'PLAVE',
    ]);
    vm.setAscending(false);
    expect(vm.visibleTracks.first.track.artist, 'PLAVE');
  });

  group('new-only filter', () {
    // Two NEW entries so search and sort have something to act on.
    final tracks = [
      ...sampleTracks,
      const Track(
        id: 6,
        title: 'Ditto',
        artist: 'NewJeans',
        album: 'OMG',
        duration: Duration(minutes: 3, seconds: 5),
        rank: RankChange(RankTrend.isNew),
      ),
    ];

    Future<PlaylistViewModel> loaded(List<Track> list) async {
      final vm = PlaylistViewModel(
        repository: FakeRepository(
          handler: (link, _) async => samplePlaylist(link: link, tracks: list),
        ),
        link: chartLink,
      );
      addTearDown(vm.dispose);
      await pumpEventQueue();
      return vm;
    }

    test('keeps only NEW entries with their chart positions', () async {
      final vm = await loaded(tracks);
      expect(vm.hasNewTracks, isTrue);
      expect(vm.newOnly, isFalse);

      var notified = 0;
      vm
        ..addListener(() => notified++)
        ..setNewOnly(true)
        ..setNewOnly(true);
      expect(notified, 1);
      expect(vm.newOnly, isTrue);
      expect(vm.visibleTracks.map((e) => e.position), [3, 5]);

      vm.setNewOnly(false);
      expect(vm.visibleTracks, hasLength(6));
    });

    test('combines with search and sort', () async {
      final vm = await loaded(tracks);
      vm
        ..setNewOnly(true)
        ..setSort(TrackSort.title);
      expect(vm.visibleTracks.map((e) => e.track.title), ['Again', 'Ditto']);
      vm.setAscending(false);
      expect(vm.visibleTracks.map((e) => e.track.title), ['Ditto', 'Again']);

      vm.setQuery('newjeans');
      expect(vm.visibleTracks.single.position, 5);
      // A match that is not NEW stays hidden.
      vm.setQuery('IU');
      expect(vm.visibleTracks, isEmpty);
    });

    test('survives a refresh and reports lists without NEW entries', () async {
      final vm = await loaded(tracks);
      vm.setNewOnly(true);
      await vm.refresh();
      expect(vm.newOnly, isTrue);
      expect(vm.visibleTracks.map((e) => e.position), [3, 5]);

      final plain = await loaded([sampleTracks[0], sampleTracks[1]]);
      expect(plain.hasNewTracks, isFalse);
    });
  });

  group('history', () {
    late HistoryStore store;

    setUp(() => store = HistoryStore(MemoryHistoryBackend()));

    test('records the opened playlist once data arrives', () async {
      final vm = PlaylistViewModel(
        repository: _HistoryRepository(store),
        link: chartLink,
      );
      addTearDown(vm.dispose);
      expect(store.history, isEmpty);
      await pumpEventQueue();
      expect(store.history.single.name, '국내 발라드 차트');
    });

    test('refreshes do not record again', () async {
      var n = 0;
      final repo = _HistoryRepository(
        store,
        handler: (link, _) async => samplePlaylist(link: link, name: 'v${++n}'),
      );
      final vm = PlaylistViewModel(repository: repo, link: chartLink);
      addTearDown(vm.dispose);
      await pumpEventQueue();
      final openedAt = store.history.single.openedAt;

      expect(await vm.refresh(), isNull);
      expect(await vm.refresh(), isNull);
      expect(vm.playlist!.name, 'v3');
      expect(store.history.single.name, 'v1');
      expect(store.history.single.openedAt, openedAt);
    });

    test('a cached open records the fresh data once', () async {
      final repo = _HistoryRepository(
        store,
        cached: samplePlaylist(name: 'Cached'),
        handler: (link, _) async => samplePlaylist(link: link, name: 'Fresh'),
      );
      final vm = PlaylistViewModel(repository: repo, link: chartLink);
      addTearDown(vm.dispose);
      await pumpEventQueue();
      expect(store.history.single.name, 'Fresh');
    });

    test(
      'a cached open records the cached data when the check fails',
      () async {
        final repo = _HistoryRepository(
          store,
          cached: samplePlaylist(name: 'Cached'),
          handler: (_, _) async =>
              throw const FloException(FloErrorKind.network),
        );
        final vm = PlaylistViewModel(repository: repo, link: chartLink);
        addTearDown(vm.dispose);
        await pumpEventQueue();
        expect(store.history.single.name, 'Cached');
      },
    );

    test('a failed open records nothing, a retry that works does', () async {
      final repo = _HistoryRepository(
        store,
        handler: (_, _) async => throw const FloException(FloErrorKind.network),
      );
      final vm = PlaylistViewModel(repository: repo, link: chartLink);
      addTearDown(vm.dispose);
      await pumpEventQueue();
      expect(vm.status, PlaylistStatus.error);
      expect(store.history, isEmpty);

      repo.handler = (link, _) async => samplePlaylist(link: link);
      await vm.retry();
      await pumpEventQueue();
      expect(store.history.single.link, chartLink);
    });

    test('each opening of the page records', () async {
      final repo = _HistoryRepository(store);
      final first = PlaylistViewModel(repository: repo, link: chartLink);
      await pumpEventQueue();
      first.dispose();
      final second = PlaylistViewModel(repository: repo, link: channelLink);
      addTearDown(second.dispose);
      await pumpEventQueue();
      expect(store.history.map((e) => e.link), [channelLink, chartLink]);
    });
  });
}
