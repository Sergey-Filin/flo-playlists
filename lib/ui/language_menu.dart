import 'dart:async';

import 'package:flo_playlists/data/language_settings.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// Gives [LanguageButton] the language setting. Rebuilds dependents when it
/// changes. Without a scope the button is hidden.
class LanguageScope extends InheritedNotifier<LanguageSettings> {
  const LanguageScope({
    required LanguageSettings settings,
    required super.child,
    super.key,
  }) : super(notifier: settings);

  static LanguageSettings? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()?.notifier;
}

/// Globe button with the interface language menu: System, then each
/// language under its own name.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  static String label(AppLocalizations l10n, AppLanguage language) =>
      language.nativeName ?? l10n.languageSystem;

  @override
  Widget build(BuildContext context) {
    final settings = LanguageScope.maybeOf(context);
    if (settings == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final current = settings.language;
    return PopupMenuButton<AppLanguage>(
      tooltip: l10n.languageTooltip,
      icon: const Icon(Icons.language_rounded),
      initialValue: current,
      onSelected: (language) => unawaited(settings.select(language)),
      itemBuilder: (_) => [
        for (final language in AppLanguage.values)
          CheckedPopupMenuItem(
            value: language,
            checked: language == current,
            child: Text(
              label(l10n, language),
              // Font and glyph choice for the name's own language.
              locale: language.locale,
            ),
          ),
      ],
    );
  }
}
