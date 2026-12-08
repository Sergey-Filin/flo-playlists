import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chart_menu.dart';
import '../data/flo_link.dart';
import '../data/history_store.dart';
import '../l10n/app_localizations.dart';
import 'common.dart';
import 'hero_tags.dart';
import 'motion.dart';
import 'strings.dart';

/// Gives [HomePage] the source of its chart list. Without a scope the home
/// screen shows no chart section.
class ChartMenuScope extends InheritedWidget {
  const ChartMenuScope({super.key, required this.source, required super.child});

  final ChartMenuSource source;

  static ChartMenuSource? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChartMenuScope>()?.source;

  @override
  bool updateShouldNotify(ChartMenuScope oldWidget) =>
      source != oldWidget.source;
}

/// Gives [HomePage] the recent and favorite lists. Rebuilds dependents
/// whenever the store changes. Without a scope those sections are hidden.
class HistoryScope extends InheritedNotifier<HistoryStore> {
  const HistoryScope({
    super.key,
    required HistoryStore store,
    required super.child,
  }) : super(notifier: store);

  static HistoryStore? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HistoryScope>()?.notifier;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

enum _Example {
  balladChart('https://www.music-flo.com/detail/chart/3550'),
  floChart('https://www.music-flo.com/detail/chart/1'),
  winterPlaylist('https://www.music-flo.com/detail/channel/51438');

  const _Example(this.url);
  final String url;

  String label(AppLocalizations l10n) => switch (this) {
    balladChart => l10n.exampleBalladChart,
    floChart => l10n.exampleFloChart,
    winterPlaylist => l10n.exampleWinterPlaylist,
  };
}

class _HomePageState extends State<HomePage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  String _text = '';

