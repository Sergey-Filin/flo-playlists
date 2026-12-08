import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  group('plurals', () {
    test('Russian track counts', () {
      final ru = lookupAppLocalizations(const Locale('ru'));
      expect(ru.trackCount(1), '1 трек');
      expect(ru.trackCount(2), '2 трека');
      expect(ru.trackCount(5), '5 треков');
      expect(ru.trackCount(11), '11 треков');
      expect(ru.trackCount(21), '21 трек');
      expect(ru.trackCount(24), '24 трека');
    });

    test('Russian spoken durations', () {
      final ru = lookupAppLocalizations(const Locale('ru'));
      expect(
        ru.spokenDuration(const Duration(minutes: 1, seconds: 2)),
        '1 минута 2 секунды',
      );
      expect(
        ru.spokenDuration(const Duration(minutes: 5, seconds: 21)),
        '5 минут 21 секунда',
      );
      expect(
        ru.totalDuration(const Duration(hours: 6, minutes: 39)),
        '6 ч 39 мин',
      );
    });

    test('English and Korean', () {
      final en = lookupAppLocalizations(const Locale('en'));
      expect(en.trackCount(1), '1 track');
      expect(en.trackCount(100), '100 tracks');
      expect(
        en.totalDuration(const Duration(hours: 6, minutes: 39)),
        '6 hr 39 min',
      );
      expect(en.totalDuration(const Duration(minutes: 39)), '39 min');
      expect(en.rankUpSemantics(1), 'up 1 place');

      final ko = lookupAppLocalizations(const Locale('ko'));
      expect(ko.trackCount(1), '1곡');
      expect(ko.trackCount(40), '40곡');
      expect(
        ko.totalDuration(const Duration(hours: 6, minutes: 39)),
        '6시간 39분',
      );
    });
  });

  testWidgets('Korean playlist screen', (tester) async {
    await pumpApp(
      tester,
      repository: FakeRepository(),
      locale: const Locale('ko'),
      defaultRoute: '/detail/chart/3550',
    );
    expect(find.text('FLO 차트'), findsOneWidget);
    // Header text keeps Korean words whole (see keepKoreanWords).
    expect(find.text(keepKoreanWords('11/30 ~ 12/07 재생 기준')), findsOneWidget);
    expect(find.text('5곡 · 1시간 11분'), findsOneWidget);
    // Compact windows keep these two in the overflow menu.
    await tester.tap(find.byTooltip('더보기'));
    await settle(tester);
    expect(find.text('FLO에서 열기'), findsOneWidget);
    expect(find.text('링크 복사'), findsOneWidget);
    // material_ui's own strings are Korean too.
    expect(
      MaterialLocalizations.of(tester.element(find.text('FLO 차트')))
          .backButtonTooltip,
      '뒤로',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Russian playlist screen with a localized date', (tester) async {
    await pumpApp(
      tester,
      repository: FakeRepository(),
      locale: const Locale('ru'),
      defaultRoute: '/detail/channel/51438',
    );
    expect(find.text('Плейлист от FLO'), findsOneWidget);
    // intl puts a narrow no-break space before "г.".
    expect(
      find.textContaining(RegExp(r'^Обновлён 3 дек\. 2026\sг\.$')),
      findsOneWidget,
    );
    expect(find.text('5 треков · 1 ч 11 мин'), findsOneWidget);
    await tester.tap(find.byTooltip('Ещё'));
    await settle(tester);
    expect(find.text('Открыть в FLO'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Russian home screen', (tester) async {
    await pumpApp(
      tester,
      repository: FakeRepository(),
      locale: const Locale('ru'),
    );
    expect(find.text('Плейлисты FLO'), findsOneWidget);
    expect(find.text('Показать треки'), findsOneWidget);
    await tester.tap(find.text('Показать треки'));
    await tester.pump();
    expect(
      find.text('Вставьте ссылку на чарт или плейлист FLO'),
      findsOneWidget,
    );
  });

  test('description falls back per kind', () {
    final en = lookupAppLocalizations(const Locale('en'));
    expect(
      en.descriptionOf(samplePlaylist(link: channelLink)),
      'Updated Dec 3, 2026',
    );
    expect(
      en.descriptionOf(samplePlaylist(description: '  Own text ')),
      'Own text',
    );
    expect(
      en.descriptionOf(const Playlist(link: chartLink, name: 'x', tracks: [])),
      '',
    );
  });
}
