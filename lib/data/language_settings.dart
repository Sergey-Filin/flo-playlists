import 'dart:async';

import 'package:flo_playlists/data/history_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;

/// Interface language the user can pick. [system] follows the device.
enum AppLanguage {
  system(null),
  en('en'),
  ko('ko'),
  ru('ru');

  AppLanguage(this.code);

  /// Language code, null for [system].
  final String? code;

  /// The locale to force, null to follow the device.
  Locale? get locale => code == null ? null : Locale(code!);

  /// Name of the language in that language, so a user who can't read the
  /// current interface still finds theirs. Null for [system], whose label
  /// is translated.
  String? get nativeName => switch (this) {
    system => null,
    en => 'English',
    ko => '한국어',
    ru => 'Русский',
  };

  /// The language for a stored or URL code such as `ko`, `RU` or `ko-KR`.
  /// Null for anything else, including `system`.
  static AppLanguage? fromCode(String? code) {
    if (code == null) return null;
    final primary = code.trim().split(RegExp('[-_]')).first.toLowerCase();
    for (final language in values) {
      if (language.code != null && language.code == primary) return language;
    }
    return null;
  }
}

/// The language from a `?lang=` query parameter, or null when there is
/// none or it names a language the app doesn't have.
AppLanguage? languageFromUri(Uri uri) =>
    AppLanguage.fromCode(uri.queryParameters['lang']);

/// The user's interface language, saved on the device.
///
/// A session language (from `?lang=` on the web) wins over the saved
/// choice until the user picks a language in the app; it is never saved.
/// Storage errors are swallowed: the app falls back to the device language.
class LanguageSettings extends ChangeNotifier {
  LanguageSettings(this._backend, {AppLanguage? sessionLanguage})
    : _session = sessionLanguage;

  static const key = 'language.v1';

  final HistoryBackend _backend;
  AppLanguage _saved = AppLanguage.system;
  AppLanguage? _session;
  Future<void> _writes = Future.value();

  /// What the language menu shows as checked.
  AppLanguage get language => _session ?? _saved;

  /// The locale for MaterialApp, null to follow the device.
  Locale? get locale => language.locale;

  /// Reads the saved choice. Meant to be awaited before the first frame so
  /// the app doesn't start in one language and switch to another.
  Future<void> load() async {
    try {
      final raw = await _backend.read(key).timeout(const Duration(seconds: 2));
      final stored = raw == 'system' ? null : AppLanguage.fromCode(raw);
      _saved = stored ?? AppLanguage.system;
    } on Object {
      // Device language it is.
    }
    notifyListeners();
  }

  /// Switches to [language] and saves it. Drops the `?lang=` override.
  Future<void> select(AppLanguage language) {
    final changed = language != this.language;
    _saved = language;
    _session = null;
    if (changed) notifyListeners();
    final value = language.code ?? 'system';
    return _writes = _writes.then((_) async {
      try {
        await _backend.write(key, value);
      } on Object {
        // Applies for this session anyway.
      }
    });
  }
}
