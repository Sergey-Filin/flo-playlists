import 'dart:async';
import 'dart:math' as math;

import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/export.dart';
import 'package:flo_playlists/ui/hero_tags.dart';
import 'package:flo_playlists/ui/home_page.dart';
import 'package:flo_playlists/ui/motion.dart';
import 'package:flo_playlists/ui/playlist_view_model.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:flo_playlists/ui/track_list.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:url_launcher/url_launcher.dart';

/// Decode width of the header cover. One provider with this size feeds both
/// the header image and the cover-derived color scheme.
const _coverDecodeWidth = 600;

const _maxContentWidth = 1280.0;

/// Header pane of the two-pane layout: narrower in the "expanded" window
/// class (840-1199) so the track list keeps room for its album column.
double _headerPaneWidth(double windowWidth) =>
    windowWidth >= 1200 ? 360.0 : 320.0;

/// Strength of the cover tint at the top of the header gradient. Kept low
/// so header text keeps AA contrast on any cover palette.
const _headerTintAlpha = 0.5;

class PlaylistPage extends StatefulWidget {
  const PlaylistPage({super.key, required this.link, required this.repository});

  final FloLink link;
  final PlaylistRepository repository;

  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  late final PlaylistViewModel _vm = PlaylistViewModel(
    repository: widget.repository,
    link: widget.link,
  )..addListener(_onViewModelChanged);

  String? _coverUrl;
  ImageProvider? _coverImage;

  /// Cover of this link as the history remembers it. Shown (and flown in by
  /// the Hero from the home screen) while the playlist loads.
  String? _historyCoverUrl;
  bool _historyChecked = false;

  // Palette taken from the cover art. Only valid for [_schemeBrightness].
  ColorScheme? _coverScheme;
  Brightness? _schemeBrightness;
  int _schemeRequest = 0;

