import 'dart:async';

import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/hero_tags.dart';
import 'package:flo_playlists/ui/motion.dart';
import 'package:flo_playlists/ui/playlist_view_model.dart';
import 'package:flo_playlists/ui/track_details_sheet.dart';
import 'package:flo_playlists/ui/track_list.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'helpers.dart';

const _detail = '/detail/chart/3550';

Future<void> _openChart(
  WidgetTester tester,
  FakeRepository repo, {
  Size size = const Size(400, 900),
  double textScale = 1,
}) => pumpApp(
  tester,
  repository: repo,
  size: size,
  defaultRoute: _detail,
  textScale: textScale,
);

/// Skeletonizers that currently paint bones.
final Finder _skeleton = find.byWidgetPredicate(
  (w) => w is Skeletonizer && w.enabled,
  description: 'enabled Skeletonizer',
);

Finder _menuItem(String label) =>
    find.widgetWithText(CheckedPopupMenuItem<TrackSort>, label);

/// The big header title. Its text carries word joiners between Hangul
/// syllables (see keepKoreanWords), so it is found by its plain-text
/// semantics label.
Finder _headerTitle(String name) => find.byWidgetPredicate(
  (w) => w is Text && w.semanticsLabel == name,
  description: 'header title "$name"',
);

/// Picks "Open in FLO" or "Copy link" from the app bar's overflow menu,
/// where compact windows keep them.
Future<void> _tapLinkAction(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('More actions'));
  await settle(tester);
  await tester.tap(find.text(label));
}

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  testWidgets('phone layout shows header, tracks and rank changes', (
    tester,
  ) async {
    await _openChart(tester, FakeRepository());

    expect(find.text('국내 발라드 차트'), findsWidgets);
    expect(find.text('FLO chart'), findsOneWidget);
    expect(find.text('Based on plays from 11/30 ~ 12/07'), findsOneWidget);
    expect(find.text('5 tracks · 1 hr 11 min'), findsOneWidget);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(find.text('PLAVE · Caligo Pt.2'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
    expect(find.text('1:02:03'), findsOneWidget);
    expect(find.text('ALBUM'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide layout aligns the column header with the rows', (
    tester,
  ) async {
    await _openChart(tester, FakeRepository(), size: const Size(1400, 900));

    expect(find.text('ALBUM'), findsOneWidget);
    expect(find.text('PLAVE'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('TITLE')).dx,
      tester.getTopLeft(find.text('이 밤을 빌려 말해요')).dx,
    );
    expect(
      tester.getTopLeft(find.text('ALBUM')).dx,
      tester.getTopLeft(find.text('Caligo Pt.2')).dx,
    );
    expect(
      tester.getTopRight(find.byIcon(Icons.schedule_rounded)).dx,
      tester.getTopRight(find.text('3:00')).dx,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('rank indicators and their semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await _openChart(tester, FakeRepository());

    expect(find.byIcon(Icons.arrow_drop_up_rounded), findsOneWidget);
    expect(find.byIcon(Icons.arrow_drop_down_rounded), findsOneWidget);
    expect(find.text('-'), findsWidgets);
    expect(find.text('NEW'), findsOneWidget);
    expect(find.byIcon(Icons.trending_up_rounded), findsOneWidget);
    expect(find.text('12'), findsOneWidget);

    expect(
      find.bySemanticsLabel(
        'Rank 1, up 3 places, 이 밤을 빌려 말해요, by PLAVE, '
        'album Caligo Pt.2, 3 minutes',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Rank 2, down 2 places, Hello')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Rank 3, no change, ')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Rank 4, new entry, Again')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Rank 5, rising fast, Zebra')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('search filters by title, artist and album and keeps ranks', (
    tester,
  ) async {
    await _openChart(tester, FakeRepository());
    final search = find.widgetWithText(
      TextField,
      'Search title, artist, album',
    );

    await tester.enterText(search, '겨울');
    await tester.pump();
    expect(find.text('겨울잠'), findsOneWidget);
    expect(find.text('Hello'), findsNothing);
    // Original chart position stays.
    expect(find.text('3'), findsOneWidget);

    await tester.enterText(search, 'WINTER');
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('겨울잠'), findsNothing);
    expect(find.text('2'), findsWidgets);

    await tester.enterText(search, 'akmu');
    await tester.pump();
    expect(find.text('Zebra'), findsOneWidget);

    await tester.enterText(search, 'zzz');
    await tester.pump();
    expect(find.text('No matches'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    await tester.pump();
    expect(find.text('No matches'), findsNothing);
    expect(find.text('Zebra'), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('search field has a label, not just a hint', (tester) async {
    await _openChart(tester, FakeRepository());
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.labelText, 'Search');
    expect(field.decoration!.hintText, 'Search title, artist, album');
    expect(find.bySemanticsLabel(RegExp('Search')), findsWidgets);
  });

  testWidgets('sort menu and direction toggle', (tester) async {
    await _openChart(tester, FakeRepository(), size: const Size(400, 1400));

    await tester.tap(find.byTooltip('Sort'));
    await settle(tester);
    expect(find.text('Chart order'), findsOneWidget);
    await tester.tap(_menuItem('Title'));
    await settle(tester);

    final order = ['Again', 'Hello', 'Zebra', '겨울잠', '이 밤을 빌려 말해요'];
    for (var i = 1; i < order.length; i++) {
      expect(
        _top(tester, order[i - 1]),
        lessThan(_top(tester, order[i])),
        reason: '${order[i - 1]} before ${order[i]}',
      );
    }

    // The direction tooltip names the action a tap performs.
    expect(find.byTooltip('Sort descending'), findsOneWidget);
    expect(find.byTooltip('Sort ascending'), findsNothing);
    await tester.tap(find.byTooltip('Sort descending'));
    await tester.pump();
    expect(find.byTooltip('Sort ascending'), findsOneWidget);
    expect(find.byTooltip('Sort descending'), findsNothing);
    expect(_top(tester, '이 밤을 빌려 말해요'), lessThan(_top(tester, 'Again')));

    // Duration: unknown durations go last when ascending.
    await tester.tap(find.byTooltip('Sort ascending'));
    await tester.pump();
    await tester.tap(find.byTooltip('Sort'));
    await settle(tester);
    await tester.tap(_menuItem('Duration'));
    await settle(tester);
    expect(_top(tester, '겨울잠'), lessThan(_top(tester, '이 밤을 빌려 말해요')));
    expect(_top(tester, 'Again'), lessThan(_top(tester, 'Zebra')));
  });

  testWidgets('refresh keeps data on screen and shows a SnackBar on failure', (
    tester,
  ) async {
    final repo = FakeRepository();
    await _openChart(tester, repo);

    final pending = Completer<Playlist>();
    repo.handler = (_, _) => pending.future;
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(repo.calls.last.force, isTrue);
    // Still the data, no skeleton while refreshing.
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(_skeleton, findsNothing);

    pending.completeError(const FloException(FloErrorKind.network));
    await settle(tester);

    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(
      find.text(
        "Couldn't refresh: Couldn't reach FLO. Check your connection and "
        'try again.',
      ),
      findsOneWidget,
    );
    expect(find.text("Couldn't load playlist"), findsNothing);
  });

  testWidgets('refresh keeps the scroll position', (tester) async {
    final long = [
      for (var i = 0; i < 60; i++)
        Track(id: i, title: 'Song $i', artist: 'A', album: 'B'),
    ];
    final repo = FakeRepository(
      handler: (link, _) async => samplePlaylist(link: link, tracks: long),
    );
    await _openChart(tester, repo);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await settle(tester);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    final before = scrollable.position.pixels;
    expect(before, greaterThan(1000));

    unawaited(
      tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
    );
    await settle(tester);
    expect(repo.calls.last.force, isTrue);
    expect(scrollable.position.pixels, before);
  });

  testWidgets('successful refresh replaces the data', (tester) async {
    final repo = FakeRepository();
    await _openChart(tester, repo);
    repo.handler = (link, _) async =>
        samplePlaylist(link: link, name: 'Updated chart');
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await settle(tester);
    expect(find.text('Updated chart'), findsWidgets);
  });

  for (final size in const [Size(400, 900), Size(1400, 900)]) {
    testWidgets('refresh button at ${size.width.toInt()} px reloads and is '
        'disabled while it runs', (tester) async {
      final repo = FakeRepository();
      await _openChart(tester, repo, size: size);
      final callsBefore = repo.calls.length;
      final button = find.widgetWithIcon(IconButton, Icons.refresh_rounded);
      expect(find.byTooltip('Refresh'), findsOneWidget);

      final pending = Completer<Playlist>();
      repo.handler = (_, _) => pending.future;
      await tester.tap(button);
      await tester.pump();

      expect(repo.calls.length, callsBefore + 1);
      expect(repo.calls.last.force, isTrue);
      expect(_skeleton, findsNothing);
      final busy = tester.widget<IconButton>(
        find.ancestor(
          of: find.byType(CircularProgressIndicator),
          matching: find.byType(IconButton),
        ),
      );
      expect(busy.onPressed, isNull);

      pending.complete(samplePlaylist(link: repo.calls.last.link, name: 'New'));
      await settle(tester);
      expect(find.text('New'), findsWidgets);
      expect(tester.widget<IconButton>(button).onPressed, isNotNull);
    });
  }

  testWidgets('refresh button failure shows one SnackBar', (tester) async {
    final repo = FakeRepository();
    await _openChart(tester, repo);
    repo.handler = (_, _) async =>
        throw const FloException(FloErrorKind.network);
    await tester.tap(find.widgetWithIcon(IconButton, Icons.refresh_rounded));
    await settle(tester);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(find.textContaining("Couldn't refresh"), findsOneWidget);
  });

  testWidgets('cached playlist shows at once, without a skeleton', (
    tester,
  ) async {
    final repo = FakeRepository(cached: samplePlaylist(name: 'Cached'))
      ..handler = (_, _) => Completer<Playlist>().future;
    await pumpApp(tester, repository: repo, defaultRoute: _detail);
    expect(find.text('Cached'), findsWidgets);
    expect(_skeleton, findsNothing);
  });

  group('error state', () {
    final cases = {
      FloErrorKind.network:
          "Couldn't reach FLO. Check your connection and try again.",
      FloErrorKind.timeout: 'FLO is taking too long to respond.',
      FloErrorKind.notFound:
          "This playlist doesn't exist or is no longer available.",
      FloErrorKind.badResponse: 'FLO returned an unexpected response.',
    };
    for (final MapEntry(key: kind, value: message) in cases.entries) {
      testWidgets(kind.name, (tester) async {
        final repo = FakeRepository(
          handler: (_, _) async => throw FloException(kind),
        );
        await _openChart(tester, repo);
        expect(find.text(message), findsOneWidget);
        expect(_skeleton, findsNothing);
        if (kind == FloErrorKind.notFound) {
          expect(find.text('Playlist not found'), findsOneWidget);
          await tester.tap(find.text('Try another link'));
          await settle(tester);
          expect(find.text('Show tracks'), findsOneWidget);
        } else {
          expect(find.text("Couldn't load playlist"), findsOneWidget);
          repo.handler = (link, _) async => samplePlaylist(link: link);
          await tester.tap(find.text('Try again'));
          await settle(tester);
          expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
        }
      });
    }

    testWidgets('unexpected exception still ends in an error state', (
      tester,
    ) async {
      final repo = FakeRepository(
        handler: (_, _) async => throw StateError('parser bug'),
      );
      await _openChart(tester, repo);
      expect(find.text("Couldn't load playlist"), findsOneWidget);
      expect(_skeleton, findsNothing);
    });
  });

  testWidgets('empty playlist', (tester) async {
    final repo = FakeRepository(
      handler: (link, _) async => samplePlaylist(link: link, tracks: const []),
    );
    await _openChart(tester, repo);
    expect(find.text('No tracks'), findsOneWidget);
    expect(find.text('0 tracks'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('text scale 2.0 at width 320: no overflow, durations on one '
      'line', (tester) async {
    await _openChart(
      tester,
      FakeRepository(),
      size: const Size(320, 1400),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);

    for (final text in ['3:00', '4:05', '1:02:03', '1']) {
      final finder = find.text(text);
      expect(finder, findsOneWidget, reason: text);
      final size = tester.getSize(finder);
      final rect = tester.getRect(finder);
      // FittedBox did not have to shrink it: the column was wide enough.
      expect(rect.width, closeTo(size.width, 0.5), reason: text);
      // One line of 2x text, not a column of single characters.
      final style = tester.widget<Text>(finder).style!;
      expect(size.height, lessThan(style.fontSize! * 2 * 1.6), reason: text);
      expect(size.width, greaterThan(size.height * 0.4), reason: text);
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('app bar title appears when the header title scrolls under '
        'the bar (text scale $scale)', (tester) async {
      final long = [
        for (var i = 0; i < 60; i++)
          Track(id: i, title: 'Song $i', artist: 'A', album: 'B'),
      ];
      final repo = FakeRepository(
        handler: (link, _) async => samplePlaylist(link: link, tracks: long),
      );
      await _openChart(tester, repo, textScale: scale);
      const name = '국내 발라드 차트';
      double opacity() => tester
          .widget<AnimatedOpacity>(
            find.ancestor(
              of: find.text(name).first,
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      // How far the header title bottom is below the pinned bar.
      final distance =
          tester.getBottomLeft(_headerTitle(name)).dy -
          tester.getBottomLeft(find.byType(AppBar)).dy;
      expect(distance, greaterThan(0));
      if (scale == 2.0) {
        // The old fixed 300 px threshold fired too early here.
        expect(distance, greaterThan(300));
      }

      position.jumpTo(distance - 10);
      await tester.pump();
      expect(opacity(), 0);

      position.jumpTo(distance + 1);
      await tester.pump();
      expect(opacity(), 1);

      position.jumpTo(0);
      await tester.pump();
      expect(opacity(), 0);
    });
  }

  for (final handled in [true, false]) {
    testWidgets('open in FLO (handled: $handled)', (tester) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final urls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        urls.add((call.arguments as Map)['url'] as String);
        return handled;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await _openChart(tester, FakeRepository());
      await _tapLinkAction(tester, 'Open in FLO');
      await settle(tester);
      expect(urls, ['https://www.music-flo.com/detail/chart/3550']);
      expect(
        find.text("Couldn't open FLO"),
        handled ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('copy link puts the web URL on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _openChart(tester, FakeRepository());
    await _tapLinkAction(tester, 'Copy link');
    await settle(tester);
    expect(copied, 'https://www.music-flo.com/detail/chart/3550');
    expect(find.text('Link copied'), findsOneWidget);
  });

  testWidgets('skeleton animates and stops with reduced motion', (
    tester,
  ) async {
    final repo = FakeRepository(
      handler: (_, _) => Completer<Playlist>().future,
    );
    await _openChart(tester, repo);
    expect(_skeleton, findsWidgets);
    expect(tester.hasRunningAnimations, isTrue);
    final scheme = Theme.of(tester.element(_skeleton.first)).colorScheme;
    for (final s in tester.widgetList<Skeletonizer>(_skeleton)) {
      expect(s.effect, isA<ShimmerEffect>());
      expect(
        (s.effect! as ShimmerEffect).colors,
        contains(scheme.surfaceContainerHighest),
      );
    }

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    // Still a skeleton, now flat: one still color from the scheme.
    expect(_skeleton, findsWidgets);
    for (final s in tester.widgetList<Skeletonizer>(_skeleton)) {
      expect(s.effect, isA<SolidColorEffect>());
      expect(
        (s.effect! as SolidColorEffect).color,
        scheme.surfaceContainerHighest,
      );
    }
  });

  for (final size in const [Size(400, 900), Size(1400, 900)]) {
    testWidgets('skeleton at ${size.width.toInt()} px is the real layout '
        'with placeholder data', (tester) async {
      final repo = FakeRepository(
        handler: (_, _) => Completer<Playlist>().future,
      );
      await _openChart(tester, repo, size: size);

      // Real track rows, every one a placeholder painted as bones.
      final rows = tester.widgetList<TrackRow>(find.byType(TrackRow));
      expect(rows, isNotEmpty);
      expect(rows.every((r) => r.isPlaceholder), isTrue);
      expect(
        find.descendant(of: _skeleton, matching: find.byType(TrackRow)),
        findsNWidgets(rows.length),
      );
      // Real header and toolbar, under a skeleton too.
      for (final w in [
        find.text('Placeholder playlist name'),
        find.byType(TextField),
      ]) {
        expect(find.descendant(of: _skeleton, matching: w), findsOneWidget);
      }
      // No cover is fetched and no Hero takes part in a flight.
      expect(
        find.byWidgetPredicate((w) => w is Image && w.image is! AssetImage),
        findsNothing,
      );
      expect(find.byType(Hero), findsNothing);
      // Screen readers hear the loading label, not the fake data.
      final handle = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Placeholder playlist name'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('Placeholder track title')),
        findsNothing,
      );
      expect(find.bySemanticsLabel('Loading playlist'), findsOneWidget);
      handle.dispose();
      // The app bar stays live: its actions are not skeletonized.
      expect(
        find.descendant(
          of: _skeleton,
          matching: find.byTooltip(
            size.width < 600 ? 'More actions' : 'Copy link',
          ),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('export menu sits in the app bar once data is shown', (
    tester,
  ) async {
    await _openChart(tester, FakeRepository());
    expect(find.byTooltip('Export'), findsOneWidget);
    await tester.tap(find.byTooltip('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Copy as text'), findsOneWidget);
  });

  testWidgets('no export menu while loading', (tester) async {
    final repo = FakeRepository(
      handler: (_, _) => Completer<Playlist>().future,
    );
    await _openChart(tester, repo);
    expect(find.byTooltip('Export'), findsNothing);
  });

  testWidgets('skeleton cross-fades into the data without moving', (
    tester,
  ) async {
    final pending = Completer<Playlist>();
    await _openChart(tester, FakeRepository(handler: (_, _) => pending.future));
    expect(_skeleton, findsWidgets);

    pending.complete(samplePlaylist());
    await tester.pump();
    await tester.pump(Motion.medium ~/ 2);
    // Both states on screen, the old one out of reach.
    expect(_skeleton, findsWidgets);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    // Fade only: no slide or scale between the switcher and either state.
    final switcher = find.byType(AnimatedSwitcher);
    for (final state in [_skeleton, find.text('이 밤을 빌려 말해요')]) {
      for (final type in [SlideTransition, ScaleTransition]) {
        expect(
          find.ancestor(
            of: state,
            matching: find.descendant(
              of: switcher,
              matching: find.byType(type),
            ),
          ),
          findsNothing,
        );
      }
    }
    final gates = tester.widgetList<IgnorePointer>(
      find.ancestor(
        of: _skeleton,
        matching: find.descendant(
          of: switcher,
          matching: find.byType(IgnorePointer),
        ),
      ),
    );
    expect(gates.any((g) => g.ignoring), isTrue);

    await settle(tester);
    expect(_skeleton, findsNothing);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('error to data after retry also cross-fades', (tester) async {
    final repo = FakeRepository(
      handler: (_, _) async => throw const FloException(FloErrorKind.network),
    );
    await _openChart(tester, repo);
    expect(find.text("Couldn't load playlist"), findsOneWidget);

    repo.handler = (link, _) async => samplePlaylist(link: link);
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text("Couldn't load playlist"), findsNothing);
    expect(find.text('이 밤을 빌려 말해요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('cover Hero tag comes from the playlist link', () {
    expect(playlistCoverHeroTag(chartLink), 'cover:/detail/chart/3550');
    expect(playlistCoverHeroTag(channelLink), 'cover:/detail/channel/51438');
  });

  for (final size in const [Size(400, 900), Size(1400, 900)]) {
    testWidgets('header at ${size.width.toInt()} px: cover Hero, tinted '
        'gradient, colored shadow', (tester) async {
      await _openChart(tester, FakeRepository(), size: size);

      final hero = tester.widget<Hero>(find.byType(Hero));
      expect(hero.tag, playlistCoverHeroTag(chartLink));
      expect(
        find.descendant(of: find.byType(Hero), matching: find.byType(Cover)),
        findsOneWidget,
      );
      expect(
        tester
            .widget<HeroMode>(
              find
                  .ancestor(
                    of: find.byType(Hero),
                    matching: find.byType(HeroMode),
                  )
                  .first,
            )
            .enabled,
        isTrue,
      );

      final decorations = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((d) => d.decoration)
          .whereType<BoxDecoration>();
      expect(
        decorations.where((d) => d.gradient is LinearGradient),
        hasLength(1),
      );
      final scheme = Theme.of(
        tester.element(
          find.descendant(of: find.byType(Hero), matching: find.byType(Cover)),
        ),
      ).colorScheme;
      expect(
        decorations.any(
          (d) =>
              d.boxShadow?.any(
                (s) => s.color.withValues(alpha: 1) == scheme.primary,
              ) ??
              false,
        ),
        isTrue,
      );
    });
  }

  testWidgets('reduced motion turns the cover Hero off', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await _openChart(tester, FakeRepository());
    expect(
      tester
          .widget<HeroMode>(
            find
                .ancestor(
                  of: find.byType(Hero),
                  matching: find.byType(HeroMode),
                )
                .first,
          )
          .enabled,
      isFalse,
    );
  });

  testWidgets('new-only filter shows only NEW entries', (tester) async {
    await _openChart(tester, FakeRepository());
    final toggle = find.byTooltip('New entries only');
    expect(toggle, findsOneWidget);

    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('Again'), findsOneWidget);
    expect(find.text('Hello'), findsNothing);
    expect(find.text('Zebra'), findsNothing);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.fiber_new_rounded),
          )
          .isSelected,
      isTrue,
    );

    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Zebra'), findsOneWidget);
  });

  testWidgets('new-only filter is hidden without NEW entries', (tester) async {
    final repo = FakeRepository(
      handler: (link, _) async => samplePlaylist(
        link: link,
        tracks: [
          for (final t in sampleTracks)
            if (t.rank?.trend != RankTrend.isNew) t,
        ],
      ),
    );
    await _openChart(tester, repo);
    expect(find.text('Hello'), findsOneWidget);
    expect(find.byTooltip('New entries only'), findsNothing);
  });

  testWidgets('new-only filter with a search that hides everything', (
    tester,
  ) async {
    await _openChart(tester, FakeRepository());
    await tester.tap(find.byTooltip('New entries only'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pump();
    expect(find.text('No matches'), findsOneWidget);
    expect(find.text('Nothing matches "Hello".'), findsOneWidget);

    // Clearing brings back every track, not just the NEW ones, and the
    // button says it drops both.
    await tester.tap(find.text('Clear search and filter'));
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Again'), findsOneWidget);
  });

  testWidgets('new-only filter left on after a refresh with no NEW entries', (
    tester,
  ) async {
    final repo = FakeRepository();
    await _openChart(tester, repo);
    await tester.tap(find.byTooltip('New entries only'));
    await tester.pump();

    repo.handler = (link, _) async => samplePlaylist(
      link: link,
      tracks: [
        for (final t in sampleTracks)
          if (t.rank?.trend != RankTrend.isNew) t,
      ],
    );
    await tester.tap(find.byTooltip('Refresh'));
    await settle(tester);
    expect(find.text('No matches'), findsOneWidget);
    // The message names the filter, not an empty query.
    expect(find.text('Nothing matches "".'), findsNothing);
    // A sentence about the filter, not the toggle's tooltip; the toggle
    // stays so the filter can be turned off.
    expect(find.text('No new entries in this list right now.'), findsOneWidget);
    expect(find.text('New entries only'), findsNothing);
    expect(find.byTooltip('New entries only'), findsOneWidget);

    await tester.tap(find.text('Show all tracks'));
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.byTooltip('New entries only'), findsNothing);
  });

  testWidgets('tapping a track opens its details', (tester) async {
    await _openChart(tester, FakeRepository());
    await tester.tap(find.text('Hello'));
    await tester.pumpAndSettle();
    expect(find.text('Track details'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('track context menu opens the details', (tester) async {
    await _openChart(tester, FakeRepository());
    await tester.longPress(find.text('Hello'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.widgetWithText(MenuItemButton, 'Track details'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Track details'), findsOneWidget);
  });

  testWidgets('star in the app bar toggles the favorite', (tester) async {
    final store = HistoryStore(MemoryHistoryBackend());
    await pumpApp(
      tester,
      repository: FakeRepository(),
      defaultRoute: _detail,
      history: store,
    );
    expect(store.isFavorite(chartLink), isFalse);

    await tester.tap(find.byTooltip('Add to favorites'));
    await settle(tester);
    expect(store.isFavorite(chartLink), isTrue);
    expect(store.favorites.single.name, '국내 발라드 차트');
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove from favorites'));
    await settle(tester);
    expect(store.isFavorite(chartLink), isFalse);
    expect(find.byTooltip('Add to favorites'), findsOneWidget);
  });

  testWidgets('no star without a history store', (tester) async {
    await _openChart(tester, FakeRepository());
    expect(find.byTooltip('Add to favorites'), findsNothing);
  });

  testWidgets('meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await _openChart(tester, FakeRepository());
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('wide layout meets accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await _openChart(tester, FakeRepository(), size: const Size(1400, 900));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  group('window size classes', () {
    testWidgets('compact window folds the link actions into a menu', (
      tester,
    ) async {
      await _openChart(tester, FakeRepository(), size: const Size(360, 740));
      expect(find.byTooltip('Open in FLO'), findsNothing);
      expect(find.byTooltip('Copy link'), findsNothing);
      await tester.tap(find.byTooltip('More actions'));
      await settle(tester);
      expect(find.text('Open in FLO'), findsOneWidget);
      expect(find.text('Copy link'), findsOneWidget);
    });

    for (final size in const [Size(600, 960), Size(1440, 900)]) {
      testWidgets('${size.width.toInt()} px window shows the link actions '
          'as buttons', (tester) async {
        await _openChart(tester, FakeRepository(), size: size);
        expect(find.byTooltip('Open in FLO'), findsOneWidget);
        expect(find.byTooltip('Copy link'), findsOneWidget);
        expect(find.byTooltip('More actions'), findsNothing);
      });
    }

    testWidgets('medium window puts the cover beside the title and shows '
        'the album column', (tester) async {
      await _openChart(tester, FakeRepository(), size: const Size(768, 1024));
      final cover = tester.getRect(find.byType(Hero));
      final title = tester.getRect(_headerTitle('국내 발라드 차트'));
      expect(title.left, greaterThan(cover.right));
      expect(find.text('ALBUM'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('phone in landscape still shows tracks on the first screen', (
      tester,
    ) async {
      await _openChart(tester, FakeRepository(), size: const Size(800, 360));
      final row = find.byType(TrackRow).first;
      expect(row, findsOneWidget);
      expect(tester.getRect(row).top, lessThan(360));
      expect(tester.takeException(), isNull);
    });

    for (final size in const [Size(400, 900), Size(1400, 900)]) {
      testWidgets('search toolbar stays pinned while the list scrolls '
          '(${size.width.toInt()} px)', (tester) async {
        final long = [
          for (var i = 0; i < 80; i++)
            Track(id: i, title: 'Song $i', artist: 'A', album: 'B'),
        ];
        await _openChart(
          tester,
          FakeRepository(
            handler: (link, _) async =>
                samplePlaylist(link: link, tracks: long),
          ),
          size: size,
        );
        final scrollable = find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        );
        tester.state<ScrollableState>(scrollable.first).position.jumpTo(2000);
        await tester.pump();
        final field = tester.getRect(find.byType(TextField));
        expect(field.top, greaterThanOrEqualTo(0));
        expect(field.bottom, lessThan(200));
      });
    }

    testWidgets('track details open as a dialog in expanded windows', (
      tester,
    ) async {
      await _openChart(tester, FakeRepository(), size: const Size(1440, 900));
      await tester.tap(find.text('Hello'));
      await tester.pumpAndSettle();
      expect(find.text('Track details'), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        tester.getSize(find.byType(TrackDetailsSheet)).width,
        lessThanOrEqualTo(560),
      );
    });
  });

  testWidgets('skeleton shows the cover remembered in history as the Hero', (
    tester,
  ) async {
    final store = HistoryStore(MemoryHistoryBackend());
    await store.record(samplePlaylist());
    await pumpApp(
      tester,
      repository: FakeRepository(
        handler: (_, _) => Completer<Playlist>().future,
      ),
      history: store,
      defaultRoute: _detail,
    );
    expect(_skeleton, findsWidgets);
    final hero = find.byType(Hero);
    expect(hero, findsOneWidget);
    expect(tester.widget<Hero>(hero).tag, playlistCoverHeroTag(chartLink));
    expect(
      find.descendant(of: hero, matching: find.byType(Cover)),
      findsOneWidget,
    );
    expect(
      tester.widget<Cover>(find.byType(Cover).first).url,
      'https://cdn.example/cover.jpg',
    );
  });
}
