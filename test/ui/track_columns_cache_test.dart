import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/ui/track_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _tracks = [
  Track(
    id: 1,
    title: 'A',
    artist: 'X',
    album: '',
    duration: Duration(minutes: 3),
  ),
  Track(id: 2, title: 'B', artist: 'Y', album: ''),
];

/// Pumps a widget that measures through [cache] and returns the result.
Future<TrackColumns> _measure(
  WidgetTester tester,
  TrackColumnsCache cache, {
  List<Track> tracks = _tracks,
  double maxWidth = 800,
  bool wide = true,
  double textScale = 1,
  Locale locale = const Locale('en'),
}) async {
  late TrackColumns columns;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: FloPlaylistsApp.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: textScale,
        maxScaleFactor: textScale,
        child: Builder(
          builder: (context) {
            columns = cache.measure(
              context,
              wide: wide,
              tracks: tracks,
              maxWidth: maxWidth,
            );
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  await tester.pump();
  return columns;
}

void main() {
  group('TrackColumnsCache', () {
    testWidgets('same inputs reuse the result without measuring', (
      tester,
    ) async {
      final cache = TrackColumnsCache();
      final first = await _measure(tester, cache);
      final count = TrackColumns.debugMeasureCount;
      final again = await _measure(tester, cache);
      expect(again, same(first));
      expect(TrackColumns.debugMeasureCount, count);
    });

    testWidgets('a change in any input measures again', (tester) async {
      final cache = TrackColumnsCache();
      var last = await _measure(tester, cache);

      Future<void> expectRemeasured(
        Future<TrackColumns> Function() next,
      ) async {
        final count = TrackColumns.debugMeasureCount;
        final columns = await next();
        expect(columns, isNot(same(last)));
        expect(TrackColumns.debugMeasureCount, count + 1);
        last = columns;
      }

      // An equal but new list counts as new data (a refresh).
      await expectRemeasured(
        () => _measure(tester, cache, tracks: [..._tracks]),
      );
      await expectRemeasured(() => _measure(tester, cache, maxWidth: 500));
      await expectRemeasured(
        () => _measure(tester, cache, maxWidth: 500, wide: false),
      );
      await expectRemeasured(
        () => _measure(tester, cache, maxWidth: 500, wide: false, textScale: 2),
      );
      await expectRemeasured(
        () => _measure(
          tester,
          cache,
          maxWidth: 500,
          wide: false,
          textScale: 2,
          locale: const Locale('ko'),
        ),
      );
    });

    testWidgets('larger text gives wider columns through the cache', (
      tester,
    ) async {
      final cache = TrackColumnsCache();
      final normal = await _measure(tester, cache);
      final large = await _measure(tester, cache, textScale: 2);
      expect(large.durationWidth, greaterThan(normal.durationWidth));
    });
  });

  group('playlist page', () {
    testWidgets('typing in search and scrolling do not measure the tracks '
        'again', (tester) async {
      final long = [
        for (var i = 0; i < 60; i++)
          Track(id: i, title: 'Song $i', artist: 'A', album: 'B'),
      ];
      await pumpApp(
        tester,
        repository: FakeRepository(
          handler: (link, _) async => samplePlaylist(link: link, tracks: long),
        ),
        size: const Size(400, 900),
        defaultRoute: '/detail/chart/3550',
      );
      final count = TrackColumns.debugMeasureCount;

      final search = find.byType(TextField);
      await tester.enterText(search, 'Song 1');
      await tester.pump();
      await tester.enterText(search, 'Song 12');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(TrackRow),
          matching: find.text('Song 12'),
        ),
        findsOneWidget,
      );
      await tester.enterText(search, '');
      await tester.pump();

      // Scrolling far enough to toggle the app bar title rebuilds the page.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(2000);
      await tester.pump();

      expect(TrackColumns.debugMeasureCount, count);
      expect(tester.takeException(), isNull);
    });
  });
}
