import 'dart:async';

import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Runs the tap target, label and contrast guidelines on what is on screen.
Future<void> _expectGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

Future<HistoryStore> _filledStore() async {
  final store = HistoryStore(MemoryHistoryBackend());
  await store.record(samplePlaylist(link: channelLink, name: 'Winter'));
  await store.record(samplePlaylist(name: 'Ballads'));
  await store.toggleFavorite(store.history.first);
  return store;
}

FakeRepository _failing(FloErrorKind kind) =>
    FakeRepository(handler: (_, _) async => throw FloException(kind));

void main() {
  const sizes = {'phone': Size(400, 900), 'wide': Size(1400, 900)};
  const brightnesses = [Brightness.light, Brightness.dark];

  for (final MapEntry(key: layout, value: size) in sizes.entries) {
    for (final brightness in brightnesses) {
      final variant = '$layout, ${brightness.name}';

      group(variant, () {
        Future<void> pump(
          WidgetTester tester, {
          required FakeRepository repository,
          String route = '/',
          HistoryStore? history,
          FakeChartMenuSource? chartMenu,
        }) async {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          await pumpApp(
            tester,
            repository: repository,
            size: size,
            defaultRoute: route,
            history: history,
            chartMenu: chartMenu,
          );
        }

        testWidgets('home with charts, history and favorites', (tester) async {
          final handle = tester.ensureSemantics();
          final store = await tester.runAsync(_filledStore);
          await pump(
            tester,
            repository: FakeRepository(),
            history: store,
            chartMenu: FakeChartMenuSource(),
          );
          expect(find.text('Charts'), findsOneWidget);
          expect(find.text('Recent'), findsOneWidget);
          await _expectGuidelines(tester);
          handle.dispose();
        });

        testWidgets('home when the chart list fails', (tester) async {
          final handle = tester.ensureSemantics();
          await pump(
            tester,
            repository: FakeRepository(),
            chartMenu: FakeChartMenuSource(
              handler: () async =>
                  throw const FloException(FloErrorKind.network),
            ),
          );
          expect(find.text('Try again'), findsOneWidget);
          await _expectGuidelines(tester);
          handle.dispose();
        });

        testWidgets('playlist load error', (tester) async {
          final handle = tester.ensureSemantics();
          await pump(
            tester,
            repository: _failing(FloErrorKind.network),
            route: '/detail/chart/3550',
          );
          expect(find.text("Couldn't load playlist"), findsOneWidget);
          await _expectGuidelines(tester);
          handle.dispose();
        });

        testWidgets('playlist not found', (tester) async {
          final handle = tester.ensureSemantics();
          await pump(
            tester,
            repository: _failing(FloErrorKind.notFound),
            route: '/detail/channel/51438',
          );
          expect(find.text('Playlist not found'), findsOneWidget);
          await _expectGuidelines(tester);
          handle.dispose();
        });

        testWidgets('link not supported', (tester) async {
          final handle = tester.ensureSemantics();
          await pump(tester, repository: FakeRepository(), route: '/nope');
          expect(find.text('Link not supported'), findsOneWidget);
          await _expectGuidelines(tester);
          handle.dispose();
        });

        testWidgets('playlist loaded', (tester) async {
          final handle = tester.ensureSemantics();
          await pump(
            tester,
            repository: FakeRepository(),
            route: '/detail/channel/51438',
          );
          expect(find.text(keepKoreanWords('국내 발라드 차트')), findsWidgets);
          await _expectGuidelines(tester);
          handle.dispose();
        });

        testWidgets('playlist loading skeleton', (tester) async {
          final handle = tester.ensureSemantics();
          await pump(
            tester,
            repository: FakeRepository(
              handler: (_, _) => Completer<Playlist>().future,
            ),
            route: '/detail/chart/3550',
          );
          await _expectGuidelines(tester);
          handle.dispose();
        });
      });
    }
  }
}
