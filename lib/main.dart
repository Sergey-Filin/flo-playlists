import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/chart_menu.dart';
import 'data/flo_api.dart';
import 'data/flo_link.dart';
import 'data/history_store.dart';
import 'data/playlist_repository.dart';
import 'l10n/app_localizations.dart';
import 'platform/incoming_links.dart';
import 'ui/app_router.dart';
import 'ui/common.dart';
import 'ui/home_page.dart';
import 'ui/motion.dart';
import 'ui/strings.dart';

/// Keeps the semantics tree on for the whole web session. Held, never
/// disposed: disposing it would let the engine turn semantics off again.
/// Only written, never read: holding the reference is the point.
// ignore: unused_element
SemanticsHandle? _webSemantics;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Lets http://host/detail/chart/3550 deep-link on the web (no-op elsewhere).
  usePathUrlStrategy();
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
  final history = HistoryStore(SharedPreferencesHistoryBackend());
  // Not awaited: the home screen shows the lists once they are read.
  unawaited(history.load());
  runApp(
    FloPlaylistsApp(
      repository: PlaylistRepository(api, history: history),
      chartMenu: api,
      history: history,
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

  /// Forces a locale; null follows the device.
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
      links.initialText().then((text) {
        if (text != null && mounted) _onSharedText(text);
      }, onError: (Object _) {});
    }
  }

  void _listen(IncomingLinks links) {
    _shares = links.texts.listen(_onSharedText);
  }

  @override
  void didUpdateWidget(FloPlaylistsApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.incomingLinks != oldWidget.incomingLinks) {
      _shares?.cancel();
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
    _shares?.cancel();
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
  // (both from the framework defaults); desktop and web on macOS, Windows or
  // Linux get the M3 fade-forwards transition instead of the iOS slide or
  // the older zoom.
  static final _pageTransitions = PageTransitionsTheme(
    builders: {
      ...const PageTransitionsTheme().builders,
      TargetPlatform.macOS: const FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: const FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: const FadeForwardsPageTransitionsBuilder(),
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
  Widget build(BuildContext context) => MaterialApp.router(
    onGenerateTitle: (context) => context.l10n.appTitle,
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    locale: widget.locale,
    localizationsDelegates: FloPlaylistsApp.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: _router,
    builder: (context, child) {
      final source = widget.chartMenu;
      final history = widget.history;
      var page = child ?? const SizedBox.shrink();
      if (history != null) page = HistoryScope(store: history, child: page);
      if (source != null) page = ChartMenuScope(source: source, child: page);
      return page;
    },
  );
}
