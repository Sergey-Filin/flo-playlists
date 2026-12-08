import 'package:flo_playlists/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'ui/helpers.dart';

void main() {
  testWidgets('rejects a non-FLO link with an inline error', (tester) async {
    await pumpApp(tester, repository: FakeRepository());
    await tester.enterText(find.byType(TextField), 'https://example.com/x');
    await tester.tap(find.text('Show tracks'));
    await tester.pump();
    expect(
      find.text("That's not a FLO chart or playlist link"),
      findsOneWidget,
    );
  });

  testWidgets('empty input asks for a link', (tester) async {
    await pumpApp(tester, repository: FakeRepository());
    await tester.tap(find.text('Show tracks'));
    await tester.pump();
    expect(
      find.text('Paste a link to a FLO chart or playlist'),
      findsOneWidget,
    );
  });

  testWidgets('accepts pasted share text and routes to /detail/chart/3550', (
    tester,
  ) async {
    final repo = fixtureRepository();
    await pumpApp(tester, repository: repo);
    await tester.enterText(
      find.byType(TextField),
      'FLO 국내 발라드 차트 https://www.music-flo.com/detail/chart/3550 들어보세요',
    );
    await tester.tap(find.text('Show tracks'));
    await settle(tester);

    expect(find.text('국내 발라드 차트'), findsWidgets);
    expect(find.text('Based on plays from 11/30 ~ 12/07'), findsOneWidget);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Back goes home.
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Show tracks'), findsOneWidget);
  });

  testWidgets('example chip opens the playlist', (tester) async {
    final repo = FakeRepository();
    await pumpApp(tester, repository: repo);
    await tester.tap(find.text('Winter acoustic playlist'));
    await settle(tester);
    expect(repo.calls.single.link, channelLink);
    expect(find.text('Playlist by FLO'), findsOneWidget);
  });

  group('FloPlaylistsApp lifecycle', () {
    testWidgets('disposes incoming links when the app goes away', (
      tester,
    ) async {
      final links = FakeIncomingLinks();
      await pumpApp(tester, repository: FakeRepository(), incomingLinks: links);
      expect(links.controller.isClosed, isFalse);

      await tester.pumpWidget(const SizedBox());
      expect(links.controller.isClosed, isTrue);
    });

    testWidgets('a replaced link source is disposed, the new one is used', (
      tester,
    ) async {
      final repo = FakeRepository();
      final first = FakeIncomingLinks();
      final second = FakeIncomingLinks();
      await pumpApp(tester, repository: repo, incomingLinks: first);

      await tester.pumpWidget(
        FloPlaylistsApp(
          repository: repo,
          incomingLinks: second,
          locale: const Locale('en'),
        ),
      );
      expect(first.controller.isClosed, isTrue);

      second.controller.add('https://www.music-flo.com/detail/chart/3550');
      await settle(tester);
      expect(repo.calls.single.link, chartLink);
    });

    testWidgets('a new repository is used and the location is kept', (
      tester,
    ) async {
      final oldRepo = FakeRepository();
      await pumpApp(
        tester,
        repository: oldRepo,
        defaultRoute: '/detail/channel/51438',
      );
      expect(oldRepo.calls.single.link, channelLink);

      final newRepo = FakeRepository();
      await tester.pumpWidget(
        FloPlaylistsApp(repository: newRepo, locale: const Locale('en')),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      // Same location: the open playlist stays on screen.
      expect(find.text('Playlist by FLO'), findsOneWidget);

      // Navigation keeps working, and new pages load from the new repository.
      await tester.pageBack();
      await settle(tester);
      expect(find.text('Show tracks'), findsOneWidget);
      await tester.tap(find.text('Korean ballad chart'));
      await settle(tester);
      expect(newRepo.calls.last.link, chartLink);
      expect(oldRepo.calls, hasLength(1));
    });
  });
}
