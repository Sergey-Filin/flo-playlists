import 'dart:async';

import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/ui/common.dart' show keepKoreanWords;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('paste: a clipboard error shows a snack', (tester) async {
    failClipboard(tester);
    await pumpApp(tester, repository: FakeRepository());

    await tester.tap(find.byTooltip('Paste'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text("Couldn't read the clipboard"), findsOneWidget);
    expect(find.text('Clipboard is empty'), findsNothing);
  });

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
        expect(
          find.widgetWithText(ActionChip, keepKoreanWords(chart.name)),
          findsOneWidget,
        );
      }
      expect(source.calls, 1);
    });

    testWidgets('tapping a chart opens /detail/chart/{id}', (tester) async {
      final repo = FakeRepository();
      await pumpApp(tester, repository: repo, chartMenu: FakeChartMenuSource());

      final chip = find.widgetWithText(ActionChip, keepKoreanWords('해외 팝'));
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
      expect(
        find.widgetWithText(ActionChip, keepKoreanWords('FLO 차트')),
        findsNothing,
      );

      fail = false;
      final retry = find.widgetWithText(TextButton, 'Try again');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await settle(tester);

      expect(source.calls, 2);
      expect(find.text("Couldn't load the chart list"), findsNothing);
      expect(
        find.widgetWithText(ActionChip, keepKoreanWords('FLO 차트')),
        findsOneWidget,
      );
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
      expect(find.text('Recent'), findsNothing);
      expect(find.text('History cleared'), findsOneWidget);
      // The store keeps the entries until the undo window closes.
      expect(store.history, hasLength(1));

      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(find.text('History cleared'), findsNothing);
      expect(store.history, isEmpty);
      expect(find.text('Recent'), findsNothing);
    });

    testWidgets('undo brings the cleared history back', (tester) async {
      final store = await filledStore();
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final clear = find.widgetWithText(TextButton, 'Clear history');
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await settle(tester);
      expect(find.text('Recent'), findsNothing);

      await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
      await settle(tester);
      expect(find.text('Recent'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Winter'), findsOneWidget);

      // The snack bar timing out later does not clear anything.
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(store.history, hasLength(2));
    });

    testWidgets('a link opened during the undo window survives the clear', (
      tester,
    ) async {
      var now = DateTime(2026, 12);
      final store = HistoryStore(
        MemoryHistoryBackend(),
        clock: () => now = now.add(const Duration(minutes: 1)),
      );
      await store.record(samplePlaylist(link: channelLink, name: 'Winter'));
      await store.record(samplePlaylist(name: 'Ballads'));
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final clear = find.widgetWithText(TextButton, 'Clear history');
      await tester.ensureVisible(clear);
      await tester.tap(clear);
      await settle(tester);
      // Opened again: a new entry for a cleared link, and a new link.
      await store.record(samplePlaylist(link: channelLink, name: 'Winter'));
      await store.record(
        samplePlaylist(
          link: const FloLink(FloLinkKind.chart, '1'),
          name: 'FLO',
        ),
      );
      await settle(tester);
      expect(find.widgetWithText(ListTile, 'Winter'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Ballads'), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(store.history.map((e) => e.name), ['FLO', 'Winter']);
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
      expect(
        find.widgetWithText(ListTile, keepKoreanWords('국내 발라드 차트')),
        findsOneWidget,
      );
    });

    testWidgets('a favorite cover is the hero, its recent twin is not', (
      tester,
    ) async {
      final store = await filledStore();
      await store.toggleFavorite(store.history.first);
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final heroes = tester.widgetList<Hero>(find.byType(Hero)).toList();
      expect(heroes.map((h) => h.tag), [
        'cover:/detail/chart/3550',
        'cover:/detail/chart/3550',
        'cover:/detail/channel/51438',
      ]);
      // The closest HeroMode above a hero decides whether it flies.
      bool enabled(int i) => tester
          .widget<HeroMode>(
            find
                .ancestor(
                  of: find.byWidget(heroes[i]),
                  matching: find.byType(HeroMode),
                )
                .first,
          )
          .enabled;
      expect([enabled(0), enabled(1), enabled(2)], [true, false, true]);
    });

    testWidgets('removed row shrinks out before it goes', (tester) async {
      final store = await filledStore();
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final remove = find.descendant(
        of: find.widgetWithText(ListTile, 'Winter'),
        matching: find.byTooltip('Remove from recent'),
      );
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Winter'), findsOneWidget);
      expect(tester.hasRunningAnimations, isTrue);

      await settle(tester);
      expect(find.text('Winter'), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('star icon pops between outline and filled', (tester) async {
      final store = await filledStore();
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final row = find.widgetWithText(ListTile, 'Ballads');
      final star = find.descendant(
        of: row,
        matching: find.byTooltip('Add to favorites'),
      );
      await tester.ensureVisible(star);
      await tester.tap(star);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final recentRow = find.widgetWithText(ListTile, 'Ballads').last;
      expect(
        find.descendant(
          of: recentRow,
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: recentRow,
          matching: find.byIcon(Icons.star_border_rounded),
        ),
        findsOneWidget,
      );

      await settle(tester);
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Ballads').last,
          matching: find.byIcon(Icons.star_border_rounded),
        ),
        findsNothing,
      );
    });

    testWidgets('reduced motion: rows and stars change at once', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final store = await filledStore();
      await pumpApp(tester, repository: FakeRepository(), history: store);

      final star = find.descendant(
        of: find.widgetWithText(ListTile, 'Ballads'),
        matching: find.byTooltip('Add to favorites'),
      );
      await tester.ensureVisible(star);
      await tester.tap(star);
      await tester.pump();
      await tester.pump();
      expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);
      expect(
        tester
            .widgetList<HeroMode>(find.byType(HeroMode))
            .where((m) => m.enabled && m.child is Hero),
        isEmpty,
      );

      final remove = find.descendant(
        of: find.widgetWithText(ListTile, 'Winter'),
        matching: find.byTooltip('Remove from recent'),
      );
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pump();
      expect(find.text('Winter'), findsNothing);
    });
  });

  group('Entrance', () {
    testWidgets('chart chips fade in on arrival', (tester) async {
      final pending = Completer<List<ChartMenuItem>>();
      await pumpApp(
        tester,
        repository: FakeRepository(),
        chartMenu: FakeChartMenuSource(handler: () => pending.future),
      );
      pending.complete(sampleCharts);
      await tester.pump();
      await tester.pump();

      double opacity(String name) => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.widgetWithText(ActionChip, keepKoreanWords(name)),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      final last = sampleCharts.last.name;
      expect(opacity(last), lessThan(1));
      expect(tester.hasRunningAnimations, isTrue);

      await settle(tester);
      expect(opacity(last), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion: chart chips show at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final pending = Completer<List<ChartMenuItem>>();
      await pumpApp(
        tester,
        repository: FakeRepository(),
        chartMenu: FakeChartMenuSource(handler: () => pending.future),
      );
      pending.complete(sampleCharts);
      await tester.pump();
      await tester.pump();

      for (final chart in sampleCharts) {
        final fade = tester.widget<FadeTransition>(
          find
              .ancestor(
                of: find.widgetWithText(
                  ActionChip,
                  keepKoreanWords(chart.name),
                ),
                matching: find.byType(FadeTransition),
              )
              .first,
        );
        expect(fade.opacity.value, 1);
      }
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Korean semantics', () {
    // keepKoreanWords puts U+2060 between Hangul syllables for line
    // breaking; screen readers must get the plain string.
    List<String> labels(WidgetTester tester) {
      final out = <String>[];
      void walk(SemanticsNode node) {
        out.addAll([node.label, node.value, node.hint, node.tooltip]);
        node.visitChildren((child) {
          walk(child);
          return true;
        });
      }

      for (final view in tester.binding.renderViews) {
        final root = view.owner?.semanticsOwner?.rootSemanticsNode;
        if (root != null) walk(root);
      }
      return out;
    }

    Future<HistoryStore> filledStore() async {
      final store = HistoryStore(MemoryHistoryBackend());
      await store.record(samplePlaylist(link: channelLink, name: '겨울 노래'));
      await store.record(samplePlaylist(name: '발라드'));
      await store.toggleFavorite(store.history.first);
      return store;
    }

    for (final failed in [false, true]) {
      testWidgets('no U+2060 in home labels (ko, charts failed: $failed)', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final store = await filledStore();
        await pumpApp(
          tester,
          repository: FakeRepository(),
          locale: const Locale('ko'),
          history: store,
          chartMenu: FakeChartMenuSource(
            handler: failed
                ? () async => throw const FloException(FloErrorKind.network)
                : null,
          ),
        );

        final all = labels(tester);
        expect(
          all.where((l) => RegExp('[\uAC00-\uD7A3]').hasMatch(l)),
          isNotEmpty,
        );
        expect(all.where((l) => l.contains('\u2060')), isEmpty);
        handle.dispose();
      });
    }
  });

  group('Home chips', () {
    const labels = {
      'en': ['Korean ballad chart', 'FLO chart', 'Winter acoustic playlist'],
      'ko': ['국내 발라드 차트', 'FLO 차트', '겨울 어쿠스틱 플레이리스트'],
      'ru': [
        'Чарт корейских баллад',
        'Чарт FLO',
        'Зимний акустический плейлист',
      ],
    };
    // Chart names come from the FLO API in Korean whatever the app locale.
    const longCharts = [
      ChartMenuItem(id: '3550', name: '국내 발라드 실시간 인기 순위 TOP 100 차트'),
      ChartMenuItem(id: '3559', name: 'Global Top 100 Pop and Dance Weekly'),
    ];
    for (final MapEntry(key: lang, value: names) in labels.entries) {
      testWidgets('example and chart labels wrap inside the chip at 360 px, '
          'text x2 ($lang)', (tester) async {
        await pumpApp(
          tester,
          repository: FakeRepository(),
          // Tall enough that every chip is laid out without scrolling.
          size: const Size(360, 2400),
          locale: Locale(lang),
          textScale: 2,
          chartMenu: FakeChartMenuSource(handler: () async => longCharts),
        );
        expect(tester.takeException(), isNull);

        for (final name in [...names, for (final c in longCharts) c.name]) {
          final chip = find.widgetWithText(ActionChip, keepKoreanWords(name));
          expect(chip, findsOneWidget, reason: name);
          final chipRect = tester.getRect(chip);
          expect(chipRect.left, greaterThanOrEqualTo(0), reason: name);
          expect(chipRect.right, lessThanOrEqualTo(360), reason: name);

          final label = find.descendant(
            of: find.descendant(
              of: chip,
              matching: find.text(keepKoreanWords(name)),
            ),
            matching: find.byType(RichText),
          );
          final paragraph = tester.renderObject<RenderParagraph>(label);
          final labelRect = tester.getRect(label);
          expect(paragraph.didExceedMaxLines, isFalse, reason: name);
          expect(
            labelRect.right,
            lessThanOrEqualTo(chipRect.right),
            reason: name,
          );
          expect(
            labelRect.bottom,
            lessThanOrEqualTo(chipRect.bottom),
            reason: name,
          );
          // Chips fade out text that does not fit. No fade means the whole
          // label is laid out inside the chip.
          expect(paragraph.debugHasOverflowShader, isFalse, reason: name);
          expect(
            paragraph.size.height,
            greaterThanOrEqualTo(
              paragraph.getMaxIntrinsicHeight(paragraph.size.width) - 0.01,
            ),
            reason: name,
          );
        }
      });
    }
  });
}
