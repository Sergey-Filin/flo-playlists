import 'dart:async';

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Fake API whose fetches complete only when the test says so. Uses a
/// MockClient so no real HTTP client is created.
class _SlowApi extends FloApi {
  _SlowApi() : super(client: MockClient((_) async => http.Response('', 500)));

  final completers = <Completer<Playlist>>[];

  @override
  Future<Playlist> fetch(FloLink link) {
    final c = Completer<Playlist>();
    completers.add(c);
    return c.future;
  }

  @override
  void close() {}
}

const _link = FloLink(FloLinkKind.chart, '3550');

Playlist _playlist(String name) =>
    Playlist(link: _link, name: name, tracks: const []);

void main() {
  test('a response arriving after dispose is not cached', () async {
    final api = _SlowApi();
    final repo = PlaylistRepository(api);

    final future = repo.load(_link);
    repo.dispose();
    api.completers.single.complete(_playlist('late'));

    // The caller still gets its result.
    expect((await future).name, 'late');
    expect(repo.peek(_link), isNull);
  });

  test('a forced response arriving after dispose is not cached', () async {
    final api = _SlowApi();
    final repo = PlaylistRepository(api);

    final future = repo.load(_link, forceRefresh: true);
    repo.dispose();
    api.completers.single.complete(_playlist('late'));

    await future;
    expect(repo.peek(_link), isNull);
  });

  test('a failure arriving after dispose still reaches the caller', () async {
    final api = _SlowApi();
    final repo = PlaylistRepository(api);

    final future = repo.load(_link);
    repo.dispose();
    api.completers.single.completeError(
      const FloException(FloErrorKind.network),
    );

    await expectLater(future, throwsA(isA<FloException>()));
    expect(repo.peek(_link), isNull);
  });
}
