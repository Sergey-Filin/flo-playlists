// Lays the home and playlist screens out with the real Pretendard glyphs.
// flutter_test draws every family with its square test font, so an overflow
// caused by the bundled font's metrics would not show up anywhere else.

import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _faces = [
  'assets/fonts/pretendard/Pretendard-Regular.otf',
  'assets/fonts/pretendard/Pretendard-Medium.otf',
  'assets/fonts/pretendard/Pretendard-Bold.otf',
];

double _width(String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontFamily: 'Pretendard', fontSize: 20),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Pretendard');
    for (final face in _faces) {
      loader.addFont(rootBundle.load(face));
    }
    await loader.load();
  });

  test('the bundled font is the one measuring text', () {
    // The test font gives every glyph the same square advance.
    expect(_width('iiii'), lessThan(_width('ШШШШ') / 2));
    expect(_width('Ж'), isNot(_width('한')));
  });

  for (final locale in const [Locale('ru'), Locale('ko'), Locale('en')]) {
    for (final width in const [320.0, 400.0]) {
      for (final scale in const [1.0, 1.3]) {
        final label = '${locale.languageCode} ${width.toInt()} px x$scale';

        testWidgets('home without overflow, $label', (tester) async {
          final store = HistoryStore(MemoryHistoryBackend());
          await store.record(
            samplePlaylist(name: '국내 발라드 TOP 100 플레이리스트 겨울잠 모음'),
          );
          await store.record(
            samplePlaylist(link: channelLink, name: 'Очень длинное имя'),
          );
          await store.toggleFavorite(store.history.first);
          await pumpApp(
            tester,
            repository: FakeRepository(),
            chartMenu: FakeChartMenuSource(),
            history: store,
            locale: locale,
            size: Size(width, 900),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('chart list error without overflow, $label', (
          tester,
        ) async {
          await pumpApp(
            tester,
            repository: FakeRepository(),
            chartMenu: FakeChartMenuSource(
              handler: () async =>
                  throw const FloException(FloErrorKind.network),
            ),
            locale: locale,
            size: Size(width, 900),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('playlist without overflow, $label', (tester) async {
          await pumpApp(
            tester,
            repository: FakeRepository(),
            defaultRoute: '/detail/chart/3550',
            locale: locale,
            size: Size(width, 900),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
