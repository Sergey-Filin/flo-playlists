import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/language_settings.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/main.dart';
import 'package:flo_playlists/ui/common.dart' show keepKoreanWords;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final AppLocalizations _en = lookupAppLocalizations(const Locale('en'));
final AppLocalizations _ko = lookupAppLocalizations(const Locale('ko'));
final AppLocalizations _ru = lookupAppLocalizations(const Locale('ru'));

/// The button found by any of the three tooltips.
Finder _button() => find.byWidgetPredicate(
  (w) =>
      w is Tooltip &&
      {
        _en.languageTooltip,
        _ko.languageTooltip,
        _ru.languageTooltip,
      }.contains(w.message),
);

/// The menu item labeled [label]. Tapped as a whole: the item, not its
/// text, takes the hit.
Finder _item(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(CheckedPopupMenuItem<AppLanguage>),
);

Future<LanguageSettings> _settings(
  MemoryHistoryBackend backend, {
  AppLanguage? session,
}) async {
  final settings = LanguageSettings(backend, sessionLanguage: session);
  await settings.load();
  addTearDown(settings.dispose);
  return settings;
}

Future<HistoryStore> _historyWithEntries() async {
  final store = HistoryStore(MemoryHistoryBackend());
  await store.record(samplePlaylist(link: channelLink, name: 'Winter'));
  await store.record(samplePlaylist(name: 'Ballads'));
  await store.toggleFavorite(store.history.first);
  return store;
}