  @override
  void initState() {
    super.initState();
    _syncCover();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_historyChecked) {
      _historyChecked = true;
      _historyCoverUrl = _rememberedCover();
      if (_syncCover()) _schemeBrightness = null;
    }
    final brightness = Theme.of(context).brightness;
    if (brightness != _schemeBrightness) {
      // Never show a palette made for the other brightness, not even while
      // the new one is computed.
      _schemeBrightness = brightness;
      _coverScheme = null;
      unawaited(_computeScheme());
    }
  }

  @override
  void dispose() {
    _vm
      ..removeListener(_onViewModelChanged)
      ..dispose();
    super.dispose();
  }

  void _onViewModelChanged() {
    if (_syncCover()) unawaited(_computeScheme());
  }

  String? _rememberedCover() {
    final store = HistoryScope.maybeOf(context);
    if (store == null) return null;
    for (final entry in [...store.favorites, ...store.history]) {
      if (entry.link == widget.link && entry.coverUrl != null) {
        return entry.coverUrl;
      }
    }
    return null;
  }

  /// Updates the shared cover provider; true when the cover URL changed.
  /// Until the playlist arrives the remembered cover stands in, so the
  /// skeleton and the loaded header share one download.
  bool _syncCover() {
    final playlist = _vm.playlist;
    final url = playlist == null ? _historyCoverUrl : playlist.coverUrl;
    if (url == _coverUrl) return false;
    _coverUrl = url;
    _coverImage = url == null
        ? null
        : ResizeImage(NetworkImage(url), width: _coverDecodeWidth);
    return true;
  }

  Future<void> _computeScheme() async {
    final request = ++_schemeRequest;
    final provider = _coverImage;
    final brightness = _schemeBrightness;
    ColorScheme? scheme;
    if (provider != null && brightness != null) {
      try {
        scheme = await ColorScheme.fromImageProvider(
          provider: provider,
          brightness: brightness,
        );
      } on Object {
        // Fall back to the app palette when the cover can't be decoded.
        scheme = null;
      }
    }
    if (!mounted || request != _schemeRequest) return;
    if (scheme?.brightness != _schemeBrightness) scheme = null;
    if (scheme != _coverScheme) setState(() => _coverScheme = scheme);
  }

  Future<void> _copyLink() async {
    final l10n = context.l10n;
    String message;
    try {
      await Clipboard.setData(
        ClipboardData(text: widget.link.webUrl.toString()),
      );
      message = l10n.linkCopied;
    } on Object {
      message = l10n.clipboardCopyFailed;
    }
    if (mounted) showSnack(context, message);
  }

  Future<void> _openInFlo() async {
    final l10n = context.l10n;
    bool opened;
    try {
      opened = await launchUrl(
        widget.link.webUrl,
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      opened = false;
    }
    if (!opened && mounted) showSnack(context, l10n.openInFloFailed);
  }

  Future<void> _refresh() async {
    final l10n = context.l10n;
    // A second trigger (pull while the button refresh runs) joins the
    // running request; only the first caller reports its failure.
    final joined = _vm.refreshing;
    final error = await _vm.refresh();
    if (error != null && !joined && mounted) {
      showSnack(context, l10n.refreshFailed(l10n.errorMessage(error)));
    }
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = _coverScheme;
    return AnimatedTheme(
      // Surfaces the theme derives from its own seed (scaffold, canvas)
      // follow the cover palette too, or they would stay in seed colors.
      data: scheme == null
          ? theme
          : theme.copyWith(
              colorScheme: scheme,
              scaffoldBackgroundColor: scheme.surface,
              canvasColor: scheme.surface,
            ),
      // A color cross-fade, no movement: fine under reduced motion too.
      duration: Motion.medium,
      curve: Motion.standard,
      child: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => AnimatedSwitcher(
          // Cross-fade only, no movement, so it suits reduced motion too.
          duration: Motion.medium,
          reverseDuration: Motion.mediumExit,
          switchInCurve: Motion.enter,
          switchOutCurve: Motion.exit,
          layoutBuilder: _switcherLayout,
          child: KeyedSubtree(
            key: ValueKey(_vm.status),
            child: _buildBody(context),
          ),
        ),
      ),
    );
  }

  /// Keeps the outgoing state visible under the incoming one but out of
  /// reach: no taps, no semantics, no focus. Every child gets the same
  /// wrappers under its own key, so a child that turns outgoing keeps its
  /// state instead of being rebuilt.
  static Widget _switcherLayout(Widget? current, List<Widget> previous) {
    // HeroMode: the skeleton and the loaded header carry the same cover
    // Hero tag; only the incoming one may take part in a flight.
    Widget wrap(Widget child, {required bool active}) => IgnorePointer(
      key: child.key,
      ignoring: !active,
      child: ExcludeSemantics(
        excluding: !active,
        child: ExcludeFocus(
          excluding: !active,
          child: HeroMode(enabled: active, child: child),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final child in previous) wrap(child, active: false),
        if (current != null) wrap(current, active: true),
      ],
    );
  }

  /// "Open in FLO" and "Copy link": separate buttons where the app bar has
  /// room, folded into an overflow menu in compact windows, where five
  /// icons next to the back button would crowd the bar.
  List<Widget> _linkActions(BuildContext context) {
    final l10n = context.l10n;
    final compact = MediaQuery.sizeOf(context).width < mediumLayoutBreakpoint;
    if (compact) {
      return [
        PopupMenuButton<_LinkAction>(
          tooltip: l10n.moreActions,
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (action) => switch (action) {
            _LinkAction.open => _openInFlo(),
            _LinkAction.copy => _copyLink(),
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: _LinkAction.open,
              child: ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: Text(l10n.openInFlo),
              ),
            ),
            PopupMenuItem(
              value: _LinkAction.copy,
              child: ListTile(
                leading: const Icon(Icons.link_rounded),
                title: Text(l10n.copyLink),
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
      ];
    }
    return [
      IconButton(
        tooltip: l10n.openInFlo,
        onPressed: _openInFlo,
        icon: const Icon(Icons.open_in_new_rounded),
      ),
      IconButton(
        tooltip: l10n.copyLink,
        onPressed: _copyLink,
        icon: const Icon(Icons.link_rounded),
      ),
      const SizedBox(width: 4),
    ];
  }

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;
    final actions = _linkActions(context);

    switch (_vm.status) {
      case PlaylistStatus.loading:
        return Semantics(
          label: l10n.loadingPlaylist,
          child: _PlaylistLayout.skeleton(
            link: widget.link,
            actions: actions,
            coverImage: _coverImage,
            coverUrl: _coverUrl,
          ),
        );
      case PlaylistStatus.error:
        final error = _vm.error ?? FloErrorKind.badResponse;
        final notFound = error == FloErrorKind.notFound;
        return Scaffold(
          appBar: AppBar(actions: actions),
          body: MessageView(
            icon: notFound ? Icons.search_off_rounded : Icons.cloud_off_rounded,
            title: notFound ? l10n.notFoundTitle : l10n.loadErrorTitle,
            message: l10n.errorMessage(error),
            action: notFound
                ? FilledButton.tonal(
                    onPressed: _leave,
                    child: Text(l10n.tryAnotherLink),
                  )
                : FilledButton.icon(
                    onPressed: _vm.retry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.tryAgain),
                  ),
          ),
        );
      case PlaylistStatus.data:
        // Pull-to-refresh needs touch, so desktop and web get a button.
        final refreshing = _vm.refreshing;
        final refreshButton = IconButton(
          tooltip: l10n.refreshTooltip,
          onPressed: refreshing ? null : _refresh,
          icon: refreshing
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
        );
        final playlist = _vm.playlist!;
        final store = HistoryScope.maybeOf(context);
        final starred = store?.isFavorite(playlist.link) ?? false;
        return _PlaylistLayout(
          vm: _vm,
          actions: [
            refreshButton,
            // Rebuilt with the list, so it exports what the list shows.
            ExportMenuButton(playlist: playlist, tracks: _vm.visibleTracks),
            if (store != null)
              IconButton(
                tooltip: starred ? l10n.removeFavorite : l10n.addFavorite,
                isSelected: starred,
                onPressed: () => store.toggleFavorite(
                  HistoryEntry.fromPlaylist(playlist, DateTime.now()),
                ),
                icon: const Icon(Icons.star_border_rounded),
                selectedIcon: const Icon(Icons.star_rounded),
              ),
            ...actions,
          ],
          coverImage: _coverImage,
          onRefresh: _refresh,
          onCopyLink: _copyLink,
        );
    }
  }
}

