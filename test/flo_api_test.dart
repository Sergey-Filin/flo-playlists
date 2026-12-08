import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response json(String body, [int status = 200]) => http.Response.bytes(
  utf8.encode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response html(String body, int status) => http.Response.bytes(
  utf8.encode(body),
  status,
  headers: {'content-type': 'text/html; charset=utf-8'},
);

const chartLink = FloLink(FloLinkKind.chart, '3550');
const channelLink = FloLink(FloLinkKind.channel, '51438');

/// Serves the chart from [chartBody] and durations from the fixture.
FloApi chartApi(String chartBody) => FloApi(
  client: MockClient((req) async {
    if (req.url.path.endsWith('/meta/v1/track/list')) {
      return json(fixture('track_list.json'));
    }
    return json(chartBody);
  }),
);

Matcher throwsFlo(FloErrorKind kind) =>
    throwsA(isA<FloException>().having((e) => e.kind, 'kind', kind));

void main() {
  group('parsePlayTime', () {
    test('valid values', () {
      expect(parsePlayTime('03:00'), const Duration(minutes: 3));
      expect(parsePlayTime('0:59'), const Duration(seconds: 59));
      expect(parsePlayTime('1:02:03'), const Duration(seconds: 3723));
    });

    test('invalid values return null', () {
      for (final raw in <Object?>[
        null,
        '',
        'ab:cd',
        '-1:30',
        '3:75',
        '1:60:00',
        '1:2:3:4',
        '99999999999999999999',
        '1:99999999999999999999',
        180,
      ]) {
        expect(parsePlayTime(raw), isNull, reason: '$raw');
      }
    });

    test('formatTrackDuration', () {
      expect(formatTrackDuration(const Duration(seconds: 185)), '3:05');
      expect(formatTrackDuration(const Duration(seconds: 3723)), '1:02:03');
    });
  });

  group('FloApi chart', () {
    test('tracks, batch durations, fallback cover and fields', () async {
      final requested = <Uri>[];
      final api = FloApi(
        client: MockClient((req) async {
          requested.add(req.url);
          if (req.url.path.contains('/browser/chart/3550/track/list')) {
            return json(fixture('chart_3550.json'));
          }
          if (req.url.path.endsWith('/meta/v1/track/list')) {
            return json(fixture('track_list.json'));
          }
          return json('{}', 404);
        }),
      );

      final p = await api.fetch(chartLink);

      expect(p.link, chartLink);
      expect(p.isChart, isTrue);
      expect(p.name, '국내 발라드 차트');
      expect(p.description, '');
      expect(p.period, '11/30 ~ 12/07');
      expect(p.creator, isNull);
      // The chart endpoint without /track/list answered 404 here.
      expect(p.updatedAt, isNull);
      expect(p.coverUrl, contains('447921948'));
      expect(p.coverUrl, contains('500x500'));
      expect(p.tracks, hasLength(3));
      final first = p.tracks.first;
      expect(first.id, 568152509);
      expect(first.title, '이 밤을 빌려 말해요');
      expect(first.artist, 'PLAVE');
      expect(first.album, startsWith('이 밤을 빌려 말해요 ('));
      expect(first.coverUrl, contains('140x140'));
      expect(first.duration, const Duration(minutes: 3));
      expect(p.tracks.every((t) => t.duration != null), isTrue);
      expect(requested, hasLength(3));
      expect(
        requested.map((u) => u.path),
        contains('/api/display/v1/browser/chart/3550'),
      );
      final durations = requested.singleWhere(
        (u) => u.path.endsWith('/meta/v1/track/list'),
      );
      expect(
        durations.queryParameters['trackIdList']!.split(','),
        hasLength(3),
      );
    });

    test('rank of every track as in the fixture', () async {
      final p = await chartApi(fixture('chart_3550.json')).fetch(chartLink);
      for (final t in p.tracks) {
        expect(t.rank, const RankChange(RankTrend.same));
      }
    });

    test('rank up, down, new and rising', () async {
      final body = jsonDecode(fixture('chart_3550.json')) as Map;
      final tracks = _map(body['data'])['trackList'] as List;
      _map(tracks[0])['rank'] = {'newYn': 'N', 'rankBadge': 4};
      _map(tracks[1])['rank'] = {'newYn': 'N', 'rankBadge': -12};
      _map(tracks[2])['rank'] = {'newYn': 'Y', 'rankBadge': 0};
      tracks.add({
        ...(tracks[0] as Map),
        'id': 1,
        'rank': {'newYn': 'N', 'soaringYn': 'Y', 'rankBadge': 30},
      });
      tracks.add({...(tracks[0] as Map), 'id': 2, 'rank': 'weird'});

      final p = await chartApi(jsonEncode(body)).fetch(chartLink);

      expect(p.tracks.map((t) => t.rank).toList(), [
        const RankChange(RankTrend.up, 4),
        const RankChange(RankTrend.down, 12),
        const RankChange(RankTrend.isNew),
        const RankChange(RankTrend.rising, 30),
        null,
      ]);
    });

    test('description is trimmed, track list updatedAt as KST', () async {
      final body = jsonDecode(fixture('chart_3550.json')) as Map;
      _map(body['data'])['description'] = '  Weekly ballads \n';
      _map(body['data'])['updateDateTime'] = '2026-12-08 00:25:41';
      final p = await chartApi(jsonEncode(body)).fetch(chartLink);
      expect(p.description, 'Weekly ballads');
      expect(p.updatedAt, DateTime.utc(2026, 12, 7, 15, 25, 41));
      expect(p.updatedAt!.isUtc, isTrue);
    });

    group('update time from the chart endpoint', () {
      FloApi api(FutureOr<http.Response> Function() meta) => FloApi(
        client: MockClient((req) async {
          final path = req.url.path;
          if (path.endsWith('/browser/chart/3550')) return await meta();
          if (path.endsWith('/meta/v1/track/list')) {
            return json(fixture('track_list.json'));
          }
          return json(fixture('chart_3550.json'));
        }),
      );

      test('chart.updateDateTime is KST, stored as UTC', () async {
        final p = await api(() => json(fixture('chart_3550_meta.json')))
            .fetch(chartLink);
        // "2026-12-08 00:06:56" in Seoul.
        expect(p.updatedAt, DateTime.utc(2026, 12, 7, 15, 6, 56));
        expect(p.updatedAt!.isUtc, isTrue);
        expect(p.period, '11/30 ~ 12/07');
        expect(p.tracks, hasLength(3));
      });

      test('null when the call fails, chart still loads', () async {
        for (final respond in <FutureOr<http.Response> Function()>[
          () => html('<html>oops</html>', 500),
          () => json('{"code":"2000000","data":{"chart":"x"}}'),
          () => json(
            '{"code":"2000000","data":{"chart":{"updateDateTime":"12/08"}}}',
          ),
          () => throw const SocketException('down'),
        ]) {
          final p = await api(respond).fetch(chartLink);
          expect(p.updatedAt, isNull);
          expect(p.tracks, hasLength(3));
        }
      });
    });

    group('optional calls have a short budget', () {
      const budget = Duration(milliseconds: 100);

      /// Track list after [listDelay]; [meta] and [durations] answer the
      /// update time and play time calls, `null` means they never answer.
      FloApi api({
        Duration listDelay = Duration.zero,
        Duration? meta,
        Duration? durations,
      }) {
        Future<http.Response> after(Duration? d, String body) async {
          if (d == null) return await Completer<http.Response>().future;
          await Future<void>.delayed(d);
          return json(body);
        }

        return FloApi(
          timeout: const Duration(seconds: 2),
          optionalTimeout: budget,
          client: MockClient((req) {
            final path = req.url.path;
            if (path.endsWith('/browser/chart/3550')) {
              return after(meta, fixture('chart_3550_meta.json'));
            }
            if (path.endsWith('/meta/v1/track/list')) {
              return after(durations, fixture('track_list.json'));
            }
            return after(listDelay, fixture('chart_3550.json'));
          }),
        );
      }

      test('hung extras are dropped after the budget', () async {
        final watch = Stopwatch()..start();
        final p = await api().fetch(chartLink);
        expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
        expect(p.tracks, hasLength(3));
        expect(p.tracks.every((t) => t.duration == null), isTrue);
        // The track list itself has updateDateTime: null.
        expect(p.updatedAt, isNull);
      });

      test('a hung duration call does not drop a fast update time', () async {
        final watch = Stopwatch()..start();
        final p = await api(meta: Duration.zero).fetch(chartLink);
        expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
        expect(p.tracks.every((t) => t.duration == null), isTrue);
        expect(p.updatedAt, DateTime.utc(2026, 12, 7, 15, 6, 56));
      });

      test('a hung update time does not drop fast durations', () async {
        final p = await api(durations: Duration.zero).fetch(chartLink);
        expect(p.tracks.first.duration, isNotNull);
      });

      test('the budget starts once the track list is in', () async {
        // The update time takes longer than the budget, but arrives while
        // the slower track list is still loading.
        final p = await api(
          listDelay: const Duration(milliseconds: 300),
          meta: const Duration(milliseconds: 150),
          durations: Duration.zero,
        ).fetch(chartLink);
        expect(p.updatedAt, DateTime.utc(2026, 12, 7, 15, 6, 56));
        expect(p.tracks.first.duration, isNotNull);
      });
    });

    test('still loads when the duration call fails', () async {
      final api = FloApi(
        client: MockClient(
          (req) async => req.url.path.contains('/browser/chart/')
              ? json(fixture('chart_3550.json'))
              : html('<html>oops</html>', 500),
        ),
      );
      final p = await api.fetch(chartLink);
      expect(p.tracks, hasLength(3));
      expect(p.tracks.every((t) => t.duration == null), isTrue);
    });

    test('still loads when the duration call has a broken shape', () async {
      final api = FloApi(
        client: MockClient(
          (req) async => req.url.path.contains('/browser/chart/')
              ? json(fixture('chart_3550.json'))
              : json('{"code":"2000000","data":{"list":[{"id":"x"},7]}}'),
        ),
      );
      final p = await api.fetch(chartLink);
      expect(p.tracks.every((t) => t.duration == null), isTrue);
    });
  });

  group('FloApi channel', () {
    test('cover, curator, updatedAt and inline durations', () async {
      final api = FloApi(
        client: MockClient((_) async => json(fixture('channel_51438.json'))),
      );
      final p = await api.fetch(channelLink);
      expect(p.link, channelLink);
      expect(p.isChart, isFalse);
      expect(p.name, '겨울날 포근한 어쿠스틱 Top 40');
      expect(p.creator, 'FLO');
      expect(p.description, '');
      expect(p.period, isNull);
      expect(p.updatedAt, DateTime(2026, 12, 3, 17, 29, 17));
      expect(p.coverUrl, contains('/channel/rep/'));
      expect(p.coverUrl, contains('500x500'));
      expect(p.tracks, hasLength(2));
      expect(p.tracks.first.artist, '자전거 탄 풍경');
      expect(p.tracks.first.duration, const Duration(minutes: 3, seconds: 43));
      expect(p.tracks.every((t) => t.rank == null), isTrue);
    });

    test('odd optional fields fall back instead of failing', () async {
      final body = jsonDecode(fixture('channel_51438.json')) as Map;
      final data = body['data'] as Map;
      data['description'] = 42;
      data['creator'] = 'FLO';
      data['updateDateTime'] = '2026/12/03';
      data['imgList'] = null;
      _map((data['trackList'] as List).first)['playTime'] = '3:75';
      final api = FloApi(
        client: MockClient((_) async => json(jsonEncode(body))),
      );

      final p = await api.fetch(channelLink);

      expect(p.description, '');
      expect(p.creator, isNull);
      expect(p.updatedAt, isNull);
      expect(p.coverUrl, _map(data['img'])['urlFormat']);
      expect(p.tracks.first.duration, isNull);
    });
  });

  group('FloApi errors', () {
    Future<void> expectKind(
      FutureOr<http.Response> Function() respond,
      FloErrorKind kind, {
      FloLink link = chartLink,
    }) async {
      final api = FloApi(client: MockClient((_) async => await respond()));
      await expectLater(api.fetch(link), throwsFlo(kind));
    }

    test('HTML 404 is notFound', () async {
      await expectKind(
        () => html('<html>Not Found</html>', 404),
        FloErrorKind.notFound,
      );
    });

    test('HTML 500 is badResponse', () async {
      await expectKind(
        () => html('<html>Internal error</html>', 500),
        FloErrorKind.badResponse,
      );
    });

    test('JSON 503 is badResponse', () async {
      await expectKind(
        () => json('{"code":"5000000","data":null}', 503),
        FloErrorKind.badResponse,
      );
    });

    test('400 with code 4000099 is notFound', () async {
      await expectKind(
        () => json('{"code":"4000099","message":"bad param"}', 400),
        FloErrorKind.notFound,
      );
    });

    test('code 4000099 with HTTP 200 is notFound', () async {
      await expectKind(
        () => json('{"code":"4000099","message":"bad param"}'),
        FloErrorKind.notFound,
      );
    });

    test('code 2040001 without data is notFound', () async {
      await expectKind(
        () => json('{"code":"2040001","message":"요청 결과 정보가 없습니다."}'),
        FloErrorKind.notFound,
        link: channelLink,
      );
    });

    test('code 2040001 with empty data is notFound', () async {
      await expectKind(
        () => json('{"code":"2040001","data":{}}'),
        FloErrorKind.notFound,
      );
    });

    test('HTML with HTTP 200 is badResponse', () async {
      await expectKind(
        () => html('<html>maintenance</html>', 200),
        FloErrorKind.badResponse,
      );
    });

    test('JSON that is not an object is badResponse', () async {
      await expectKind(() => json('[1,2,3]'), FloErrorKind.badResponse);
    });

    test('unknown code is badResponse', () async {
      await expectKind(
        () => json('{"code":"9999999","data":{}}'),
        FloErrorKind.badResponse,
      );
    });

    test('chart name of a wrong type is badResponse', () async {
      final body = jsonDecode(fixture('chart_3550.json')) as Map;
      _map(body['data'])['name'] = 5;
      final api = chartApi(jsonEncode(body));
      await expectLater(
        api.fetch(chartLink),
        throwsA(
          isA<FloException>()
              .having((e) => e.kind, 'kind', FloErrorKind.badResponse)
              .having((e) => e.detail, 'detail', contains('name')),
        ),
      );
    });

    test('trackList of a wrong type is badResponse', () async {
      final body = jsonDecode(fixture('channel_51438.json')) as Map;
      _map(body['data'])['trackList'] = {'0': 'x'};
      await expectKind(
        () => json(jsonEncode(body)),
        FloErrorKind.badResponse,
        link: channelLink,
      );
    });

    test('imgList entries of a wrong shape are ignored', () async {
      final body = jsonDecode(fixture('channel_51438.json')) as Map;
      _map(body['data'])['imgList'] = [
        'x',
        {'size': '500', 'url': 1},
      ];
      _map(body['data'])['img'] = 'nope';
      final api = FloApi(
        client: MockClient((_) async => json(jsonEncode(body))),
      );
      final p = await api.fetch(channelLink);
      expect(p.coverUrl, isNull);
    });

    test('slow response is timeout', () async {
      final api = FloApi(
        timeout: const Duration(milliseconds: 50),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          return json(fixture('chart_3550.json'));
        }),
      );
      await expectLater(api.fetch(chartLink), throwsFlo(FloErrorKind.timeout));
    });

    test('socket error is network', () async {
      await expectKind(
        () => throw const SocketException('down'),
        FloErrorKind.network,
      );
    });

    test('client exception is network', () async {
      await expectKind(
        () => throw http.ClientException('connection reset'),
        FloErrorKind.network,
      );
    });
  });

  group('FloApi chart menu', () {
    FloApi menuApi(FutureOr<http.Response> Function(http.Request) respond) =>
        FloApi(client: MockClient((req) async => await respond(req)));

    test('all 18 charts from the fixture, in order', () async {
      Uri? asked;
      final api = menuApi((req) {
        asked = req.url;
        return json(fixture('chart_menu.json'));
      });
      final charts = await api.fetchChartMenu();
      expect(asked?.path, '/api/display/v1/browser/chart/1');
      expect(charts, hasLength(18));
      expect(charts.first, const ChartMenuItem(id: '1', name: 'FLO 차트'));
      expect(charts[1], const ChartMenuItem(id: '3550', name: '국내 발라드'));
      expect(charts.last.id, '3574');
      expect(charts[1].link, chartLink);
    });

    test('entries without a usable id or name are skipped', () async {
      final api = menuApi(
        (_) => json('''
{"code": "2000000", "data": {"popularityChart": [
  {"id": 3550, "name": " 국내 발라드 "},
  {"id": "3559", "name": "해외 팝"},
  {"id": null, "name": "no id"},
  {"id": "x1", "name": "bad id"},
  {"id": 3571},
  {"id": 3554, "name": "  "},
  "junk"
]}}
'''),
      );
      expect(await api.fetchChartMenu(), const [
        ChartMenuItem(id: '3550', name: '국내 발라드'),
        ChartMenuItem(id: '3559', name: '해외 팝'),
      ]);
    });

    test('missing popularityChart is badResponse', () async {
      final api = menuApi(
        (_) => json('{"code": "2000000", "data": {"chart": {}}}'),
      );
      await expectLater(
        api.fetchChartMenu(),
        throwsFlo(FloErrorKind.badResponse),
      );
    });

    test('an empty list is badResponse', () async {
      final api = menuApi(
        (_) => json('{"code": "2000000", "data": {"popularityChart": []}}'),
      );
      await expectLater(
        api.fetchChartMenu(),
        throwsFlo(FloErrorKind.badResponse),
      );
    });

    test('HTTP 400 is notFound', () async {
      final api = menuApi((_) => json('{"code": "4000099"}', 400));
      await expectLater(api.fetchChartMenu(), throwsFlo(FloErrorKind.notFound));
    });

    test('HTML 500 is badResponse', () async {
      final api = menuApi((_) => html('<html>oops</html>', 500));
      await expectLater(
        api.fetchChartMenu(),
        throwsFlo(FloErrorKind.badResponse),
      );
    });

    test('socket error is network', () async {
      final api = menuApi((_) => throw const SocketException('down'));
      await expectLater(api.fetchChartMenu(), throwsFlo(FloErrorKind.network));
    });

    test('slow response is timeout', () async {
      final api = FloApi(
        timeout: const Duration(milliseconds: 50),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          return json(fixture('chart_menu.json'));
        }),
      );
      await expectLater(api.fetchChartMenu(), throwsFlo(FloErrorKind.timeout));
    });
  });
}

/// A decoded JSON object, typed so fixtures can be edited in place.
Map<String, dynamic> _map(Object? json) => json! as Map<String, dynamic>;