void main() {
  testWidgets('the menu switches the language and saves it', (tester) async {
    final backend = MemoryHistoryBackend();
    final settings = await _settings(backend);
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    await pumpApp(
      tester,
      repository: FakeRepository(),
      locale: null,
      language: settings,
    );
    expect(find.text(_en.showTracks), findsOneWidget);

    await tester.tap(find.byTooltip(_en.languageTooltip));
    await settle(tester);
    // System label is translated, the languages are in their own script.
    expect(find.text(_en.languageSystem), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('한국어'), findsOneWidget);
    expect(find.text('Русский'), findsOneWidget);
    final checked = tester
        .widgetList<CheckedPopupMenuItem<AppLanguage>>(
          find.byType(CheckedPopupMenuItem<AppLanguage>),
        )
        .where((item) => item.checked)
        .map((item) => item.value);
    expect(checked, [AppLanguage.system]);

    await tester.tap(_item('한국어'));
    await settle(tester);
    expect(find.text(keepKoreanWords(_ko.showTracks)), findsOneWidget);
    expect(find.text(_en.showTracks), findsNothing);
    expect(backend.values[LanguageSettings.key], 'ko');

    // The menu now opens in Korean with Korean checked.
    await tester.tap(find.byTooltip(_ko.languageTooltip));
    await settle(tester);
    expect(find.text(_ko.languageSystem), findsOneWidget);
    final nowChecked = tester
        .widgetList<CheckedPopupMenuItem<AppLanguage>>(
          find.byType(CheckedPopupMenuItem<AppLanguage>),
        )
        .where((item) => item.checked)
        .map((item) => item.value);
    expect(nowChecked, [AppLanguage.ko]);

    await tester.tap(_item(_ko.languageSystem));
    await settle(tester);
    expect(find.text(_en.showTracks), findsOneWidget);
    expect(backend.values[LanguageSettings.key], 'system');
    expect(tester.takeException(), isNull);
  });

  testWidgets('System follows the device locale', (tester) async {
    final settings = await _settings(MemoryHistoryBackend());
    tester.platformDispatcher.localesTestValue = const [Locale('ru', 'RU')];
    await pumpApp(
      tester,
      repository: FakeRepository(),
      locale: null,
      language: settings,
    );
    expect(find.text(_ru.showTracks), findsOneWidget);

    tester.platformDispatcher.localesTestValue = const [Locale('ko', 'KR')];
    await settle(tester);
    expect(find.text(keepKoreanWords(_ko.showTracks)), findsOneWidget);
  });

  testWidgets('a saved language is used on the first frame', (tester) async {
    final settings = await _settings(
      MemoryHistoryBackend({LanguageSettings.key: 'ru'}),
    );
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      FloPlaylistsApp(repository: FakeRepository(), language: settings),
    );
    // One frame, no settling: no English frame first.
    expect(find.text(_ru.showTracks), findsOneWidget);
    expect(find.text(_en.showTracks), findsNothing);
  });

  testWidgets('a ?lang= deep link opens in that language', (tester) async {
    final backend = MemoryHistoryBackend({LanguageSettings.key: 'ru'});
    final settings = await _settings(
      backend,
      session: languageFromUri(
        Uri.parse('https://example.com/detail/chart/3550?lang=ko'),
      ),
    );
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    final repository = FakeRepository();
    await pumpApp(
      tester,
      repository: repository,
      defaultRoute: '/detail/chart/3550?lang=ko',
      locale: null,
      language: settings,
    );
    expect(repository.calls.map((c) => c.link), contains(chartLink));
    expect(find.text(_ko.refreshTooltip), findsNothing);
    expect(find.byTooltip(_ko.refreshTooltip), findsOneWidget);
    // The saved choice is left alone.
    expect(backend.values[LanguageSettings.key], 'ru');
  });

  group('layout', () {
    testWidgets('360 px at text scale 2: no overflow, 48 px target', (
      tester,
    ) async {
      final settings = await _settings(MemoryHistoryBackend());
      for (final code in ['en', 'ko', 'ru']) {
        tester.platformDispatcher.localesTestValue = [Locale(code)];
        await pumpApp(
          tester,
          repository: FakeRepository(),
          chartMenu: FakeChartMenuSource(),
          history: await _historyWithEntries(),
          size: const Size(360, 800),
          textScale: 2,
          locale: null,
          language: settings,
        );
        expect(tester.takeException(), isNull, reason: code);
        final button = _button();
        expect(button, findsOneWidget, reason: code);
        // The 40 px icon button gets padded to a 48 px tap target; the
        // semantics node covers the padded area.
        final rect = tester.getSemantics(button).rect;
        expect(rect.width, greaterThanOrEqualTo(48), reason: code);
        expect(rect.height, greaterThanOrEqualTo(48), reason: code);
        expect(rect.right, lessThanOrEqualTo(360), reason: code);
        expect(rect.left, greaterThanOrEqualTo(0), reason: code);

        await tester.tap(button);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: code);
        expect(find.text('Русский'), findsOneWidget, reason: code);
        await tester.tapAt(const Offset(10, 790));
        await settle(tester);
      }
    });

    testWidgets('two panes at 840 px: button above, nothing covered', (
      tester,
    ) async {
      final settings = await _settings(MemoryHistoryBackend());
      tester.platformDispatcher.localesTestValue = const [Locale('en')];
      await pumpApp(
        tester,
        repository: FakeRepository(),
        history: await _historyWithEntries(),
        size: const Size(840, 900),
        textScale: 2,
        locale: null,
        language: settings,
      );
      expect(tester.takeException(), isNull);
      final button = tester.getRect(_button());
      final favorites = tester.getRect(find.text(_en.favoritesTitle));
      final title = tester.getRect(find.text(_en.appTitle));
      expect(button.bottom, lessThanOrEqualTo(favorites.top));
      expect(button.bottom, lessThanOrEqualTo(title.top));
      expect(button.right, greaterThan(favorites.left));

      await tester.tap(_button());
      await settle(tester);
      await tester.tap(_item('Русский'));
      await settle(tester);
      expect(find.text(_ru.favoritesTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('semantics: a button named by the tooltip', (tester) async {
      final handle = tester.ensureSemantics();
      final settings = await _settings(MemoryHistoryBackend());
      tester.platformDispatcher.localesTestValue = const [Locale('en')];
      await pumpApp(
        tester,
        repository: FakeRepository(),
        locale: null,
        language: settings,
      );
      expect(
        tester.getSemantics(_button()),
        matchesSemantics(
          tooltip: _en.languageTooltip,
          isButton: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
          hasExpandedState: true,
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });
  });

  testWidgets('without settings there is no button', (tester) async {
    await pumpApp(tester, repository: FakeRepository());
    expect(_button(), findsNothing);
  });
}
