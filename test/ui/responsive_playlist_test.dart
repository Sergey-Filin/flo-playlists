// Screenshot matrix of the playlist screen with the real Pretendard and
// Material Icons fonts, for reviewing the layout by eye across window sizes,
// locales, themes and text scales. It compares nothing: it writes PNGs, a
// log of layout exceptions and tap target findings, and contact sheets.
//
// Skipped by default (see dart_test.yaml). Run:
//   flutter test test/ui/responsive_playlist_test.dart --tags screenshots \
//     --run-skipped --dart-define=SHOTS_DIR=/abs/path --dart-define=SHOTS_PHASE=after
@Tags(['screenshots'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/ui/track_list.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const _root = String.fromEnvironment(
  'SHOTS_DIR',
  defaultValue: '/tmp/flo_screenshots/playlist',
);
const _phase = String.fromEnvironment('SHOTS_PHASE', defaultValue: 'after');
const _only = String.fromEnvironment('SHOTS_ONLY');

String get _dir => '$_root/$_phase';

const _sizes = [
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
  Size(1920, 1080),
];

enum Shot {
  chartTop,
  chartScrolled,
  channel,
  loading,
  error,
  emptySearch,
  details,
  export,
}

class _Config {
  const _Config(this.size, this.locale, this.dark, this.scale);

  final Size size;
  final String locale;
  final bool dark;
  final double scale;

  String get name =>
      '${size.width.toInt()}x${size.height.toInt()}'
      '_${locale}_${dark ? 'dark' : 'light'}_x$scale';
}

List<_Config> _configs() {
  final seen = <String>{};
  final out = <_Config>[];
  void add(_Config c) {
    if (seen.add(c.name)) out.add(c);
  }

  for (final size in _sizes) {
    add(_Config(size, 'ru', false, 1));
  }
  for (final width in const [360.0, 1440.0]) {
    final size = _sizes.firstWhere((s) => s.width == width);
    for (final locale in const ['en', 'ru', 'ko']) {
      for (final dark in const [false, true]) {
        for (final scale
            in width == 360 ? const [1.0, 1.3, 2.0] : const [1.0]) {
          add(_Config(size, locale, dark, scale));
        }
      }
    }
  }
  return out;
}

const _titles = [
  '이 밤을 빌려 말해요',
  'Hello',
  '겨울잠',
  '사랑은 늘 도망가 (Feat. 아주 긴 피처링 아티스트 이름)',
  'Supernatural',
  '그대만 있다면 (여름날 우리 X 너드커넥션 Ver.)',
  'Magnetic',
  '나는 반딧불',
  'Love wins all',
  '첫 만남은 계획대로 되지 않아',
];
const _artists = [
  'PLAVE',
  'Ahn Ye Eun',
  'IU',
  '임영웅',
  'NewJeans',
  '너드커넥션 (Nerd Connection)',
  'ILLIT',
  '황가람',
  'IU',
  'TWS (투어스)',
];
const _albums = [
  'Caligo Pt.2',
  'Winter Story',
  'Pieces',
  'IM HERO',
  "NewJeans 'Supernatural'",
  '여름날 우리 OST',
  'SUPER REAL ME',
  '나는 반딧불',
  'The Winning',
  "TWS 1st Mini Album 'Sparkling Blue'",
];

List<Track> _tracks(int count) => [
  for (var i = 0; i < count; i++)
    Track(
      id: i + 1,
      title: _titles[i % _titles.length],
      artist: _artists[(i * 3) % _artists.length],
      album: i % 11 == 5 ? '' : _albums[(i * 7) % _albums.length],
      duration: i % 17 == 9
          ? null
          : Duration(minutes: 2 + i % 3, seconds: (i * 13) % 60),
      rank: switch (i % 6) {
        0 => RankChange(RankTrend.up, 1 + i % 12),
        1 => RankChange(RankTrend.down, 1 + i % 9),
        2 => const RankChange(RankTrend.same),
        3 => const RankChange(RankTrend.isNew),
        4 => RankChange(RankTrend.rising, i % 4 == 0 ? 0 : 23),
        _ => const RankChange(RankTrend.same),
      },
    ),
];

final Playlist _chart = samplePlaylist(
  name: '국내 발라드 TOP 100 차트',
  tracks: _tracks(100),
);
final Playlist _channel = samplePlaylist(
  link: channelLink,
  name: '겨울밤 어쿠스틱: 따뜻한 차 한 잔과 함께 듣는 노래',
  description:
      '창밖에 눈이 내리는 밤, 담요를 덮고 듣기 좋은 어쿠스틱 발라드를 모았습니다. '
      'Soft acoustic songs for a snowy night.',
  tracks: _tracks(24)
      .map(
        (t) => Track(
          id: t.id,
          title: t.title,
          artist: t.artist,
          album: t.album,
          duration: t.duration,
        ),
      )
      .toList(),
);

final _log = StringBuffer();
var _shots = 0;

Future<void> _capture(WidgetTester tester, String file) async {
  await tester.runAsync(() async {
    final image = await captureImage(tester.element(find.byType(MaterialApp)));
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File(file)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void _drainExceptions(WidgetTester tester, String label) {
  Object? e;
  while ((e = tester.takeException()) != null) {
    final text = e.toString().split('\n').take(3).join(' | ');
    _log.writeln('EXCEPTION $label: $text');
  }
}

Future<void> _scrollTrackList(WidgetTester tester, double by) async {
  final scrollables = find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.byType(Scrollable),
  );
  final state = tester.state<ScrollableState>(scrollables.first);
  final position = state.position;
  position.jumpTo(math.min(position.maxScrollExtent, position.pixels + by));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Scrolls the track list until [finder] is built, then fully on screen.
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
    await _scrollTrackList(tester, 200);
  }
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _run(WidgetTester tester, _Config c, Shot shot) async {
  _shots++;
  final l10n = lookupAppLocalizations(Locale(c.locale));
  tester.platformDispatcher.platformBrightnessTestValue = c.dark
      ? Brightness.dark
      : Brightness.light;
  final semantics = tester.ensureSemantics();

  final repository = FakeRepository(
    handler: switch (shot) {
      Shot.loading => (_, _) => Completer<Playlist>().future,
      Shot.error => (_, _) async => throw const FloException(
        FloErrorKind.network,
      ),
      Shot.channel => (_, _) async => _channel,
      _ => (_, _) async => _chart,
    },
  );
  await pumpApp(
    tester,
    repository: repository,
    size: c.size,
    locale: Locale(c.locale),
    textScale: c.scale,
    // The real app always has a history store, which adds the star button.
    history: HistoryStore(MemoryHistoryBackend()),
    defaultRoute: shot == Shot.channel
        ? channelLink.appPath
        : chartLink.appPath,
  );
  final label = '${shot.name} ${c.name}';
  _drainExceptions(tester, '$label (load)');

  switch (shot) {
    case Shot.chartScrolled:
      await _scrollTrackList(tester, 1500);
    case Shot.emptySearch:
      final field = find.byType(TextField);
      await _reveal(tester, field);
      await tester.enterText(field, 'zzzz');
      await settle(tester);
      // Hide the keyboard focus ring noise: the result is what matters.
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(tester);
    case Shot.details:
      await _reveal(tester, find.byType(TrackRow));
      final row = find.byType(TrackRow).first;
      await tester.tap(row, warnIfMissed: false);
      await settle(tester);
    case Shot.export:
      var button = find.byTooltip(l10n.exportTooltip);
      if (button.evaluate().isEmpty) {
        // Folded into an overflow menu on narrow windows.
        await tester.tap(find.byTooltip(l10n.moreActions));
        await settle(tester);
        button = find.text(l10n.exportTooltip);
      }
      await tester.tap(button.first);
      await settle(tester);
    case Shot.chartTop:
    case Shot.channel:
    case Shot.loading:
    case Shot.error:
      break;
  }
  _drainExceptions(tester, label);

  if (shot == Shot.chartTop || shot == Shot.error || shot == Shot.loading) {
    final tap = await androidTapTargetGuideline.evaluate(tester);
    if (!tap.passed) {
      _log.writeln(
        'TAP $label: ${tap.reason?.split('\n').take(6).join(' | ')}',
      );
    }
  }
  if (shot == Shot.chartTop) {
    final contrast = await textContrastGuideline.evaluate(tester);
    if (!contrast.passed) {
      _log.writeln(
        'CONTRAST $label: ${contrast.reason?.split('\n').take(6).join(' | ')}',
      );
    }
  }

  await _capture(tester, '$_dir/${shot.name}/${c.name}.png');
  semantics.dispose();
}

/// Draws [files] side by side (wrapping) with their names, scaled to [height].
Future<void> _sheet(
  String out,
  List<String> files, {
  double height = 640,
}) async {
  final images = <(String, ui.Image)>[];
  for (final f in files) {
    final file = File(f);
    if (!file.existsSync()) continue;
    final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
    images.add((f.split('/').last, (await codec.getNextFrame()).image));
  }
  if (images.isEmpty) return;
  const gap = 16.0;
  const labelH = 28.0;
  const maxW = 3200.0;
  final rects = <Rect>[];
  var x = gap;
  var y = gap;
  var rowH = 0.0;
  var width = 0.0;
  for (final (_, img) in images) {
    final h = math.min(height, img.height.toDouble());
    final w = img.width * h / img.height;
    if (x + w + gap > maxW && x > gap) {
      x = gap;
      y += rowH + labelH + gap;
      rowH = 0;
    }
    rects.add(Rect.fromLTWH(x, y + labelH, w, h));
    x += w + gap;
    rowH = math.max(rowH, h);
    width = math.max(width, x);
  }
  final total = Size(width, y + rowH + labelH + gap);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Offset.zero & total, Paint()..color = const Color(0xFF808080));
  for (var i = 0; i < images.length; i++) {
    final (name, img) = images[i];
    final r = rects[i];
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      r,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final pb =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(fontFamily: 'Pretendard', fontSize: 20),
          )
          ..pushStyle(ui.TextStyle(color: const Color(0xFF000000)))
          ..addText(name.replaceAll('.png', ''));
    final p = pb.build()..layout(ui.ParagraphConstraints(width: r.width + 200));
    canvas.drawParagraph(p, Offset(r.left, r.top - labelH + 2));
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(total.width.ceil(), total.height.ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(out)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  setUpAll(() async {
    final pretendard = FontLoader('Pretendard');
    for (final face in const ['Regular', 'Medium', 'Bold']) {
      pretendard.addFont(
        rootBundle.load('assets/fonts/pretendard/Pretendard-$face.otf'),
      );
    }
    await pretendard.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  tearDownAll(() {
    // A run that only builds the contact sheets keeps the shots' log.
    if (_shots == 0) return;
    File('$_dir/log.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync(_log.toString());
  });

  final configs = _configs();
  for (final shot in Shot.values) {
    if (_only.isNotEmpty && !_only.split(',').contains(shot.name)) continue;
    for (final c in configs) {
      testWidgets('${shot.name} ${c.name}', (tester) => _run(tester, c, shot));
    }
  }

  testWidgets('contact sheets', (tester) async {
    await tester.runAsync(() async {
      for (final shot in Shot.values) {
        final dir = '$_dir/${shot.name}';
        String f(_Config c) => '$dir/${c.name}.png';
        final ruLight = [
          for (final c in configs)
            if (c.locale == 'ru' && !c.dark && c.scale == 1.0) f(c),
        ];
        await _sheet(
          '$_dir/_sheets/${shot.name}_sizes_a.png',
          ruLight.take(5).toList(),
        );
        await _sheet(
          '$_dir/_sheets/${shot.name}_sizes_b.png',
          ruLight.skip(5).take(3).toList(),
        );
        await _sheet(
          '$_dir/_sheets/${shot.name}_sizes_c.png',
          ruLight.skip(8).toList(),
          height: 560,
        );
        await _sheet('$_dir/_sheets/${shot.name}_360_combos.png', [
          for (final c in configs)
            if (c.size.width == 360 && c.locale != 'ru' ||
                (c.size.width == 360 && (c.dark || c.scale != 1.0)))
              f(c),
        ]);
        await _sheet('$_dir/_sheets/${shot.name}_1440_combos.png', [
          for (final c in configs)
            if (c.size.width == 1440 && (c.locale != 'ru' || c.dark)) f(c),
        ], height: 500);
      }
    });
  });
}
