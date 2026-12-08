import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/language_settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Backend whose every call throws, as a broken platform channel would.
class _BrokenBackend implements HistoryBackend {
  @override
  Future<String?> read(String key) async => throw StateError('read');

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('write');
}

void main() {
  group('languageFromUri', () {
    AppLanguage? parse(String url) => languageFromUri(Uri.parse(url));

    test('reads ?lang= on any path', () {
      expect(parse('https://example.com/?lang=ko'), AppLanguage.ko);
      expect(
        parse('https://example.com/detail/chart/3550?lang=ru'),
        AppLanguage.ru,
      );
      expect(
        parse('http://localhost:8080/detail/channel/51438?x=1&lang=en'),
        AppLanguage.en,
      );
    });

    test('ignores case, region and surrounding spaces', () {
      expect(parse('https://example.com/?lang=KO'), AppLanguage.ko);
      expect(parse('https://example.com/?lang=ru-RU'), AppLanguage.ru);
      expect(parse('https://example.com/?lang=en_US'), AppLanguage.en);
      expect(parse('https://example.com/?lang=%20ko%20'), AppLanguage.ko);
    });

    test('null for missing, empty, unknown or system', () {
      expect(parse('https://example.com/detail/chart/3550'), isNull);
      expect(parse('https://example.com/?lang='), isNull);
      expect(parse('https://example.com/?lang=ja'), isNull);
      expect(parse('https://example.com/?lang=system'), isNull);
      expect(parse('https://example.com/?language=ko'), isNull);
    });
  });

  group('LanguageSettings', () {
    test('defaults to system, which follows the device', () async {
      final settings = LanguageSettings(MemoryHistoryBackend());
      await settings.load();
      expect(settings.language, AppLanguage.system);
      expect(settings.locale, isNull);
    });

    test('a choice survives a restart', () async {
      final backend = MemoryHistoryBackend();
      final first = LanguageSettings(backend);
      await first.load();
      await first.select(AppLanguage.ru);
      expect(backend.values[LanguageSettings.key], 'ru');

      final second = LanguageSettings(backend);
      await second.load();
      expect(second.language, AppLanguage.ru);
      expect(second.locale?.languageCode, 'ru');

      await second.select(AppLanguage.system);
      final third = LanguageSettings(backend);
      await third.load();
      expect(third.language, AppLanguage.system);
    });

    test('a broken stored value falls back to system', () async {
      final settings = LanguageSettings(
        MemoryHistoryBackend({LanguageSettings.key: 'klingon'}),
      );
      await settings.load();
      expect(settings.language, AppLanguage.system);
    });

    test('storage errors are swallowed', () async {
      final settings = LanguageSettings(_BrokenBackend());
      await settings.load();
      expect(settings.language, AppLanguage.system);
      await settings.select(AppLanguage.ko);
      expect(settings.language, AppLanguage.ko);
    });

    test('the session language wins until a pick, and is not saved', () async {
      final backend = MemoryHistoryBackend({LanguageSettings.key: 'ru'});
      final settings = LanguageSettings(
        backend,
        sessionLanguage: AppLanguage.ko,
      );
      await settings.load();
      expect(settings.language, AppLanguage.ko);
      expect(backend.values[LanguageSettings.key], 'ru');

      await settings.select(AppLanguage.en);
      expect(settings.language, AppLanguage.en);
      expect(backend.values[LanguageSettings.key], 'en');
    });

    test('notifies on change only', () async {
      final settings = LanguageSettings(MemoryHistoryBackend());
      await settings.load();
      var calls = 0;
      settings.addListener(() => calls++);
      await settings.select(AppLanguage.system);
      expect(calls, 0);
      await settings.select(AppLanguage.ko);
      expect(calls, 1);
    });
  });
}