  ChartMenuSource? _chartSource;
  List<ChartMenuItem>? _charts;
  bool _chartsFailed = false;
  // Ignores answers from a source that was replaced or a superseded retry.
  int _chartsRequest = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final source = ChartMenuScope.maybeOf(context);
    if (source != _chartSource) {
      _chartSource = source;
      _charts = null;
      _chartsFailed = false;
      if (source != null) _loadCharts();
    }
  }

  Future<void> _loadCharts() async {
    final source = _chartSource;
    if (source == null) return;
    final request = ++_chartsRequest;
    if (_chartsFailed) setState(() => _chartsFailed = false);
    try {
      final charts = await source.fetchChartMenu();
      if (!mounted || request != _chartsRequest) return;
      setState(() => _charts = charts);
    } catch (_) {
      // Any failure gets the same short message and a retry button.
      if (!mounted || request != _chartsRequest) return;
      setState(() => _chartsFailed = true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  // The controller also fires on cursor and selection moves, so rebuild only
  // when something visible changes.
  void _onTextChanged() {
    final text = _controller.text;
    if (text == _text) return;
    final hadText = _text.isNotEmpty;
    _text = text;
    if (_error == null && hadText == text.isNotEmpty) return;
    setState(() {
      // Clear the error once the user edits, show it again on submit.
      _error = null;
    });
  }

  Future<void> _paste() async {
    final l10n = context.l10n;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      showSnack(context, l10n.clipboardEmpty);
      return;
    }
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    // A pasted link opens right away, saving a tap.
    if (FloLink.extract(text) != null) _submit();
  }

  void _submit() {
    final l10n = context.l10n;
    final text = _controller.text.trim();
    final link = FloLink.extract(text);
    if (link == null) {
      setState(() {
        _error = text.isEmpty ? l10n.errorEmptyLink : l10n.errorInvalidLink;
      });
      _focus.requestFocus();
      return;
    }
    _focus.unfocus();
    context.go(link.appPath);
  }

  void _openSaved(HistoryEntry entry) {
    _focus.unfocus();
    context.go(entry.link.appPath);
  }

  void _openExample(_Example e) {
    _controller.text = e.url;
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final store = HistoryScope.maybeOf(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        Icons.queue_music_rounded,
                        size: 40,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.appTitle,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.homeIntro,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _controller,
                    focusNode: _focus,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: l10n.linkFieldLabel,
                      hintText: l10n.linkFieldHint,
                      errorText: _error,
                      prefixIcon: const Icon(Icons.link_rounded),
                      border: const OutlineInputBorder(),
                      suffixIcon: _text.isNotEmpty
                          ? IconButton(
                              tooltip: l10n.clearTooltip,
                              onPressed: _controller.clear,
                              icon: const Icon(Icons.close_rounded),
                            )
                          : IconButton(
                              tooltip: l10n.pasteTooltip,
                              onPressed: _paste,
                              icon: const Icon(Icons.content_paste_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(l10n.showTracks),
                  ),
                  _SavedSlot(
                    child: store != null && store.favorites.isNotEmpty
                        ? Padding(
                            key: const ValueKey('favorites'),
                            padding: const EdgeInsets.only(top: 32),
                            child: _SavedSection(
                              title: l10n.favoritesTitle,
                              entries: store.favorites,
                              store: store,
                              onOpen: _openSaved,
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('no-favorites')),
                  ),
                  _SavedSlot(
                    child: store != null && store.history.isNotEmpty
                        ? Padding(
                            key: const ValueKey('history'),
                            padding: const EdgeInsets.only(top: 32),
                            child: _SavedSection(
                              title: l10n.historyTitle,
                              entries: store.history,
                              store: store,
                              onOpen: _openSaved,
                              isHistory: true,
                              staggerOffset: store.favorites.length,
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('no-history')),
                  ),
                  const SizedBox(height: 40),
                  Text(
                    l10n.examplesTitle,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (i, e) in _Example.values.indexed)
                        _Entrance(
                          delay: Motion.staggerDelay(i),
                          child: ActionChip(
                            avatar: const Icon(
                              Icons.play_circle_outline_rounded,
                            ),
                            label: Text(e.label(l10n)),
                            onPressed: () => _openExample(e),
                          ),
                        ),
                    ],
                  ),
                  if (_chartSource != null) ...[
                    const SizedBox(height: 32),
                    _ChartsSection(
                      charts: _charts,
                      failed: _chartsFailed,
                      onRetry: _loadCharts,
                      onOpen: (chart) {
                        _focus.unfocus();
                        context.go(chart.link.appPath);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// FLO's chart list as chips, or a spinner while loading, or an error with a
/// retry button.
class _ChartsSection extends StatelessWidget {
  const _ChartsSection({
    required this.charts,
    required this.failed,
    required this.onRetry,
    required this.onOpen,
  });

  final List<ChartMenuItem>? charts;
  final bool failed;
  final VoidCallback onRetry;
  final ValueChanged<ChartMenuItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final charts = this.charts;

    final Widget body;
    if (failed) {
      body = Column(
        children: [
          Text(
            l10n.chartsLoadFailed,
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.error),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l10n.tryAgain),
          ),
        ],
      );
    } else if (charts == null) {
      body = const Center(
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    } else {
      body = Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, chart) in charts.indexed)
            _Entrance(
              delay: Motion.staggerDelay(i),
              child: ActionChip(
                avatar: const Icon(Icons.leaderboard_rounded),
                label: Text(chart.name),
                onPressed: () => onOpen(chart),
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.chartsTitle,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        body,
      ],
    );
  }
}

/// Fades and slides [child] in once, after [delay]. With [grow] it opens
/// up from zero height instead of sliding, for rows added later. Once
/// [leaving] turns true it shrinks and fades out, then calls [onGone].
/// Under reduced motion it shows and hides at once.
class _Entrance extends StatefulWidget {
  const _Entrance({
    super.key,
    this.delay = Duration.zero,
    this.grow = false,
    this.leaving = false,
    this.onGone,
    required this.child,
  });

  final Duration delay;
  final bool grow;
  final bool leaving;
  final VoidCallback? onGone;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  static const _slide = 12.0;

  late final AnimationController _controller;
  late final CurvedAnimation _animation;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final total = widget.delay + Motion.medium;
    _controller = AnimationController(
      vsync: this,
      duration: total,
      reverseDuration: Motion.mediumExit,
    )..addStatusListener(_onStatus);
    final start = widget.delay.inMicroseconds / total.inMicroseconds;
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1, curve: Motion.enter),
      reverseCurve: Motion.exit,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      if (!widget.leaving) _controller.value = 1;
    } else if (!_started) {
      _controller.forward();
    }
    _started = true;
  }

  @override
  void didUpdateWidget(_Entrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving == oldWidget.leaving) return;
    if (reduceMotion(context)) {
      _controller.value = widget.leaving ? 0 : 1;
    } else if (widget.leaving) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed && widget.leaving) widget.onGone?.call();
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resize = widget.grow || widget.leaving;
    final slide = !resize;
    return SizeTransition(
      sizeFactor: resize ? _animation : kAlwaysCompleteAnimation,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _animation,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, slide ? (1 - _animation.value) * _slide : 0),
            child: child,
          ),
          child: IgnorePointer(
            ignoring: widget.leaving,
            child: ExcludeSemantics(
              excluding: widget.leaving,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Grows a saved section in when it gets its first entry and shrinks it
/// out when the last one goes. The outgoing section's covers drop out of
/// hero flights, so a cover never has two heroes with one tag.
class _SavedSlot extends StatelessWidget {
  const _SavedSlot({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : Motion.medium,
      reverseDuration: reduce ? Duration.zero : Motion.mediumExit,
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: animation, child: child),
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [
          for (final child in previous)
            HeroMode(key: child.key, enabled: false, child: child),
          if (current != null)
            HeroMode(key: current.key, enabled: true, child: current),
        ],
      ),
      child: child,
    );
  }
}

class _SavedRow {
  const _SavedRow(this.entry, {this.inserted = false, this.leaving = false});

  final HistoryEntry entry;
  final bool inserted;
  final bool leaving;
}

/// Favorites or recent links: a header and one row per entry with a cover,
/// the name, a star toggle and, for history, a remove button. Rows stagger
/// in on the first build; later ones grow in, removed ones shrink out.
class _SavedSection extends StatefulWidget {
  const _SavedSection({
    required this.title,
    required this.entries,
    required this.store,
    required this.onOpen,
    this.isHistory = false,
    this.staggerOffset = 0,
  });

  final String title;
  final List<HistoryEntry> entries;
  final HistoryStore store;
  final ValueChanged<HistoryEntry> onOpen;
  final bool isHistory;

  /// Stagger index of the first row, to follow the rows of a section above.
  final int staggerOffset;

  @override
  State<_SavedSection> createState() => _SavedSectionState();
}

class _SavedSectionState extends State<_SavedSection> {
  late List<_SavedRow> _rows = [for (final e in widget.entries) _SavedRow(e)];

  @override
  void didUpdateWidget(_SavedSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.entries, oldWidget.entries)) return;
    final shown = {for (final r in _rows) r.entry.link};
    final kept = {for (final e in widget.entries) e.link};
    final rows = [
      for (final e in widget.entries)
        _SavedRow(e, inserted: !shown.contains(e.link)),
    ];
    if (!reduceMotion(context)) {
      // Keep removed rows in place until their exit finishes: each goes
      // right after the nearest row above it that is still there.
      for (var i = 0; i < _rows.length; i++) {
        final old = _rows[i];
        if (kept.contains(old.entry.link)) continue;
        var at = 0;
        for (var j = i - 1; j >= 0; j--) {
          final link = _rows[j].entry.link;
          final index = rows.indexWhere((r) => r.entry.link == link);
          if (index >= 0) {
            at = index + 1;
            break;
          }
        }
        rows.insert(at, _SavedRow(old.entry, leaving: true));
      }
    }
    _rows = rows;
  }

  void _drop(FloLink link) {
    if (!mounted) return;
    setState(() {
      _rows = [
        for (final r in _rows)
          if (!(r.leaving && r.entry.link == link)) r,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final store = widget.store;
    final isHistory = widget.isHistory;
    final heroes = !reduceMotion(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  widget.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            if (isHistory)
              TextButton(
                onPressed: store.clearHistory,
                child: Text(l10n.clearHistory),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (final (i, row) in _rows.indexed)
          _Entrance(
            key: ValueKey((isHistory, row.entry.link)),
            delay: row.inserted
                ? Duration.zero
                : Motion.staggerDelay(widget.staggerOffset + i),
            grow: row.inserted,
            leaving: row.leaving,
            onGone: () => _drop(row.entry.link),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: HeroMode(
                // A favorite's cover flies from the Favorites row only,
                // so one route never holds two heroes with the same tag.
                enabled:
                    heroes &&
                    !row.leaving &&
                    !(isHistory && store.isFavorite(row.entry.link)),
                child: Hero(
                  tag: playlistCoverHeroTag(row.entry.link),
                  child: Cover(url: row.entry.coverUrl, size: 40),
                ),
              ),
              title: Text(
                row.entry.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => widget.onOpen(row.entry),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _FavoriteButton(store: store, entry: row.entry),
                  if (isHistory)
                    IconButton(
                      tooltip: l10n.removeFromHistory,
                      onPressed: () => store.removeFromHistory(row.entry.link),
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Star toggle. The icon pops in with a small scale and turn when it
/// flips; under reduced motion it swaps at once.
class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.store, required this.entry});

  final HistoryStore store;
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final starred = store.isFavorite(entry.link);
    final reduce = reduceMotion(context);
    return IconButton(
      tooltip: starred ? l10n.removeFavorite : l10n.addFavorite,
      isSelected: starred,
      onPressed: () => store.toggleFavorite(entry),
      icon: AnimatedSwitcher(
        duration: reduce ? Duration.zero : Motion.medium,
        reverseDuration: reduce ? Duration.zero : Motion.shortExit,
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Motion.exit,
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: animation,
          child: RotationTransition(
            turns: Tween(begin: -0.1, end: 0.0).animate(animation),
            child: child,
          ),
        ),
        child: Icon(
          starred ? Icons.star_rounded : Icons.star_border_rounded,
          key: ValueKey(starred),
        ),
      ),
    );
  }
}
