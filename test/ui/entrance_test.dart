import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _box = Key('box');

Widget _app(Widget child, {bool disableAnimations = false}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
    child: child!,
  ),
  home: Scaffold(body: child),
);

Widget _entrance({
  Key? key,
  Duration delay = Duration.zero,
  bool animate = true,
  bool leaving = false,
  VoidCallback? onGone,
}) => Entrance(
  key: key,
  delay: delay,
  animate: animate,
  leaving: leaving,
  onGone: onGone,
  child: const SizedBox(key: _box, width: 50, height: 20),
);

double _opacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.descendant(
        of: find.byType(Entrance),
        matching: find.byType(FadeTransition),
      ),
    )
    .opacity
    .value;

double _slide(WidgetTester tester) => tester
    .widget<Transform>(
      find.descendant(
        of: find.byType(Entrance),
        matching: find.byType(Transform),
      ),
    )
    .transform
    .getTranslation()
    .y;

void main() {
  testWidgets('fades and slides in after its delay', (tester) async {
    await tester.pumpWidget(
      _app(Center(child: _entrance(delay: Motion.staggerStep))),
    );
    expect(_opacity(tester), 0);
    expect(_slide(tester), 12);

    // Still waiting out the delay.
    await tester.pump(Motion.staggerStep ~/ 2);
    expect(_opacity(tester), 0);

    await tester.pump(Motion.staggerStep + Motion.medium);
    expect(_opacity(tester), 1);
    expect(_slide(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion: shown in place without animating', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Center(child: _entrance(delay: Motion.staggerCap)),
        disableAnimations: true,
      ),
    );
    expect(tester.hasRunningAnimations, isFalse);
    expect(_opacity(tester), 1);
    expect(_slide(tester), 0);
  });

  testWidgets('animate: false shows the child at once', (tester) async {
    await tester.pumpWidget(_app(Center(child: _entrance(animate: false))));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_opacity(tester), 1);
    expect(_slide(tester), 0);
  });

  testWidgets('reduced motion: leaving drops the child at once', (
    tester,
  ) async {
    var gone = 0;
    Widget build({required bool leaving}) => _app(
      Center(
        child: _entrance(leaving: leaving, onGone: () => gone++),
      ),
      disableAnimations: true,
    );
    await tester.pumpWidget(build(leaving: false));
    await tester.pumpWidget(build(leaving: true));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_opacity(tester), 0);
    expect(gone, 1);
  });

  testWidgets('leaving shrinks and fades out, then reports gone', (
    tester,
  ) async {
    var gone = 0;
    Widget build({required bool leaving}) => _app(
      Center(
        child: _entrance(leaving: leaving, onGone: () => gone++),
      ),
    );
    await tester.pumpWidget(build(leaving: false));
    await tester.pump(Motion.medium);
    expect(tester.getSize(find.byType(Entrance)).height, 20);

    await tester.pumpWidget(build(leaving: true));
    await tester.pump(Motion.mediumExit ~/ 2);
    expect(tester.getSize(find.byType(Entrance)).height, lessThan(20));
    expect(gone, 0);

    await tester.pump(Motion.mediumExit);
    expect(tester.getSize(find.byType(Entrance)).height, 0);
    expect(gone, 1);
  });

  testWidgets('keeps the width of its child, so a Wrap fits several on a '
      'line', (tester) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: Wrap(
            children: [for (var i = 0; i < 3; i++) _entrance(key: ValueKey(i))],
          ),
        ),
      ),
    );
    await tester.pump(Motion.medium);

    for (var i = 0; i < 3; i++) {
      expect(tester.getSize(find.byKey(ValueKey(i))), const Size(50, 20));
    }
    final tops = {
      for (var i = 0; i < 3; i++) tester.getTopLeft(find.byKey(ValueKey(i))).dy,
    };
    expect(tops, hasLength(1));
  });
}
