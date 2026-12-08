import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/ui/track_details_sheet.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _track = Track(
  id: 437187234,
  title: '이 밤을 빌려 말해요',
  artist: 'PLAVE',
  album: 'Caligo Pt.2',
  duration: Duration(minutes: 3, seconds: 5),
  rank: RankChange(RankTrend.up, 3),
);

Future<void> _open(
  WidgetTester tester,
  Track track, {
  bool isChart = false,
  int? position,
  Locale locale = const Locale('en'),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: FloPlaylistsApp.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTrackDetails(
              context,
              track,
              isChart: isChart,
              position: position,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void _mock(
  WidgetTester tester,
  MethodChannel channel,
  Future<Object?> Function(MethodCall call) handler,
) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, handler);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

void main() {
  test('track URL is the FLO web track page', () {
    expect(
      floTrackUrl(_track).toString(),
      'https://www.music-flo.com/detail/track/437187234/details',
    );
  });

  testWidgets('shows title, artist, album, duration and chart rank', (
    tester,
  ) async {
    await _open(tester, _track, isChart: true, position: 1);
    expect(find.text('Track details'), findsOneWidget);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(find.text('Rank 1, up 3 places'), findsOneWidget);
    expect(find.text('Artist'), findsOneWidget);
    expect(find.text('PLAVE'), findsOneWidget);
    expect(find.text('Album'), findsOneWidget);
    expect(find.text('Caligo Pt.2'), findsOneWidget);
    expect(find.text('Duration'), findsOneWidget);
    expect(find.text('3:05'), findsOneWidget);
    expect(find.text('Open track in FLO'), findsOneWidget);
    expect(find.text('Copy title'), findsOneWidget);
  });

  testWidgets('playlist row: plain number, empty fields hidden', (
    tester,
  ) async {
    const track = Track(id: 9, title: 'Again', artist: ' ', album: '');
    await _open(tester, track, position: 4);
    expect(find.text('Number 4'), findsOneWidget);
    expect(find.text('Artist'), findsNothing);
    expect(find.text('Album'), findsNothing);
    expect(find.text('Duration'), findsNothing);
  });

  testWidgets('Russian labels', (tester) async {
    await _open(tester, _track, locale: const Locale('ru'));
    expect(find.text('О треке'), findsOneWidget);
    expect(find.text('Исполнитель'), findsOneWidget);
    expect(find.text('Открыть трек во FLO'), findsOneWidget);
  });

  testWidgets('Korean labels', (tester) async {
    await _open(tester, _track, locale: const Locale('ko'));
    expect(find.text('곡 정보'), findsOneWidget);
    expect(find.text('아티스트'), findsOneWidget);
    expect(find.text('FLO에서 곡 열기'), findsOneWidget);
  });

  testWidgets('copy title closes the sheet and shows a snack', (tester) async {
    String? copied;
    _mock(tester, SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    await _open(tester, _track);
    await tester.tap(find.text('Copy title'));
    await tester.pumpAndSettle();
    expect(copied, '이 밤을 빌려 말해요');
    expect(find.text('Track details'), findsNothing);
    expect(find.text('Title copied'), findsOneWidget);
  });

  for (final handled in [true, false]) {
    testWidgets('open in FLO (handled: $handled)', (tester) async {
      final urls = <String>[];
      _mock(tester, const MethodChannel('plugins.flutter.io/url_launcher'), (
        call,
      ) async {
        urls.add((call.arguments as Map)['url'] as String);
        return handled;
      });
      await _open(tester, _track);
      await tester.tap(find.text('Open track in FLO'));
      await tester.pumpAndSettle();
      expect(urls, [
        'https://www.music-flo.com/detail/track/437187234/details',
      ]);
      expect(find.text('Track details'), findsNothing);
      expect(
        find.text("Couldn't open FLO"),
        handled ? findsNothing : findsOneWidget,
      );
    });
  }
}
