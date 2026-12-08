import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(initializeDateFormatting);

  // Built from local wall clock values, so the expectations hold in any
  // time zone; the model stores chart times as UTC.
  final updated = DateTime(2026, 12, 8, 22, 1, 5).toUtc();
  final sameDay = DateTime(2026, 12, 8, 23, 30);
  final nextDay = DateTime(2026, 12, 9, 9);

  Playlist chart({String description = '', String? period, DateTime? at}) =>
      Playlist(
        link: chartLink,
        name: 'chart',
        description: description,
        period: period,
        updatedAt: at,
        tracks: const [],
      );

  final en = lookupAppLocalizations(const Locale('en'));
  final ko = lookupAppLocalizations(const Locale('ko'));
  final ru = lookupAppLocalizations(const Locale('ru'));

  test('chart updated today shows only the time', () {
    final p = chart(at: updated);
    expect(en.chartUpdatedOf(p, now: sameDay), 'Updated 22:01');
    expect(ko.chartUpdatedOf(p, now: sameDay), '22:01 업데이트');
    expect(ru.chartUpdatedOf(p, now: sameDay), 'Обновлено 22:01');
  });

  test('chart updated earlier shows date and time', () {
    final p = chart(at: updated);
    expect(en.chartUpdatedOf(p, now: nextDay), 'Updated Dec 8, 2026 22:01');
    expect(ko.chartUpdatedOf(p, now: nextDay), '2026년 12월 8일 22:01 업데이트');
    // intl puts a narrow no-break space before the Russian year suffix.
    expect(
      ru.chartUpdatedOf(p, now: nextDay),
      'Обновлено 8 дек. 2026\u202fг. 22:01',
    );
  });

  test('no update line without a time or for playlists', () {
    expect(en.chartUpdatedOf(chart(), now: sameDay), isNull);
    final playlist = samplePlaylist(link: channelLink);
    expect(en.chartUpdatedOf(playlist, now: sameDay), isNull);
    expect(en.descriptionOf(playlist, now: sameDay), 'Updated Dec 3, 2026');
  });

  test('chart description joins period or own text with the update', () {
    expect(
      en.descriptionOf(
        chart(period: '11/30 ~ 12/07', at: updated),
        now: sameDay,
      ),
      'Based on plays from 11/30 ~ 12/07\nUpdated 22:01',
    );
    expect(
      en.descriptionOf(
        chart(description: ' Own ', at: updated),
        now: sameDay,
      ),
      'Own\nUpdated 22:01',
    );
    expect(en.descriptionOf(chart(at: updated), now: sameDay), 'Updated 22:01');
    expect(
      en.descriptionOf(chart(period: '11/30 ~ 12/07'), now: sameDay),
      'Based on plays from 11/30 ~ 12/07',
    );
    expect(en.descriptionOf(chart(), now: sameDay), '');
  });
}