enum _LinkAction { open, copy }

/// Stand-in playlist for the loading skeleton. The header and rows are
/// built from it with the real widgets, so the skeleton has the shape of
/// the page that replaces it. Its cover, if any, comes from the history.
Playlist _placeholderPlaylist(FloLink link) => Playlist(
  link: link,
  name: 'Placeholder playlist name',
  creator: 'FLO',
  description: 'A short line about the playlist',
  tracks: List.filled(10, TrackRow.placeholderTrack),
);

/// Picks the one- or two-pane layout and renders either data or a skeleton.
class _PlaylistLayout extends StatefulWidget {
  const _PlaylistLayout({
    required PlaylistViewModel this.vm,
    required this.actions,
    required this.coverImage,
    required Future<void> Function() this.onRefresh,
    required VoidCallback this.onCopyLink,
  }) : placeholder = null,
       coverUrl = null;

  _PlaylistLayout.skeleton({
    required FloLink link,
    required this.actions,
    this.coverImage,
    this.coverUrl,
  }) : vm = null,
       placeholder = _placeholderPlaylist(link),
       onRefresh = null,
       onCopyLink = null;

  /// Null while loading; then [placeholder] fills the layout.
  final PlaylistViewModel? vm;
  final Playlist? placeholder;
  final List<Widget> actions;
  final ImageProvider? coverImage;

