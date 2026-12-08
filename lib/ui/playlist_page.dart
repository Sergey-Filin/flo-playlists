import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/flo_exception.dart';
import '../data/flo_link.dart';
import '../data/history_store.dart';
import '../data/models.dart';
import '../data/playlist_repository.dart';
import '../l10n/app_localizations.dart';
import 'common.dart';
import 'export.dart';
import 'hero_tags.dart';
import 'home_page.dart';
import 'motion.dart';
import 'playlist_view_model.dart';
import 'strings.dart';
import 'track_list.dart';

/// Decode width of the header cover. One provider with this size feeds both
/// the header image and the cover-derived color scheme.
const _coverDecodeWidth = 600;

const _maxContentWidth = 1280.0;
const _headerPaneWidth = 360.0;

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
    final brightness = Theme.of(context).brightness;
    if (brightness != _schemeBrightness) {
      // Never show a palette made for the other brightness, not even while
      // the new one is computed.
      _schemeBrightness = brightness;
      _coverScheme = null;
      _computeScheme();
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
    if (_syncCover()) _computeScheme();
  }

  /// Updates the shared cover provider; true when the cover URL changed.
  bool _syncCover() {
    final url = _vm.playlist?.coverUrl;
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
      } catch (_) {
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
    await Clipboard.setData(ClipboardData(text: widget.link.webUrl.toString()));
    if (mounted) showSnack(context, l10n.linkCopied);
  }

  Future<void> _openInFlo() async {
    final l10n = context.l10n;
    bool opened;
    try {
      opened = await launchUrl(
        widget.link.webUrl,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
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
      data: scheme == null ? theme : theme.copyWith(colorScheme: scheme),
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
    Widget wrap(Widget child, {required bool active}) => IgnorePointer(
      key: child.key,
      ignoring: !active,
      child: ExcludeSemantics(
        excluding: !active,
        child: ExcludeFocus(excluding: !active, child: child),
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

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;
    final actions = [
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

    switch (_vm.status) {
      case PlaylistStatus.loading:
        return SkeletonScope(
          child: Semantics(
            label: l10n.loadingPlaylist,
            child: _PlaylistLayout.skeleton(actions: actions),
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

/// Picks the one- or two-pane layout and renders either data or a skeleton.
class _PlaylistLayout extends StatefulWidget {
  const _PlaylistLayout({
    required PlaylistViewModel this.vm,
    required this.actions,
    required this.coverImage,
    required Future<void> Function() this.onRefresh,
    required VoidCallback this.onCopyLink,
  });

  const _PlaylistLayout.skeleton({required this.actions})
    : vm = null,
      coverImage = null,
      onRefresh = null,
      onCopyLink = null;

  final PlaylistViewModel? vm;
  final List<Widget> actions;
  final ImageProvider? coverImage;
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
  final _headerKey = GlobalKey();
  final _titleKey = GlobalKey();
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
    final playlist = vm?.playlist;
    final tracks = playlist?.tracks ?? const <Track>[];
    final wide = MediaQuery.sizeOf(context).width >= wideLayoutBreakpoint;
    _syncTitleListener(!wide);

    final width = MediaQuery.sizeOf(context).width;
    final columns = _columnsCache.measure(
      context,
      wide: wide,
      tracks: tracks,
      // The wide layout gives the list what the header pane leaves.
      maxWidth: wide
          ? math.min(width, _maxContentWidth) - _headerPaneWidth
          : width,
    );
    final l10n = context.l10n;
    final theme = Theme.of(context);

    final Widget trackSliver;
    if (vm == null) {
      trackSliver = SliverList.builder(
        itemCount: 10,
        itemBuilder: (_, _) => TrackRow.skeleton(columns: columns),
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
      trackSliver = SliverFillRemaining(
        hasScrollBody: false,
        child: MessageView(
          icon: Icons.search_off_rounded,
          title: l10n.noResultsTitle,
          // Without a query only the new-only filter can empty the list.
          message: query.isEmpty
              ? l10n.filterNewOnly
              : l10n.noResultsMessage(query),
          action: FilledButton.tonal(
            onPressed: _clearFilters,
            child: Text(l10n.clearSearch),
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

    final toolbar = vm == null || tracks.isEmpty
        ? null
        : _ListToolbar(
            vm: vm,
            controller: _search,
            focusNode: _searchFocus,
            onClear: _clearSearch,
          );

    Widget withRefresh(Widget child) => widget.onRefresh == null
        ? child
        : RefreshIndicator(onRefresh: widget.onRefresh!, child: child);

    final header = _Header(
      playlist: playlist,
      coverImage: widget.coverImage,
      titleKey: _titleKey,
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
                backgroundColor: playlist == null
                    ? null
                    : Color.alphaBlend(
                        _headerTint(theme.colorScheme),
                        theme.colorScheme.surface,
                      ),
                title: AnimatedOpacity(
                  opacity: _showTitle ? 1 : 0,
                  duration: Motion.short,
                  curve: Motion.standard,
                  child: Text(playlist?.name ?? ''),
                ),
                actions: widget.actions,
              ),
              SliverToBoxAdapter(
                child: KeyedSubtree(key: _headerKey, child: header.centered()),
              ),
              if (toolbar != null) SliverToBoxAdapter(child: toolbar),
              trackSliver,
              const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
            ]),
          ),
        ),
      );
    }

    return _withShortcuts(
      Scaffold(
        appBar: AppBar(actions: widget.actions),
        body: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _headerPaneWidth,
                  child: SingleChildScrollView(child: header),
                ),
                Expanded(
                  child: withRefresh(
                    _trackScrollView([
                      if (toolbar != null) SliverToBoxAdapter(child: toolbar),
                      if (vm == null || tracks.isNotEmpty)
                        PinnedHeaderSliver(
                          child: ColoredBox(
                            color: theme.colorScheme.surface,
                            child: ColumnHeader(columns: columns),
                          ),
                        ),
                      trackSliver,
                      const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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

  final PlaylistViewModel vm;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onClear;

  String _label(AppLocalizations l10n, TrackSort sort) => switch (sort) {
    TrackSort.position =>
      vm.playlist?.isChart == true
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
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: vm.setQuery,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.searchLabel,
                hintText: l10n.searchHint,
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: vm.query.isEmpty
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
          const SizedBox(width: 4),
          if (vm.hasNewTracks || vm.newOnly)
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
            initialValue: vm.sort,
            onSelected: vm.setSort,
            itemBuilder: (_) => [
              for (final sort in TrackSort.values)
                CheckedPopupMenuItem(
                  value: sort,
                  checked: sort == vm.sort,
                  child: Text(_label(l10n, sort)),
                ),
            ],
          ),
          IconButton(
            // Tooltip names the action the tap performs, not the current state.
            tooltip: vm.ascending
                ? l10n.sortSwitchToDescending
                : l10n.sortSwitchToAscending,
            onPressed: () => vm.setAscending(!vm.ascending),
            icon: Icon(
              vm.ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.playlist,
    required this.coverImage,
    this.titleKey,
    this.isCentered = false,
  });

  final Playlist? playlist;
  final ImageProvider? coverImage;
  final Key? titleKey;
  final bool isCentered;

  _Header centered() => _Header(
    playlist: playlist,
    coverImage: coverImage,
    titleKey: titleKey,
    isCentered: true,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final p = playlist;
    final coverSize = isCentered
        ? (MediaQuery.sizeOf(context).width * 0.6).clamp(160.0, 240.0)
        : 296.0;
    final align = isCentered ? TextAlign.center : TextAlign.start;
    final cross = isCentered
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;

    final List<Widget> children;
    if (p == null) {
      children = [
        SkeletonBox(width: coverSize, height: coverSize, radius: 16),
        const SizedBox(height: 24),
        const SkeletonBox(width: 220, height: 28),
        const SizedBox(height: 12),
        const SkeletonBox(width: 120, height: 16),
        const SizedBox(height: 12),
        const SkeletonBox(width: 260, height: 14),
      ];
    } else {
      final description = l10n.descriptionOf(p);
      final total = p.totalDuration;
      children = [
        DecoratedBox(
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
          // Reduced motion: no flight, the cover just appears with the page.
          child: HeroMode(
            enabled: !reduceMotion(context),
            child: Hero(
              tag: playlistCoverHeroTag(p.link),
              child: Cover(
                url: p.coverUrl,
                image: coverImage,
                size: coverSize,
                radius: 16,
                semanticLabel: l10n.coverOf(p.name),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            p.name,
            key: titleKey,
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
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: align,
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
    }

    final content = Padding(
      padding: isCentered
          ? const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 24)
          : const EdgeInsetsDirectional.fromSTEB(20, 16, 24, 32),
      child: Column(crossAxisAlignment: cross, children: children),
    );
    final Decoration? backdrop = p == null
        ? null
        : BoxDecoration(
            gradient: _headerGradient(scheme),
            // The wide pane is a card; the phone header runs edge to edge
            // and continues the tinted app bar.
            borderRadius: isCentered ? null : BorderRadius.circular(28),
          );
    final tinted = backdrop == null
        ? content
        : DecoratedBox(decoration: backdrop, child: content);
    if (isCentered) return tinted;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 0, 12),
      child: tinted,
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
