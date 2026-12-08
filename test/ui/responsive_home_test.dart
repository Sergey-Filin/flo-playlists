// Screenshot matrix of the home screen, drawn with the bundled Pretendard
// and Material Icons fonts so text and icons have their real metrics.
//
// Skipped in normal runs. Run with:
//   flutter test test/ui/responsive_home_test.dart --tags screenshots \
//     --run-skipped --dart-define=SHOTS_DIR=/some/dir
@Tags(['screenshots'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/main.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _shotsDir = String.fromEnvironment(
  'SHOTS_DIR',
  defaultValue:
      '/private/tmp/claude-501/s/582028219194/scratchpad/'
      'responsive/home/after',
);

const _fonts = {
  'Pretendard': [
    'assets/fonts/pretendard/Pretendard-Regular.otf',
    'assets/fonts/pretendard/Pretendard-Medium.otf',
    'assets/fonts/pretendard/Pretendard-Bold.otf',
  ],
  'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
};

const _charts = [
  ChartMenuItem(id: '1', name: 'FLO 차트'),
  ChartMenuItem(id: '3550', name: '국내 발라드'),
  ChartMenuItem(id: '3559', name: '해외 팝'),
  ChartMenuItem(id: '3551', name: '국내 힙합'),
  ChartMenuItem(id: '3552', name: '국내 댄스/일렉'),
  ChartMenuItem(id: '3553', name: '해외 R&B'),
  ChartMenuItem(id: '3554', name: 'OST/BGM'),
  ChartMenuItem(id: '3555', name: '키즈'),
  ChartMenuItem(id: '3556', name: '국내 인디'),
  ChartMenuItem(id: '3557', name: '트로트'),
  ChartMenuItem(id: '3558', name: '해외 힙합'),
  ChartMenuItem(id: '3560', name: '해외 일렉트로닉'),
  ChartMenuItem(id: '3561', name: 'J-POP'),
  ChartMenuItem(id: '3562', name: '클래식'),
  ChartMenuItem(id: '3563', name: '재즈'),
  ChartMenuItem(id: '3564', name: '뉴에이지'),
  ChartMenuItem(id: '3565', name: '국내 록/메탈'),
  ChartMenuItem(id: '3566', name: '해외 록/메탈'),
  ChartMenuItem(id: '3567', name: 'CCM'),
  ChartMenuItem(id: '3568', name: '종합 차트 (일간)'),
];

enum _State { loaded, loading, error, emptyHistory }

Future<HistoryStore> _store({required bool empty}) async {
  final store = HistoryStore(MemoryHistoryBackend());
  if (empty) return store;
  final entries = [
    (const FloLink(FloLinkKind.channel, '51438'), '겨울잠 들기 전에 듣는 잔잔한 발라드'),
    (
      const FloLink(FloLinkKind.chart, '3559'),
      'Очень длинное название плейлиста про зиму',
    ),
    (
      const FloLink(FloLinkKind.channel, '100'),
      'Late night lo-fi for studying',
    ),
    (const FloLink(FloLinkKind.chart, '3550'), '국내 발라드 차트'),
  ];
  for (final (link, name) in entries) {
    await store.record(samplePlaylist(link: link, name: name));
  }
  await store.toggleFavorite(store.history[0]);
  await store.toggleFavorite(store.history[2]);
  return store;
}

Future<void> _shoot(
  WidgetTester tester, {
  required String name,
  required Size size,
  Locale locale = const Locale('ru'),
  Brightness brightness = Brightness.light,
  double textScale = 1,
  _State state = _State.loaded,
  bool alsoBottom = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final store = await tester.runAsync(
    () => _store(empty: state == _State.emptyHistory),
  );
  final never = Completer<List<ChartMenuItem>>();
  final source = FakeChartMenuSource(
    handler: switch (state) {
      _State.loading => () => never.future,
      _State.error => () async => throw const FloException(
        FloErrorKind.network,
      ),
      _ => () async => _charts,
    },
  );

  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: FloPlaylistsApp(
        repository: FakeRepository(),
        chartMenu: source,
        history: store,
        locale: locale,
      ),
    ),
  );
  await settle(tester);
  await settle(tester);

  final errors = <Object>[];
  for (Object? e = tester.takeException(); e != null;) {
    errors.add(e);
    e = tester.takeException();
  }

  await _save(tester, boundary, name);
  if (alsoBottom) {
    final scrollable = find.byType(Scrollable).first;
    final position = tester.state<ScrollableState>(scrollable).position;
    if (position.maxScrollExtent > 0) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await _save(tester, boundary, '${name}_bottom');
    }
  }
  expect(errors, isEmpty, reason: 'layout errors in $name');
}

Future<void> _save(WidgetTester tester, GlobalKey key, String name) async {
  final render =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await render.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('$_shotsDir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

String _sizeLabel(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

void main() {
  setUpAll(() async {
    for (final MapEntry(key: family, value: faces) in _fonts.entries) {
      final loader = FontLoader(family);
      for (final face in faces) {
        loader.addFont(rootBundle.load(face));
      }
      await loader.load();
    }
  });

  const sizes = [
    Size(320, 568),
    Size(360, 740),
    Size(390, 844),
    Size(412, 915),
    Size(800, 360),
    Size(600, 960),
    Size(768, 1024),
    Size(840, 900),
    Size(1024, 768),
    Size(1280, 800),
    Size(1440, 900),
    Size(1600, 900),
    Size(1920, 1080),
  ];

  group('every size, ru light', () {
    for (final size in sizes) {
      for (final scale in const [1.0, 1.3]) {
        final name = 'size_${_sizeLabel(size)}_ru_light_x$scale';
        testWidgets(name, (tester) async {
          await _shoot(
            tester,
            name: name,
            size: size,
            textScale: scale,
            alsoBottom: scale == 1.0,
          );
        });
      }
    }
  });

  group('locale, theme and scale on 360 and 1440', () {
    for (final size in const [Size(360, 740), Size(1440, 900)]) {
      for (final locale in const [Locale('en'), Locale('ru'), Locale('ko')]) {
        for (final brightness in Brightness.values) {
          final scales = [1.0, 1.3, if (size.width == 360) 2.0];
          for (final scale in scales) {
            final name =
                'combo_${_sizeLabel(size)}_${locale.languageCode}_'
                '${brightness.name}_x$scale';
            testWidgets(name, (tester) async {
              await _shoot(
                tester,
                name: name,
                size: size,
                locale: locale,
                brightness: brightness,
                textScale: scale,
                alsoBottom: true,
              );
            });
          }
        }
      }
    }
  });

  group('states', () {
    for (final size in const [
      Size(360, 740),
      Size(768, 1024),
      Size(1440, 900),
    ]) {
      for (final state in _State.values) {
        for (final (locale, brightness) in const [
          (Locale('ru'), Brightness.light),
          (Locale('en'), Brightness.dark),
        ]) {
          final name =
              'state_${state.name}_${_sizeLabel(size)}_'
              '${locale.languageCode}_${brightness.name}';
          testWidgets(name, (tester) async {
            await _shoot(
              tester,
              name: name,
              size: size,
              locale: locale,
              brightness: brightness,
              state: state,
              alsoBottom: true,
            );
          });
        }
      }
    }
  });
}
