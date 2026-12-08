import 'dart:convert';

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/platform/incoming_links.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

// Chart 3550 trimmed to three tracks. No imgList anywhere, so the run never
// touches the image CDN.
const _chartJson = '''
{
  "code": "2000000",
  "data": {
    "id": 3550,
    "name": "Ballad chart",
    "type": "RANK_CHART",
    "basedOnUpdate": "11/30 ~ 12/07",
    "trackList": [
      {
        "id": 101,
        "name": "Borrowing this night",
        "artistList": [{"id": 1, "name": "PLAVE"}],
        "album": {"id": 11, "title": "Caligo Pt.2"},
        "rank": {"rankBadge": 3, "newYn": "N", "soaringYn": "N"}
      },
      {
        "id": 102,
        "name": "Hello",
        "artistList": [{"id": 2, "name": "Ahn Ye Eun"}],
        "album": {"id": 12, "title": "Winter Story"},
        "rank": {"rankBadge": -2, "newYn": "N", "soaringYn": "N"}
      },
      {
        "id": 103,
        "name": "Hibernation",
        "artistList": [{"id": 3, "name": "IU"}],
        "album": {"id": 13, "title": "Pieces"},
        "rank": {"rankBadge": 0, "newYn": "Y", "soaringYn": "N"}
      }
    ]
  }
}
''';

const _trackListJson = '''
{
  "code": "2000000",
  "data": {
    "list": [
      {"id": 101, "playTime": "03:00"},
      {"id": 102, "playTime": "04:05"},
      {"id": 103, "playTime": "02:50"}
    ]
  }
}
''';

// The chart list, trimmed to two entries.
const _chartMenuJson = '''
{
  "code": "2000000",
  "data": {
    "popularityChart": [
      {"id": 1, "name": "Top 100"},
      {"id": 3550, "name": "Ballad"}
    ]
  }
}
''';

http.Response _json(String body) => http.Response.bytes(
  utf8.encode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Answers the chart list and the two calls a chart load makes; anything
/// else is a 404.
final _client = MockClient((req) async {
  final path = req.url.path;
  if (path.endsWith('/display/v1/browser/chart/1')) {
    return _json(_chartMenuJson);
  }
  if (path.endsWith('/display/v1/browser/chart/3550/track/list')) {
    return _json(_chartJson);
  }
  if (path.endsWith('/meta/v1/track/list')) return _json(_trackListJson);
  return http.Response('{}', 404);
});

/// Pumps frames for a while. Not pumpAndSettle: the loading skeleton pulses
/// forever.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('open a chart link, search it, go back home', (tester) async {
    // Wide two-pane layout, so all three rows fit without scrolling.
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = FloApi(client: _client);
    await tester.pumpWidget(
      FloPlaylistsApp(
        repository: PlaylistRepository(api),
        chartMenu: api,
        incomingLinks: IncomingLinks.none(),
        locale: const Locale('en'),
      ),
    );
    await _settle(tester);

    // Home lists the charts from the API.
    expect(find.text('Charts'), findsOneWidget);
    expect(find.text('Top 100'), findsOneWidget);
    expect(find.text('Ballad'), findsOneWidget);

    // Paste the link and submit.
    expect(find.text('Show tracks'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'https://www.music-flo.com/detail/chart/3550',
    );
    await tester.tap(find.text('Show tracks'));
    await _settle(tester);

    // Playlist page with all three tracks.
    expect(find.text('Ballad chart'), findsWidgets);
    expect(find.text('Borrowing this night'), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Hibernation'), findsOneWidget);

    // Search narrows the list to one track.
    final search = find.widgetWithText(
      TextField,
      'Search title, artist, album',
    );
    expect(search, findsOneWidget);
    await tester.enterText(search, 'iu');
    await _settle(tester);
    expect(find.text('Hibernation'), findsOneWidget);
    expect(find.text('Borrowing this night'), findsNothing);
    expect(find.text('Hello'), findsNothing);

    // Back to home.
    await tester.pageBack();
    await _settle(tester);
    expect(find.text('Show tracks'), findsOneWidget);
  });
}
