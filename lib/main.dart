import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_api.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/language_settings.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/platform/incoming_links.dart';
import 'package:flo_playlists/ui/app_router.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/home_page.dart';
import 'package:flo_playlists/ui/language_menu.dart';
import 'package:flo_playlists/ui/motion.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry, kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the semantics tree on for the whole web session. Held, never
/// disposed: disposing it would let the engine turn semantics off again.
/// Only written, never read: holding the reference is the point.
// ignore: unused_element
SemanticsHandle? _webSemantics;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Lets http://host/detail/chart/3550 deep-link on the web (no-op elsewhere).
  usePathUrlStrategy();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/pretendard/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Pretendard'], text);
  });
  if (kIsWeb) {
    // Flutter web builds no semantics tree until a screen reader user finds
    // the hidden "Enable accessibility" button. Turning it on at startup
    // makes the app readable right away, at a cost: the engine keeps a DOM
    // node per semantics node and updates them on every frame that changes
    // the tree, so layout and scrolling get slower. For a home screen and a
    // 100-row list this is acceptable.
    _webSemantics = SemanticsBinding.instance.ensureSemantics();
  }
  final api = FloApi();
  final storage = SharedPreferencesHistoryBackend();
  final history = HistoryStore(storage);
  final language = LanguageSettings(
    storage,
    // On the web, /detail/chart/3550?lang=ko opens in Korean for this
    // session. Uri.base is the page URL there; on native it is a file path.
    sessionLanguage: kIsWeb ? languageFromUri(Uri.base) : null,
  );
  // Awaited, so the first frame is already in the saved language.
  await language.load();
  // Not awaited: the home screen shows the lists once they are read.
  unawaited(history.load());
  runApp(
    FloPlaylistsApp(
      repository: PlaylistRepository(api, history: history),
      chartMenu: api,
      history: history,
      language: language,
      incomingLinks: IncomingLinks.platform(),
    ),
  );
}

class FloPlaylistsApp extends StatefulWidget {
  const FloPlaylistsApp({
    super.key,
    required this.repository,
    this.chartMenu,
    this.history,
    this.incomingLinks,
    this.language,
    this.locale,
  });

  /// Not owned: the caller disposes it. Replacing it rebuilds the router at
  /// the current location.
  final PlaylistRepository repository;

  /// Source of the chart list on the home screen. Null hides that section.
  final ChartMenuSource? chartMenu;

  /// Recent and favorite links on the home screen. Null hides them. Not
  /// owned: the caller disposes it.
  final HistoryStore? history;

  /// Text shared from other apps. Null means none. Owned by the app: it is
  /// disposed when the app goes away or when a different one replaces it.
  final IncomingLinks? incomingLinks;

  /// The interface language picked in the app. When given, it decides the
  /// locale and [locale] is ignored. Not owned: the caller disposes it.
  final LanguageSettings? language;

  /// Forces a locale when there is no [language]; null follows the device.
  final Locale? locale;

  /// Localization delegates for this app.
  ///
  /// [AppLocalizations.localizationsDelegates] is not used on purpose: the
  /// generated list brings flutter_localizations' GlobalMaterialLocalizations,
  /// which localizes package:flutter/material.dart, not material_ui. With it,
  /// material_ui widgets find no MaterialLocalizations for ko and ru.
  static const localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  @override
  State<FloPlaylistsApp> createState() => _FloPlaylistsAppState();
}

class _FloPlaylistsAppState extends State<FloPlaylistsApp> {
  // Close to FLO's brand violet-blue.
  static const _seed = Color(0xFF3F3FFF);

  final _navigatorKey = GlobalKey<NavigatorState>();
  late GoRouter _router = buildRouter(
    widget.repository,
    navigatorKey: _navigatorKey,
  );
  StreamSubscription<String>? _shares;

  @override
  void initState() {
    super.initState();
    final links = widget.incomingLinks;
    if (links != null) {
      _listen(links);
      unawaited(
        links.initialText().then((text) {
          if (text != null && mounted) _onSharedText(text);
        }, onError: (Object _) {}),
      );
    }
  }

  void _listen(IncomingLinks links) {
    _shares = links.texts.listen(_onSharedText);
  }

