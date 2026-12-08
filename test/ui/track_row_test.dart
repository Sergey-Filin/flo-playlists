import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/ui/track_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _track = Track(
  id: 1,
  title: 'T',
  artist: 'PLAVE',
  album: '',
  duration: null,
);

const _noArtist = Track(id: 2, title: 'T', artist: '', album: '');
const _blankArtist = Track(id: 3, title: 'T', artist: '  ', album: '');

Future<String> _rowLabel(
  WidgetTester tester, {
  required Locale locale,
  required Track track,
  bool isChart = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: FloPlaylistsApp.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TrackRow(
            position: 2,
            track: track,
            isChart: isChart,
            columns: TrackColumns.measure(
              context,
              wide: true,
              tracks: [track],
              maxWidth: 800,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return tester.getSemantics(find.byType(TrackRow)).label;
}

void main() {
  group('artist in row semantics', () {
    testWidgets('en: empty or blank artist adds no "by"', (tester) async {
      const en = Locale('en');
      expect(
        await _rowLabel(tester, locale: en, track: _noArtist),
        'Number 3, T',
      );
      expect(
        await _rowLabel(tester, locale: en, track: _blankArtist),
        'Number 3, T',
      );
      expect(
        await _rowLabel(tester, locale: en, track: _track),
        'Number 3, T, by PLAVE',
      );
    });

    testWidgets('ko: empty artist leaves no trailing separator', (
      tester,
    ) async {
      expect(
        await _rowLabel(tester, locale: const Locale('ko'), track: _noArtist),
        '3번, T',
      );
    });
  });

  group('position wording', () {
    testWidgets('en: playlist number vs chart rank', (tester) async {
      const en = Locale('en');
      expect(
        await _rowLabel(tester, locale: en, track: _track),
        startsWith('Number 3, '),
      );
      expect(
        await _rowLabel(tester, locale: en, track: _track, isChart: true),
        startsWith('Rank 3, '),
      );
    });

    testWidgets('ko: playlist 번 vs chart 위', (tester) async {
      const ko = Locale('ko');
      expect(
        await _rowLabel(tester, locale: ko, track: _track),
        '3번, T, PLAVE',
      );
      expect(
        await _rowLabel(tester, locale: ko, track: _track, isChart: true),
        '3위, T, PLAVE',
      );
    });
  });
}
