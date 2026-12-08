import 'package:flo_playlists/data/flo_link.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('deep link /detail/chart/3550 opens the chart', (tester) async {
    final repo = FakeRepository();
    await pumpApp(tester, repository: repo, defaultRoute: '/detail/chart/3550');
    expect(repo.calls.single.link, chartLink);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);

    // Nested under home, so back leads home.
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Show tracks'), findsOneWidget);
  });

  for (final path in [
    '/Detail/chart/3550',
    '/DETAIL/CHART/3550',
    '/detail/Chart/3550/',
    '/detail/chart/03550',
  ]) {
    testWidgets('deep link $path opens the same chart', (tester) async {
      final repo = FakeRepository();
      await pumpApp(tester, repository: repo, defaultRoute: path);
      expect(find.text('Link not supported'), findsNothing);
      expect(repo.calls.single.link, chartLink);
      expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    });
  }

  for (final path in ['/detail/album/1', '/detail/chart/abc', '/nowhere']) {
    testWidgets('invalid route $path shows a friendly page', (tester) async {
      final repo = FakeRepository();
      await pumpApp(tester, repository: repo, defaultRoute: path);
      expect(find.text('Link not supported'), findsOneWidget);
      expect(repo.calls, isEmpty);
      await tester.tap(find.text('Go to home'));
      await settle(tester);
      expect(find.text('Show tracks'), findsOneWidget);
    });
  }

  testWidgets('initial shared text opens its playlist', (tester) async {
    final repo = FakeRepository();
    final links = FakeIncomingLinks(
      initial:
          '[FLO] 겨울날 포근한 어쿠스틱 Top 40\n'
          'https://www.music-flo.com/detail/channel/51438?shareId=x',
    );
    addTearDown(links.dispose);
    await pumpApp(tester, repository: repo, incomingLinks: links);
    expect(repo.calls.single.link, channelLink);
    expect(find.text('Playlist by FLO'), findsOneWidget);
  });

  testWidgets('shared text while running: link navigates, other text '
      'shows a SnackBar', (tester) async {
    final repo = FakeRepository();
    final links = FakeIncomingLinks();
    addTearDown(links.dispose);
    await pumpApp(tester, repository: repo, incomingLinks: links);

    links.controller.add('just some words');
    await settle(tester);
    expect(
      find.text('The shared text has no FLO chart or playlist link'),
      findsOneWidget,
    );
    expect(repo.calls, isEmpty);

    links.controller.add('listen: music-flo.com/detail/chart/3550!');
    await settle(tester);
    expect(repo.calls.single.link, const FloLink(FloLinkKind.chart, '3550'));
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
  });
}
