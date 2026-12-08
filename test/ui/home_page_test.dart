import 'dart:async';

import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  group('Charts section', () {
    testWidgets('shows a spinner, then one chip per chart', (tester) async {
      final pending = Completer<List<ChartMenuItem>>();
      final source = FakeChartMenuSource(handler: () => pending.future);
      await pumpApp(tester, repository: FakeRepository(), chartMenu: source);

      expect(find.text('Charts'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      pending.complete(sampleCharts);
      await settle(tester);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      for (final chart in sampleCharts) {
        expect(find.widgetWithText(ActionChip, chart.name), findsOneWidget);
      }
      expect(source.calls, 1);
    });

    testWidgets('tapping a chart opens /detail/chart/{id}', (tester) async {
      final repo = FakeRepository();
      await pumpApp(tester, repository: repo, chartMenu: FakeChartMenuSource());

      final chip = find.widgetWithText(ActionChip, '해외 팝');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await settle(tester);

      expect(repo.calls.single.link, const FloLink(FloLinkKind.chart, '3559'));
      expect(find.text('Show tracks'), findsNothing);
    });

    testWidgets('failure shows a message and retry loads the list', (
      tester,
    ) async {
      var fail = true;
      final source = FakeChartMenuSource(
        handler: () async {
          if (fail) throw const FloException(FloErrorKind.network);
          return sampleCharts;
        },
      );
      await pumpApp(tester, repository: FakeRepository(), chartMenu: source);

      expect(find.text("Couldn't load the chart list"), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'FLO 차트'), findsNothing);

      fail = false;
      final retry = find.widgetWithText(TextButton, 'Try again');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await settle(tester);

      expect(source.calls, 2);
      expect(find.text("Couldn't load the chart list"), findsNothing);
      expect(find.widgetWithText(ActionChip, 'FLO 차트'), findsOneWidget);
    });

    testWidgets('no source, no section', (tester) async {
      await pumpApp(tester, repository: FakeRepository());
      expect(find.text('Charts'), findsNothing);
      expect(find.text('Show tracks'), findsOneWidget);
    });
  });

  group('Recent and favorites', () {
    Future<HistoryStore> filledStore() async {
      final store = HistoryStore(MemoryHistoryBackend());
      await store.record(samplePlaylist(link: channelLink, name: 'Winter'));
      await store.record(samplePlaylist(name: 'Ballads'));
      return store;
    }

    testWidgets('no store or empty store, no sections', (tester) async {
      await pumpApp(tester, repository: FakeRepository());
      expect(find.text('Recent'), findsNothing);

      await pumpApp(
        tester,
        repository: FakeRepository(),
        history: HistoryStore(MemoryHistoryBackend()),
      );
      expect(find.text('Recent'), findsNothing);
      expect(find.text('Favorites'), findsNothing);
    });

    testWidgets('lists recent links newest first; tap opens one', (
      tester,
    ) async {
      final store = await filledStore();
      final repo = FakeRepository();
      await pumpApp(tester, repository: repo, history: store);

      expect(find.text('Recent'), findsOneWidget);
      final tiles = find.byType(ListTile);
      expect(tiles, findsNWidgets(2));
      expect(
        find.descendant(of: tiles.first, matching: find.text('Ballads')),
        findsOneWidget,
      );

      final winter = find.widgetWithText(ListTile, 'Winter');
      await tester.ensureVisible(winter);
      await tester.tap(winter);
      await settle(tester);
      expect(repo.calls.single.link, channelLink);
    });

    testWidgets('star adds to favorites, star again removes', (tester) async {
      final store = await filledStore();
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final star = find.descendant(
        of: find.widgetWithText(ListTile, 'Ballads'),
        matching: find.byTooltip('Add to favorites'),
      );
      await tester.ensureVisible(star);
      await tester.tap(star);
      await settle(tester);

      expect(store.isFavorite(chartLink), isTrue);
      expect(find.text('Favorites'), findsOneWidget);
      // One row under Favorites, one under Recent.
      expect(find.widgetWithText(ListTile, 'Ballads'), findsNWidgets(2));
      expect(find.byTooltip('Remove from favorites'), findsNWidgets(2));

      final unstar = find.byTooltip('Remove from favorites').first;
      await tester.ensureVisible(unstar);
      await tester.tap(unstar);
      await settle(tester);
      expect(store.favorites, isEmpty);
      expect(find.text('Favorites'), findsNothing);
    });

    testWidgets('remove one entry, then clear the rest', (tester) async {
      final store = await filledStore();
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final remove = find.descendant(
        of: find.widgetWithText(ListTile, 'Winter'),
        matching: find.byTooltip('Remove from recent'),
      );
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await settle(tester);
      expect(find.text('Winter'), findsNothing);
      expect(find.text('Ballads'), findsOneWidget);

      final clear = find.widgetWithText(TextButton, 'Clear history');
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await settle(tester);
      expect(store.history, isEmpty);
      expect(find.text('Recent'), findsNothing);
    });

    testWidgets('a loaded playlist shows up after going back home', (
      tester,
    ) async {
      final store = HistoryStore(MemoryHistoryBackend());
      await pumpApp(
        tester,
        repository: fixtureRepository(history: store),
        history: store,
      );
      expect(find.text('Recent'), findsNothing);

      await tester.tap(find.text('Korean ballad chart'));
      await settle(tester);
      await tester.pageBack();
      await settle(tester);

      expect(find.text('Recent'), findsOneWidget);
      expect(find.widgetWithText(ListTile, '국내 발라드 차트'), findsOneWidget);
    });
  });
}
