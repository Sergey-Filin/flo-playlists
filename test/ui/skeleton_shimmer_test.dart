import 'package:flo_playlists/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({bool disableAnimations = false, bool scope = true}) {
  const boxes = Column(
    children: [
      SkeletonBox(width: 120, height: 16),
      SizedBox(height: 8),
      SkeletonBox(width: 80, height: 12),
    ],
  );
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(disableAnimations: disableAnimations),
      child: child!,
    ),
    home: Scaffold(body: scope ? const SkeletonScope(child: boxes) : boxes),
  );
}

void main() {
  testWidgets('all boxes shimmer from one shared animation', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(milliseconds: 100));

    final masks = find.descendant(
      of: find.byType(SkeletonBox),
      matching: find.byType(ShaderMask),
    );
    expect(masks, findsNWidgets(2));
    final animations = tester
        .widgetList<AnimatedBuilder>(
          find.descendant(
            of: find.byType(SkeletonBox),
            matching: find.byType(AnimatedBuilder),
          ),
        )
        .map((b) => b.listenable)
        .toSet();
    expect(animations, hasLength(1));
    expect(tester.hasRunningAnimations, isTrue);

    // The sweep keeps going past one period without throwing.
    await tester.pump(SkeletonScope.period);
    await tester.pump(SkeletonScope.period);
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isTrue);

    // Removing the scope stops the controller: nothing left ticking.
    await tester.pumpWidget(const SizedBox());
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion leaves flat, still boxes', (tester) async {
    await tester.pumpWidget(_app(disableAnimations: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(
      find.descendant(
        of: find.byType(SkeletonBox),
        matching: find.byType(ShaderMask),
      ),
      findsNothing,
    );
  });

  testWidgets('shimmer stops when reduced motion turns on', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(_app(disableAnimations: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(ShaderMask), findsNothing);
  });

  testWidgets('boxes outside a scope stay still', (tester) async {
    await tester.pumpWidget(_app(scope: false));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.byType(SkeletonBox), findsNWidgets(2));
  });
}