  @override
  void didUpdateWidget(FloPlaylistsApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.incomingLinks != oldWidget.incomingLinks) {
      unawaited(_shares?.cancel());
      _shares = null;
      oldWidget.incomingLinks?.dispose();
      // The launch text belongs to the first source only.
      final links = widget.incomingLinks;
      if (links != null) _listen(links);
    }
    if (widget.repository != oldWidget.repository) {
      final old = _router;
      final location = old.routerDelegate.currentConfiguration.uri.toString();
      _router = buildRouter(widget.repository, navigatorKey: _navigatorKey)
        ..go(location);
      // The Router widget still listens to the old one until this frame is
      // built.
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  @override
  void dispose() {
    unawaited(_shares?.cancel());
    widget.incomingLinks?.dispose();
    _router.dispose();
    super.dispose();
  }

  void _onSharedText(String text) {
    final link = FloLink.extract(text);
    if (link != null) {
      _router.go(link.appPath);
      return;
    }
    // The navigator context sits below Localizations and ScaffoldMessenger.
    void notify() {
      final context = _navigatorKey.currentContext;
      if (context != null) showSnack(context, context.l10n.sharedTextHasNoLink);
    }

    if (_navigatorKey.currentContext != null) {
      notify();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => notify());
    }
  }

  // Android keeps the predictive back gesture and iOS its swipe-back slide
  // (both from the framework defaults). Desktop, and web on a macOS, Windows
  // or Linux host, get the M3 shared axis (x) transition: home -> playlist is
  // a step forward in one hierarchy, and the slide direction says so (and
  // reverses on back). Fade through is meant for unrelated destinations.
  static final _pageTransitions = PageTransitionsTheme(
    builders: {
      ...const PageTransitionsTheme().builders,
      TargetPlatform.macOS: const _SharedAxisPageTransitions(),
      TargetPlatform.windows: const _SharedAxisPageTransitions(),
      TargetPlatform.linux: const _SharedAxisPageTransitions(),
    },
  );

  // M3 corner tokens: medium is 12, extra large (sheets) is 28.
  static const _medium = BorderRadius.all(Radius.circular(12));

  // Component themes set shape and motion only, never colors: colors come
  // from the color scheme, so the playlist page's cover-palette AnimatedTheme
  // recolors them too.
  static const _buttonStyle = ButtonStyle(animationDuration: Motion.short);

  ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: brightness),
    // Bundled, so Hangul track names, Russian and English UI share one face
    // on every platform. It has full Russian Cyrillic; glyphs it lacks
    // (emoji, other scripts) fall back to the platform fonts.
    fontFamily: 'Pretendard',
    useMaterial3: true,
    pageTransitionsTheme: _pageTransitions,
    bottomSheetTheme: const BottomSheetThemeData(
      showDragHandle: true,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: _medium),
    ),
    menuTheme: const MenuThemeData(
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: _medium),
        ),
      ),
    ),
    chipTheme: const ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: _medium),
    ),
    filledButtonTheme: const FilledButtonThemeData(style: _buttonStyle),
    outlinedButtonTheme: const OutlinedButtonThemeData(style: _buttonStyle),
    textButtonTheme: const TextButtonThemeData(style: _buttonStyle),
    elevatedButtonTheme: const ElevatedButtonThemeData(style: _buttonStyle),
    listTileTheme: const ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: _medium),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final language = widget.language;
    if (language == null) return _app(widget.locale);
    return ListenableBuilder(
      listenable: language,
      builder: (context, _) => _app(language.locale),
    );
  }

  Widget _app(Locale? locale) => MaterialApp.router(
    onGenerateTitle: (context) => context.l10n.appTitle,
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    locale: locale,
    localizationsDelegates: FloPlaylistsApp.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: _router,
    builder: (context, child) {
      final source = widget.chartMenu;
      final history = widget.history;
      final language = widget.language;
      var page = child ?? const SizedBox.shrink();
      if (history != null) page = HistoryScope(store: history, child: page);
      if (language != null) {
        page = LanguageScope(settings: language, child: page);
      }
      if (source != null) page = ChartMenuScope(source: source, child: page);
      return page;
    },
  );
}

/// Horizontal shared axis page transition, or a plain cross-fade when the
/// platform asks for less motion.
class _SharedAxisPageTransitions extends PageTransitionsBuilder {
  const _SharedAxisPageTransitions();

  static const _sharedAxis = SharedAxisPageTransitionsBuilder(
    transitionType: SharedAxisTransitionType.horizontal,
  );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return _sharedAxis.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
