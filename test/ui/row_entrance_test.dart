import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/ui/motion.dart';
import 'package:flo_playlists/ui/track_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final List<Track> _tracks = [
  for (var i = 0; i < 40; i++)
    Track(id: i, title: 'Song $i', artist: 'A', album: ''),
];

/// Longest entrance of any row: the capped delay plus the fade itself.
final Duration _entrance = Motion.staggerCap + Motion.medium;

Widget _list(
  List<int> visible, {
  bool disableAnimations = false,
  ScrollController? controller,
  Key? listKey,
}) => MaterialApp(
  localizationsDelegates: FloPlaylistsApp.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
    child: child!,
  ),
  home: Scaffold(
    body: Builder(
      builder: (context) {
        final columns = TrackColumns.measure(
          context,
          wide: false,
          tracks: _tracks,
          maxWidth: 400,
        );
        return ListView.builder(
          key: listKey,
          controller: controller,
          itemCount: visible.length,
          itemBuilder: (_, i) => TrackRow(
            key: ValueKey(visible[i]),
            position: visible[i],
            track: _tracks[visible[i]],
            columns: columns,
          ),
        );
      },
    ),
  ),
);

FadeTransition _fade(WidgetTester tester, int i) => tester.widget(
  find
      .descendant(
        of: find.widgetWithText(TrackRow, 'Song $i'),
        matching: find.byType(FadeTransition),
      )
      .first,
);

double _opacity(WidgetTester tester, int i) => _fade(tester, i).opacity.value;

double _lift(WidgetTester tester, int i) {
  final transform = tester.widget<Transform>(
    find
        .descendant(
          of: find.widgetWithText(TrackRow, 'Song $i'),
          matching: find.byType(Transform),
        )
        .first,
  );
  return transform.transform.getTranslation().y;
}

void _setSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('first screen of rows fades and lifts in, one after another', (
    tester,
  ) async {
    _setSize(tester);
    await tester.pumpWidget(_list([for (var i = 0; i < 40; i++) i]));

    // Just mounted: rows start hidden and 8px low.
    expect(_opacity(tester, 0), 0);
    expect(_lift(tester, 0), 8);

    // Halfway through the first row's fade, later rows still wait.
    await tester.pump(Motion.medium ~/ 2);
    expect(_opacity(tester, 0), greaterThan(0));
    expect(_opacity(tester, 0), greaterThan(_opacity(tester, 5)));
    expect(_opacity(tester, 5), 0);

    await tester.pump(_entrance);
    for (final i in [0, 5, 9]) {
      expect(_opacity(tester, i), 1);
      expect(_lift(tester, i), 0);
    }
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('rows revealed by scrolling appear at once', (tester) async {
    _setSize(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _list([for (var i = 0; i < 40; i++) i], controller: controller),
    );
    await tester.pump(_entrance);
    expect(find.text('Song 39'), findsNothing);

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('Song 39'), findsOneWidget);
    expect(_opacity(tester, 39), 1);
    expect(_lift(tester, 39), 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('rows shown by a search or filter change appear at once', (
    tester,
  ) async {
    _setSize(tester);
    await tester.pumpWidget(_list([0, 1, 2]));
    await tester.pump(_entrance);

    // The filter narrows to rows that were never built, then widens again.
    await tester.pumpWidget(_list([20, 21, 22]));
    expect(_opacity(tester, 20), 1);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(_list([for (var i = 0; i < 10; i++) i]));
    expect(_opacity(tester, 7), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a new list plays the entrance again', (tester) async {
    _setSize(tester);
    await tester.pumpWidget(_list([0, 1], listKey: const ValueKey('a')));
    await tester.pump(_entrance);

    // A fresh scroll view (another playlist) gets its own entrance.
    await tester.pumpWidget(_list([0, 1], listKey: const ValueKey('b')));
    expect(_opacity(tester, 0), 0);
    await tester.pump(_entrance);
    expect(_opacity(tester, 1), 1);
  });

  testWidgets('reduced motion: rows appear in place without animating', (
    tester,
  ) async {
    _setSize(tester);
    await tester.pumpWidget(
      _list([for (var i = 0; i < 40; i++) i], disableAnimations: true),
    );
    expect(tester.hasRunningAnimations, isFalse);
    expect(_opacity(tester, 0), 1);
    expect(_lift(tester, 0), 0);
  });

  testWidgets('fading rows stay visible to screen readers', (tester) async {
    _setSize(tester);
    await tester.pumpWidget(_list([0, 1]));
    expect(_opacity(tester, 1), 0);
    expect(_fade(tester, 1).alwaysIncludeSemantics, isTrue);
    expect(find.bySemanticsLabel(RegExp('Song 1')), findsOneWidget);
    await tester.pump(_entrance);
  });
}
