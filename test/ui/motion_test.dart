import 'package:flo_playlists/ui/motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Pumps a probe, under [data] when given, and returns what [reduceMotion] reads.
Future<bool> _read(WidgetTester tester, {MediaQueryData? data}) async {
  late bool result;
  final Widget probe = Builder(
    builder: (context) {
      result = reduceMotion(context);
      return const SizedBox.shrink();
    },
  );
  // Without data, the test View's own MediaQuery (from the platform) is used.
  await tester.pumpWidget(
    data == null ? probe : MediaQuery(data: data, child: probe),
  );
  return result;
}

void main() {
  group('reduceMotion', () {
    testWidgets('false by default', (tester) async {
      expect(await _read(tester, data: const MediaQueryData()), isFalse);
    });

    testWidgets('true for Android "Remove animations"', (tester) async {
      expect(
        await _read(
          tester,
          data: const MediaQueryData(disableAnimations: true),
        ),
        isTrue,
      );
    });

    testWidgets('true for iOS "Reduce Motion"', (tester) async {
      expect(
        await _read(tester, data: const MediaQueryData(reduceMotion: true)),
        isTrue,
      );
    });

    testWidgets('follows the real platform flags', (tester) async {
      final features = tester.platformDispatcher;
      features.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        reduceMotion: true,
      );
      addTearDown(features.clearAccessibilityFeaturesTestValue);
      expect(await _read(tester), isTrue);
    });
  });

  group('Motion tokens', () {
    test('durations grow short < medium < long, around 150/250/400 ms', () {
      expect(Motion.short, const Duration(milliseconds: 150));
      expect(Motion.medium, const Duration(milliseconds: 250));
      expect(Motion.long, const Duration(milliseconds: 400));
    });

    test('every exit is faster than its enter', () {
      expect(Motion.shortExit, lessThan(Motion.short));
      expect(Motion.mediumExit, lessThan(Motion.medium));
      expect(Motion.longExit, lessThan(Motion.long));
      expect(Motion.shortExit, greaterThan(Duration.zero));
    });

    test('curves are the M3 easing tokens', () {
      expect(Motion.enter, Easing.emphasizedDecelerate);
      expect(Motion.exit, Easing.emphasizedAccelerate);
      expect(Motion.standard, Easing.standard);
    });

    test('stagger grows by one step and stops at the cap', () {
      expect(Motion.staggerDelay(0), Duration.zero);
      expect(Motion.staggerDelay(-3), Duration.zero);
      expect(Motion.staggerDelay(1), Motion.staggerStep);
      expect(Motion.staggerDelay(2), Motion.staggerStep * 2);
      expect(Motion.staggerDelay(1000), Motion.staggerCap);
      expect(Motion.staggerCap, greaterThan(Motion.staggerStep));
      expect(Motion.staggerCap, lessThanOrEqualTo(Motion.long));
    });
  });
}
