// Golden screenshots of the playlist screen.
//
// The reference images in test/goldens/ are meant to come from the ubuntu CI
// runner, the only place where these tests are compared. Text rendering
// differs between macOS, Windows and Linux, so local runs on other systems
// are expected to mismatch. dart_test.yaml skips the `golden` tag by default.
//
// Run:        flutter test --tags golden --run-skipped
// Regenerate: flutter test --tags golden --run-skipped --update-goldens
// (regenerate on ubuntu, e.g. in CI, then commit the PNG files).
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  for (final (name, size) in [
    ('narrow', const Size(400, 900)),
    ('wide', const Size(1400, 900)),
  ]) {
    testWidgets('playlist screen, $name', (tester) async {
      await pumpApp(
        tester,
        repository: FakeRepository(),
        size: size,
        defaultRoute: '/detail/chart/3550',
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../goldens/playlist_$name.png'),
      );
    });
  }
}