  /// Remembered cover shown by the skeleton; null paints a bone instead.
  final String? coverUrl;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onCopyLink;

  @override
  State<_PlaylistLayout> createState() => _PlaylistLayoutState();
}

class _PlaylistLayoutState extends State<_PlaylistLayout> {
  final _scroll = ScrollController();
  late final _search = TextEditingController(text: widget.vm?.query ?? '');
  final _searchFocus = FocusNode(debugLabel: 'search');
  // Locate the big header title so the app bar title appears exactly when
  // it scrolls under the bar, whatever the text scale.
  final GlobalKey<State<StatefulWidget>> _headerKey = GlobalKey();
  final GlobalKey<State<StatefulWidget>> _titleKey = GlobalKey();
  bool _titleListenerAttached = false;
  bool _showTitle = false;
  // Search keystrokes and the app bar title toggle rebuild this widget;
  // the column widths only change with the tracks, width or text style.
  final _columnsCache = TrackColumnsCache();

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onScroll() {
    // Show the name in the app bar once the big header title scrolls away.
    final show = _scroll.offset >= (_titleBottom() ?? double.infinity);
    if (show != _showTitle) setState(() => _showTitle = show);
  }

  /// Bottom edge of the header title, measured from the top of the header,
  /// which sits right under the pinned app bar at scroll offset 0.
  double? _titleBottom() {
    final header = _headerKey.currentContext?.findRenderObject();
    final title = _titleKey.currentContext?.findRenderObject();
    if (header is! RenderBox || title is! RenderBox) return null;
    if (!header.attached || !title.attached || !title.hasSize) return null;
    return title
        .localToGlobal(Offset(0, title.size.height), ancestor: header)
        .dy;
  }

  /// The collapsing title exists only in the narrow layout, so only that
  /// layout listens to scrolling.
  void _syncTitleListener(bool narrow) {
    if (narrow == _titleListenerAttached) return;
    _titleListenerAttached = narrow;
    if (narrow) {
      _scroll.addListener(_onScroll);
    } else {
      _scroll.removeListener(_onScroll);
      _showTitle = false;
    }
  }

  void _clearSearch() {
    _search.clear();
    widget.vm?.setQuery('');
  }

  /// Action of the empty-result view: drops the search and the new-only
  /// filter, whichever of them hid every track.
  void _clearFilters() {
    _clearSearch();
    widget.vm?.setNewOnly(false);
  }

  /// Esc in the search field: clears the text first, then leaves the field.
  void _escapeSearch() {
    if (_search.text.isNotEmpty) {
      _clearSearch();
    } else {
      _searchFocus.unfocus();
    }
  }

  /// Desktop and web keys for the page: Ctrl/Cmd+F focuses the search
  /// field, Esc clears it, Ctrl/Cmd+C copies the playlist link unless the
  /// search field or a track row handles the key itself.
  ///
  /// The FocusScope keeps a focused node under these shortcuts when nothing
  /// else has focus: key events only bubble up from the focused node.
  Widget _withShortcuts(Widget child) {
    final onCopyLink = widget.onCopyLink;
    return Shortcuts(
      shortcuts: {
        primaryShortcut(context, LogicalKeyboardKey.keyF):
            const _FocusSearchIntent(),
        const SingleActivator(LogicalKeyboardKey.escape):
            const _EscapeSearchIntent(),
        primaryShortcut(context, LogicalKeyboardKey.keyC):
            const _CopyLinkIntent(),
      },
      child: Actions(
        actions: {
          _FocusSearchIntent: _PageAction<_FocusSearchIntent>(
            _searchFocus.requestFocus,
            enabled: () => widget.vm?.playlist?.tracks.isNotEmpty ?? false,
          ),
          _EscapeSearchIntent: _PageAction<_EscapeSearchIntent>(
            _escapeSearch,
            enabled: () => _searchFocus.hasFocus,
          ),
          _CopyLinkIntent: _PageAction<_CopyLinkIntent>(
            () => onCopyLink?.call(),
            enabled: () => onCopyLink != null && !_searchFocus.hasFocus,
          ),
        },
        child: FocusScope(autofocus: true, child: child),
      ),
    );
  }

