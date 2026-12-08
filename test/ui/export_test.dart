import 'dart:convert';
import 'dart:io';

import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/ui/export.dart';
import 'package:flo_playlists/ui/playlist_view_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'helpers.dart';

final AppLocalizations _en = lookupAppLocalizations(const Locale('en'));

List<PositionedTrack> _positioned(List<Track> tracks) => [
  for (var i = 0; i < tracks.length; i++) PositionedTrack(i, tracks[i]),
];

Future<void> _pumpButton(
  WidgetTester tester, {
  required List<PositionedTrack> tracks,
  ShareCallback? share,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: FloPlaylistsApp.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        appBar: AppBar(
          actions: [
            ExportMenuButton(
              playlist: samplePlaylist(),
              tracks: tracks,
              share: share,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _choose(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Export'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  group('formats', () {
    final playlist = samplePlaylist();
    // Sorted and filtered: positions 3 and 0 keep their chart numbers.
    final tracks = [
      PositionedTrack(3, sampleTracks[3]),
      PositionedTrack(0, sampleTracks[0]),
    ];

    test('plain text', () {
      expect(
        PlaylistExport.plainText(playlist, tracks),
        '국내 발라드 차트\n'
        'https://www.music-flo.com/detail/chart/3550\n'
        '\n'
        '4. BIBI - Again\n'
        '1. PLAVE - 이 밤을 빌려 말해요',
      );
    });

    test('plain text leaves out a blank artist', () {
      final text = PlaylistExport.plainText(
        playlist,
        _positioned(const [
          Track(id: 1, title: 'Solo', artist: ' ', album: ''),
        ]),
      );
      expect(text.split('\n').last, '1. Solo');
    });

    test('markdown table escapes cell syntax', () {
      final md = PlaylistExport.markdown(samplePlaylist(name: 'Top *50*'), [
        ...tracks,
        const PositionedTrack(
          9,
          Track(id: 9, title: 'A|B\nC', artist: '[x](y)', album: 'a_b'),
        ),
      ], _en);
      expect(md.split('\n'), [
        r'## Top \*50\*',
        '',
        'https://www.music-flo.com/detail/chart/3550',
        '',
        '| # | Title | Artist | Album | Duration |',
        '|--:|---|---|---|--:|',
        '| 4 | Again | BIBI |  | 1:02:03 |',
        '| 1 | 이 밤을 빌려 말해요 | PLAVE | Caligo Pt.2 | 3:00 |',
        r'| 10 | A\|B C | \[x\]\(y\) | a\_b |  |',
      ]);
    });

    test('csv has a header, CRLF rows and empty unknown durations', () {
      final csv = PlaylistExport.csv([
        PositionedTrack(4, sampleTracks[4]),
        ...tracks,
      ], _en);
      expect(
        csv,
        '#,Title,Artist,Album,Duration\r\n'
        '5,Zebra,Akmu,Love Lee,\r\n'
        '4,Again,BIBI,,1:02:03\r\n'
        '1,이 밤을 빌려 말해요,PLAVE,Caligo Pt.2,3:00\r\n',
      );
    });

    test('csv quotes commas, quotes and line breaks', () {
      expect(PlaylistExport.csvField('plain'), 'plain');
      expect(PlaylistExport.csvField('a,b'), '"a,b"');
      expect(PlaylistExport.csvField('say "hi"'), '"say ""hi"""');
      expect(PlaylistExport.csvField('line\nbreak'), '"line\nbreak"');
      expect(PlaylistExport.csvField('cr\r\nlf'), '"cr\r\nlf"');
      expect(PlaylistExport.csvField(''), '');

      final csv = PlaylistExport.csv(
        _positioned(const [
          Track(id: 1, title: 'Hi, "you"', artist: 'A\nB', album: 'x'),
        ]),
        _en,
      );
      expect(csv.split('\r\n')[1], '1,"Hi, ""you""","A\nB",x,');
    });

    test('csv defuses spreadsheet formulas', () {
      expect(PlaylistExport.csvField('=SUM(A1)'), "'=SUM(A1)");
      expect(PlaylistExport.csvField('+82'), "'+82");
      expect(PlaylistExport.csvField('-1'), "'-1");
      expect(PlaylistExport.csvField('@me'), "'@me");
      expect(PlaylistExport.csvField('=a,b'), '"\'=a,b"');
      expect(PlaylistExport.csvField('a=b'), 'a=b');
    });

    test('csv bytes are UTF-8 with a BOM', () {
      final bytes = PlaylistExport.csvBytes('겨울잠\r\n');
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)), '겨울잠\r\n');
    });

    test('file name drops characters file systems reject', () {
      expect(PlaylistExport.fileName(playlist), '국내 발라드 차트.csv');
      expect(
        PlaylistExport.fileName(samplePlaylist(name: 'a/b:c*?"<>|d')),
        'a_b_c______d.csv',
      );
      expect(
        PlaylistExport.fileName(samplePlaylist(name: ' .. ')),
        'flo-chart-3550.csv',
      );
      expect(
        PlaylistExport.fileName(samplePlaylist(name: 'x' * 200)),
        '${'x' * 80}.csv',
      );
    });

    test('a long name is cut without splitting an emoji', () {
      // 79 letters, then emoji whose surrogate pairs straddle code unit 80.
      final name = PlaylistExport.fileName(
        samplePlaylist(name: '${'a' * 79}🎵🎶🎵'),
      );
      expect(name, '${'a' * 79}🎵.csv');
      // Every surrogate in the result has its pair: UTF-8 can encode it.
      expect(utf8.decode(utf8.encode(name)), name);
      expect(name.runes.where((r) => r >= 0xD800 && r <= 0xDFFF), isEmpty);

      final emojis = PlaylistExport.fileName(samplePlaylist(name: '🎵' * 100));
      expect(emojis, '${'🎵' * 80}.csv');
    });

    test('the BOM is in the source as an escape, not a hidden character', () {
      final source = File('lib/ui/export.dart').readAsStringSync();
      expect(source.contains('\u{FEFF}'), isFalse);
      expect(source, contains(r"'\uFEFF$csv'"));
    });
  });

  group('ExportMenuButton', () {
    String? copied;

    setUp(() => copied = null);

    void mockClipboard(WidgetTester tester) {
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
    }

    testWidgets('copies text and Markdown of the given tracks', (tester) async {
      mockClipboard(tester);
      await _pumpButton(tester, tracks: [PositionedTrack(1, sampleTracks[1])]);

      await _choose(tester, 'Copy as text');
      expect(copied, endsWith('\n\n2. Ahn Ye Eun - Hello'));
      expect(find.text('Track list copied'), findsOneWidget);

      await _choose(tester, 'Copy as Markdown');
      expect(
        copied,
        endsWith('| 2 | Hello | Ahn Ye Eun | Winter Story | 4:05 |'),
      );
    });

    testWidgets('saves CSV through the share sheet', (tester) async {
      final calls = <ShareParams>[];
      var status = ShareResultStatus.success;
      await _pumpButton(
        tester,
        tracks: _positioned(sampleTracks),
        share: (params) async {
          calls.add(params);
          return ShareResult('', status);
        },
      );

      await _choose(tester, 'Save as CSV');
      final params = calls.single;
      expect(params.fileNameOverrides, ['국내 발라드 차트.csv']);
      expect(params.sharePositionOrigin, isNotNull);
      final file = params.files!.single;
      expect(file.mimeType, 'text/csv');
      final bytes = await file.readAsBytes();
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)), startsWith('#,Title,'));
      expect(find.text('CSV saved'), findsOneWidget);

      // Closing the sheet without picking a target says nothing.
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      status = ShareResultStatus.dismissed;
      await _choose(tester, 'Save as CSV');
      expect(find.text('CSV saved'), findsNothing);
    });

    testWidgets('copies CSV to the clipboard on Linux instead of sharing', (
      tester,
    ) async {
      mockClipboard(tester);
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(ExportMenuButton.canShareFiles, isFalse);

      final calls = <ShareParams>[];
      await _pumpButton(
        tester,
        tracks: [PositionedTrack(1, sampleTracks[1])],
        share: (params) async {
          calls.add(params);
          return const ShareResult('', ShareResultStatus.success);
        },
      );

      await _choose(tester, 'Save as CSV');
      expect(calls, isEmpty);
      // Plain CSV text: the BOM is only for files opened by Excel.
      expect(
        copied,
        '#,Title,Artist,Album,Duration\r\n'
        '2,Hello,Ahn Ye Eun,Winter Story,4:05\r\n',
      );
      expect(find.text('CSV copied to clipboard'), findsOneWidget);
      expect(find.text('CSV saved'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });

    test('files are shared everywhere but Linux', () {
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        expect(
          ExportMenuButton.canShareFiles,
          platform != TargetPlatform.linux,
          reason: platform.name,
        );
      }
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('shares plain text and reports failures', (tester) async {
      final calls = <ShareParams>[];
      await _pumpButton(
        tester,
        tracks: [PositionedTrack(0, sampleTracks[0])],
        share: (params) async {
          calls.add(params);
          if (calls.length > 1) throw PlatformException(code: 'x');
          return const ShareResult('', ShareResultStatus.success);
        },
      );

      await _choose(tester, 'Share');
      expect(calls.single.text, endsWith('1. PLAVE - 이 밤을 빌려 말해요'));
      expect(calls.single.subject, '국내 발라드 차트');

      await _choose(tester, 'Share');
      expect(find.text("Couldn't export"), findsOneWidget);
    });

    testWidgets('is disabled for an empty list', (tester) async {
      await _pumpButton(tester, tracks: const []);
      await tester.tap(find.byTooltip('Export'));
      await tester.pumpAndSettle();
      expect(find.text('Copy as text'), findsNothing);
    });
  });
}
