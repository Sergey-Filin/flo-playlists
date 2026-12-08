import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/language_settings.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/platform/incoming_links.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const chartLink = FloLink(FloLinkKind.chart, '3550');
const channelLink = FloLink(FloLinkKind.channel, '51438');

typedef LoadHandler = Future<Playlist> Function(FloLink link, bool force);

/// Repository double: answers from [handler] and [cached], never the network.
class FakeRepository extends PlaylistRepository {
  FakeRepository({LoadHandler? handler, this.cached})
    : handler = handler ?? ((link, _) async => samplePlaylist(link: link)),
      super(FloApi(client: MockClient((_) async => http.Response('', 500))));

  LoadHandler handler;
  Playlist? cached;
  final calls = <({FloLink link, bool force})>[];

  @override
  Future<Playlist> load(FloLink link, {bool forceRefresh = false}) {
    calls.add((link: link, force: forceRefresh));
    return handler(link, forceRefresh);
  }

  @override
  Playlist? peek(FloLink link) => cached;
}

const sampleCharts = [
  ChartMenuItem(id: '1', name: 'FLO 차트'),
  ChartMenuItem(id: '3550', name: '국내 발라드'),
  ChartMenuItem(id: '3559', name: '해외 팝'),
];

/// Chart list double: answers from [handler], counts calls.
class FakeChartMenuSource implements ChartMenuSource {
  FakeChartMenuSource({Future<List<ChartMenuItem>> Function()? handler})
    : handler = handler ?? (() async => sampleCharts);

  Future<List<ChartMenuItem>> Function() handler;
  int calls = 0;

  @override
  Future<List<ChartMenuItem>> fetchChartMenu() {
    calls++;
    return handler();
  }
}

/// Shared text source driven by the test.
class FakeIncomingLinks implements IncomingLinks {
  FakeIncomingLinks({this.initial});

  final String? initial;
  final controller = StreamController<String>.broadcast();

  @override
  Future<String?> initialText() async => initial;

  @override
  Stream<String> get texts => controller.stream;

  /// Not awaited: the app disposes it too, and a second close() would
  /// return a done future tied to the widget test's fake async zone.
  @override
  void dispose() => unawaited(controller.close());
}

Playlist samplePlaylist({
  FloLink link = chartLink,
  String name = '국내 발라드 차트',
  List<Track>? tracks,
  String description = '',
}) => Playlist(
  link: link,
  name: name,
  description: description,
  period: link.kind == FloLinkKind.chart ? '11/30 ~ 12/07' : null,
  creator: link.kind == FloLinkKind.channel ? 'FLO' : null,
  updatedAt: link.kind == FloLinkKind.channel ? DateTime(2026, 12, 3) : null,
  coverUrl: 'https://cdn.example/cover.jpg',
  tracks: tracks ?? sampleTracks,
);

const sampleTracks = [
  Track(
    id: 1,
    title: '이 밤을 빌려 말해요',
    artist: 'PLAVE',
    album: 'Caligo Pt.2',
    duration: Duration(minutes: 3),
    rank: RankChange(RankTrend.up, 3),
  ),
  Track(
    id: 2,
    title: 'Hello',
    artist: 'Ahn Ye Eun',
    album: 'Winter Story',
    duration: Duration(minutes: 4, seconds: 5),
    rank: RankChange(RankTrend.down, 2),
  ),
  Track(
    id: 3,
    title: '겨울잠',
    artist: 'IU',
    album: 'Pieces',
    duration: Duration(minutes: 2, seconds: 50),
    rank: RankChange(RankTrend.same),
  ),
  Track(
    id: 4,
    title: 'Again',
    artist: 'BIBI',
    album: '',
    duration: Duration(hours: 1, minutes: 2, seconds: 3),
    rank: RankChange(RankTrend.isNew),
  ),
  Track(
    id: 5,
    title: 'Zebra',
    artist: 'Akmu',
    album: 'Love Lee',
    rank: RankChange(RankTrend.rising, 12),
  ),
];

/// Pumps the app at [size] with [defaultRoute] as the startup URL.
Future<void> pumpApp(
  WidgetTester tester, {
  required PlaylistRepository repository,
  Size size = const Size(400, 900),
  String defaultRoute = '/',
  Locale? locale = const Locale('en'),
  IncomingLinks? incomingLinks,
  ChartMenuSource? chartMenu,
  HistoryStore? history,
  LanguageSettings? language,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.defaultRouteNameTestValue = defaultRoute;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  await tester.pumpWidget(
    FloPlaylistsApp(
      repository: repository,
      chartMenu: chartMenu,
      history: history,
      language: language,
      incomingLinks: incomingLinks,
      locale: locale,
    ),
  );
  await settle(tester);
}

/// Lets futures, route transitions and image errors finish. Not
/// pumpAndSettle: the skeleton pulse repeats forever.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

http.Response _fixture(String name) => http.Response.bytes(
  utf8.encode(File('test/fixtures/$name').readAsStringSync()),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Real repository and API over the recorded fixtures.
PlaylistRepository fixtureRepository({HistoryStore? history}) =>
    PlaylistRepository(
      history: history,
      FloApi(
        client: MockClient((req) async {
          final path = req.url.path;
          if (path.contains('/chart/')) return _fixture('chart_3550.json');
          if (path.contains('/channel/')) return _fixture('channel_51438.json');
          if (path.endsWith('/track/list')) return _fixture('track_list.json');
          return http.Response('{}', 404);
        }),
      ),
    );

/// Makes every Clipboard.getData and Clipboard.setData call fail with a
/// PlatformException, as browsers do when clipboard access is denied.
void failClipboard(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      // Clipboard.hasStrings stays quiet: text fields poll it on focus.
      if (call.method == 'Clipboard.getData' ||
          call.method == 'Clipboard.setData') {
        throw PlatformException(code: 'denied', message: 'clipboard denied');
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}