  /// Desktop gets an always visible scrollbar on the track list instead of
  /// the one that shows only while scrolling.
  Widget _trackScrollView(List<Widget> slivers) {
    final desktop = switch (Theme.of(context).platform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => true,
      _ => false,
    };
    final view = CustomScrollView(
      controller: _scroll,
      scrollBehavior: desktop
          ? ScrollConfiguration.of(context).copyWith(scrollbars: false)
          : null,
      slivers: slivers,
    );
    if (!desktop) return view;
    return Scrollbar(controller: _scroll, thumbVisibility: true, child: view);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final skeleton = vm == null;
    final playlist = vm == null ? widget.placeholder : vm.playlist;
    final tracks = playlist?.tracks ?? const <Track>[];
    final window = MediaQuery.sizeOf(context);
    final width = window.width;
    // Material 3 window size classes: two panes from "expanded" (840) up;
    // "medium" (600-839) keeps one scrolling column but puts the cover
    // beside the text and gives the rows an album column.
    final wide = width >= wideLayoutBreakpoint;
    final medium = !wide && width >= mediumLayoutBreakpoint;
    _syncTitleListener(!wide);

    final paneWidth = _headerPaneWidth(width);
    final columns = _columnsCache.measure(
      context,
      wide: wide || medium,
      tracks: tracks,
      // The wide layout gives the list what the header pane leaves.
      maxWidth: wide ? math.min(width, _maxContentWidth) - paneWidth : width,
    );
    final l10n = context.l10n;
    final theme = Theme.of(context);

    final Widget trackSliver;
    if (vm == null) {
      trackSliver = Skeletonizer.sliver(
        effect: skeletonEffect(context),
        child: SliverList.builder(
          itemCount: tracks.length,
          itemBuilder: (_, i) =>
              TrackRow.skeleton(position: i, columns: columns),
        ),
      );
    } else if (tracks.isEmpty) {
      trackSliver = SliverFillRemaining(
        hasScrollBody: false,
        child: MessageView(
          icon: Icons.queue_music_rounded,
          title: l10n.noTracksTitle,
          message: l10n.noTracksMessage,
        ),
      );
    } else if (vm.visibleTracks.isEmpty) {
      final query = vm.query.trim();
      // Without a query only the new-only filter can empty the list.
      final (message, action) = switch ((query.isEmpty, vm.newOnly)) {
        (true, _) => (l10n.noNewTracksMessage, l10n.showAllTracks),
        (false, true) => (l10n.noResultsMessage(query), l10n.clearFilters),
        (false, false) => (l10n.noResultsMessage(query), l10n.clearSearch),
      };
      trackSliver = SliverFillRemaining(
        hasScrollBody: false,
        child: MessageView(
          icon: Icons.search_off_rounded,
          title: l10n.noResultsTitle,
          message: message,
          action: FilledButton.tonal(
            onPressed: _clearFilters,
            child: Text(action),
          ),
        ),
      );
    } else {
      final visible = vm.visibleTracks;
      trackSliver = SliverList.builder(
        itemCount: visible.length,
        itemBuilder: (_, i) => TrackRow(
          key: ValueKey(visible[i].position),
          position: visible[i].position,
          track: visible[i].track,
          columns: columns,
          highlightTop: playlist!.isChart,
          isChart: playlist.isChart,
        ),
      );
    }

    final Widget? toolbar;
    if (vm == null) {
      // Out of reach until the data arrives: no focus, no semantics.
      toolbar = Skeletonizer(
        effect: skeletonEffect(context),
        child: ExcludeSemantics(
          child: ExcludeFocus(
            child: _ListToolbar(
              vm: null,
              controller: _search,
              focusNode: _searchFocus,
              onClear: _clearSearch,
            ),
          ),
        ),
      );
    } else if (tracks.isEmpty) {
      toolbar = null;
    } else {
      toolbar = _ListToolbar(
        vm: vm,
        controller: _search,
        focusNode: _searchFocus,
        onClear: _clearSearch,
      );
    }

    // Search and sort stay reachable while the list scrolls: the toolbar
    // and the column labels pin under the app bar. Very short windows
    // (a phone in landscape) pin the toolbar only, to keep rows visible.
    final showColumnHeader =
        columns.wide &&
        (vm == null || tracks.isNotEmpty) &&
        (wide || window.height >= 480);
    final Widget? pinned = toolbar == null && !showColumnHeader
        ? null
        : PinnedHeaderSliver(
            child: ColoredBox(
              color: theme.colorScheme.surface,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?toolbar,
                  if (showColumnHeader) ColumnHeader(columns: columns),
                ],
              ),
            ),
          );

    Widget withRefresh(Widget child) => widget.onRefresh == null
        ? child
        : RefreshIndicator(onRefresh: widget.onRefresh!, child: child);

    final header = _Header(
      playlist: playlist!,
      coverImage: widget.coverImage,
      coverUrl: widget.coverUrl,
      titleKey: _titleKey,
      placeholder: skeleton,
      variant: wide
          ? _HeaderVariant.pane
          : medium
          ? _HeaderVariant.inline
          : _HeaderVariant.stacked,
      coverSize: _coverSize(context, wide: wide, medium: medium),
    );

    if (!wide) {
      return _withShortcuts(
        Scaffold(
          body: withRefresh(
            _trackScrollView([
              SliverAppBar(
                pinned: true,
                // Same color the header gradient starts from, so the bar
                // and the header read as one surface.
                backgroundColor: Color.alphaBlend(
                  _headerTint(theme.colorScheme),
                  theme.colorScheme.surface,
                ),
                title: AnimatedOpacity(
                  opacity: _showTitle ? 1 : 0,
                  duration: Motion.short,
                  curve: Motion.standard,
                  // The placeholder name is never shown as text.
                  child: Text(skeleton ? '' : playlist.name),
                ),
                actions: widget.actions,
              ),
              SliverToBoxAdapter(
                child: KeyedSubtree(key: _headerKey, child: header),
              ),
              ?pinned,
              trackSliver,
              const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
            ]),
          ),
        ),
      );
    }

    // The app bar shares the content's width, so on very wide windows its
    // actions sit above the list instead of at the far edge of the screen.
    return _withShortcuts(
      Scaffold(
        body: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Column(
              children: [
                AppBar(actions: widget.actions),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: paneWidth,
                        child: SingleChildScrollView(child: header),
                      ),
                      Expanded(
                        child: withRefresh(
                          _trackScrollView([
                            ?pinned,
                            trackSliver,
                            const SliverPadding(
                              padding: EdgeInsets.only(bottom: 24),
                            ),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Cover edge for the header. Phones get a cover that leaves the first
  /// rows in view: at most 60% of the width and 30% of the height, and
  /// smaller under large text, which makes the text below it taller.
  static double _coverSize(
    BuildContext context, {
    required bool wide,
    required bool medium,
  }) {
    final window = MediaQuery.sizeOf(context);
    if (wide) {
      // The pane's width less the card's padding and margin.
      return _headerPaneWidth(window.width) - 56;
    }
    final textGrowth = MediaQuery.textScalerOf(context).scale(16) / 16;
    final shrink = 1 + math.max(0, textGrowth - 1) * 0.5;
    if (medium) {
      return (window.height * 0.3 / shrink).clamp(96.0, 200.0);
    }
    final base = math.min(window.width * 0.6, window.height * 0.3);
    return (base / shrink).clamp(120.0, 240.0);
  }
}

class _FocusSearchIntent extends Intent {
  const _FocusSearchIntent();
}

class _EscapeSearchIntent extends Intent {
  const _EscapeSearchIntent();
}

class _CopyLinkIntent extends Intent {
  const _CopyLinkIntent();
}

/// Runs [onInvoke]; while [enabled] says no, the key goes on to the
/// shortcuts above (text editing, selection copy).
class _PageAction<T extends Intent> extends Action<T> {
  _PageAction(this.onInvoke, {required this.enabled});

  final VoidCallback onInvoke;
  final bool Function() enabled;

  @override
  bool isEnabled(T intent) => enabled();

  @override
  Object? invoke(T intent) {
    onInvoke();
    return null;
  }
}

/// Search field, new-only filter, sort menu and sort direction toggle above
/// the tracks.
class _ListToolbar extends StatelessWidget {
  const _ListToolbar({
    required this.vm,
    required this.controller,
    required this.focusNode,
    required this.onClear,
  });

  /// Null in the loading skeleton: default state, every control disabled.
  final PlaylistViewModel? vm;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onClear;

  String _label(AppLocalizations l10n, TrackSort sort) => switch (sort) {
    TrackSort.position =>
      vm?.playlist?.isChart == true
          ? l10n.sortChartOrder
          : l10n.sortOriginalOrder,
    TrackSort.title => l10n.sortTitle,
    TrackSort.artist => l10n.sortArtist,
    TrackSort.album => l10n.sortAlbum,
    TrackSort.duration => l10n.sortDuration,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final vm = this.vm;
    final ascending = vm?.ascending ?? true;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 8),
      child: Row(
        children: [
          // Capped so a desktop-wide field doesn't push the sort buttons
          // far from it; on phones the cap is never reached.
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                enabled: vm != null,
                onChanged: vm?.setQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: l10n.searchLabel,
                  hintText: l10n.searchHint,
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: vm == null || vm.query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.clearSearch,
                          onPressed: onClear,
                          icon: const Icon(Icons.close_rounded),
                        ),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(28)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          if (vm != null && (vm.hasNewTracks || vm.newOnly))
            IconButton(
              tooltip: l10n.filterNewOnly,
              isSelected: vm.newOnly,
              onPressed: () => vm.setNewOnly(!vm.newOnly),
              icon: const Icon(Icons.fiber_new_outlined),
              selectedIcon: const Icon(Icons.fiber_new_rounded),
            ),
          PopupMenuButton<TrackSort>(
            tooltip: l10n.sortTooltip,
            icon: const Icon(Icons.sort_rounded),
            enabled: vm != null,
            initialValue: vm?.sort,
            onSelected: vm?.setSort,
            itemBuilder: (_) => [
              for (final sort in TrackSort.values)
                CheckedPopupMenuItem(
                  value: sort,
                  checked: sort == vm?.sort,
                  child: Text(_label(l10n, sort)),
                ),
            ],
          ),
          IconButton(
            // Tooltip names the action the tap performs, not the current state.
            tooltip: ascending
                ? l10n.sortSwitchToDescending
                : l10n.sortSwitchToAscending,
            onPressed: vm == null ? null : () => vm.setAscending(!ascending),
            icon: Icon(
              ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

enum _HeaderVariant {
  /// Compact windows: cover above centered text, edge to edge.
  stacked,

  /// Medium windows and phones in landscape: cover beside the text.
  inline,

  /// Two-pane layout: a tinted card in the side pane.
  pane,
}

class _Header extends StatelessWidget {
  const _Header({
    required this.playlist,
    required this.coverImage,
    required this.variant,
    required this.coverSize,
    this.coverUrl,
    this.titleKey,
    this.placeholder = false,
  });

  final Playlist playlist;
  final ImageProvider? coverImage;
  final _HeaderVariant variant;
  final double coverSize;

  /// Cover remembered from history, used by the [placeholder] header.
  final String? coverUrl;
  final Key? titleKey;

  /// [playlist] is stand-in data: paint the header as skeleton bones and
  /// keep it from screen readers. The cover is the remembered one when
  /// there is one ([coverUrl]), else a bone.
  final bool placeholder;

  Widget _cover(BuildContext context) {
    final p = playlist;
    Widget hero(Widget cover) => HeroMode(
      // Reduced motion: no flight, the cover just appears with the page.
      enabled: !reduceMotion(context),
      child: Hero(tag: playlistCoverHeroTag(p.link), child: cover),
    );
    if (placeholder) {
      if (coverUrl == null) {
        // One shimmering block in the cover's shape; nothing downloaded.
        return Skeleton.leaf(
          child: Cover(url: null, size: coverSize, radius: 16),
        );
      }
      return Skeleton.keep(
        child: hero(
          Cover(url: coverUrl, image: coverImage, size: coverSize, radius: 16),
        ),
      );
    }
    return hero(
      Cover(
        url: p.coverUrl,
        image: coverImage,
        size: coverSize,
        radius: 16,
        semanticLabel: context.l10n.coverOf(p.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final p = playlist;
    final centered = variant == _HeaderVariant.stacked;
    final align = centered ? TextAlign.center : TextAlign.start;
    final cross = centered
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;

    final description = l10n.descriptionOf(p);
    final total = p.totalDuration;
    final cover = DecoratedBox(
      // A soft glow in the cover's own color over a small neutral
      // shadow. Static: nothing here animates the blur.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.3),
            blurRadius: 32,
            spreadRadius: -4,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: _cover(context),
    );
    final text = <Widget>[
      Semantics(
        header: true,
        child: Text(
          keepKoreanWords(p.name),
          key: titleKey,
          semanticsLabel: p.name,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          textAlign: align,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        l10n.subtitleOf(p),
        style: theme.textTheme.titleSmall?.copyWith(color: scheme.primary),
        textAlign: align,
      ),
      if (description.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          keepKoreanWords(description),
          semanticsLabel: description,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          textAlign: align,
          // Long FLO descriptions would push the list off a phone screen.
          maxLines: variant == _HeaderVariant.pane ? null : 3,
          overflow: variant == _HeaderVariant.pane
              ? null
              : TextOverflow.ellipsis,
        ),
      ],
      const SizedBox(height: 6),
      Text(
        [
          l10n.trackCount(p.tracks.length),
          if (total > Duration.zero) l10n.totalDuration(total),
        ].join(' · '),
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        textAlign: align,
      ),
    ];

    final Widget content = switch (variant) {
      _HeaderVariant.stacked => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 24),
        child: Column(
          crossAxisAlignment: cross,
          children: [cover, const SizedBox(height: 24), ...text],
        ),
      ),
      _HeaderVariant.inline => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 24),
        child: Row(
          children: [
            cover,
            const SizedBox(width: 24),
            Expanded(
              child: Column(crossAxisAlignment: cross, children: text),
            ),
          ],
        ),
      ),
      _HeaderVariant.pane => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 24, 32),
        child: Column(
          crossAxisAlignment: cross,
          children: [cover, const SizedBox(height: 24), ...text],
        ),
      ),
    };
    final pane = variant == _HeaderVariant.pane;
    final tinted = DecoratedBox(
      decoration: BoxDecoration(
        gradient: _headerGradient(scheme),
        // The wide pane is a card; the phone header runs edge to edge
        // and continues the tinted app bar.
        borderRadius: pane ? BorderRadius.circular(28) : null,
      ),
      child: content,
    );
    final header = pane
        ? Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 0, 12),
            child: tinted,
          )
        : tinted;
    if (!placeholder) return header;
    return Skeletonizer(
      effect: skeletonEffect(context),
      child: ExcludeSemantics(child: header),
    );
  }
}

/// Color at the top of the header: the cover's container color, weakened
/// enough that text over it keeps AA contrast.
Color _headerTint(ColorScheme scheme) =>
    scheme.primaryContainer.withValues(alpha: _headerTintAlpha);

/// Fades the cover tint out toward the track list.
LinearGradient _headerGradient(ColorScheme scheme) {
  final tint = _headerTint(scheme);
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [tint, tint.withValues(alpha: 0)],
  );
}
