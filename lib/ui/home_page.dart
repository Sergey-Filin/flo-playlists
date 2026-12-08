import 'dart:async';

import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/home_sections.dart';
import 'package:flo_playlists/ui/language_menu.dart';
import 'package:flo_playlists/ui/motion.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
    required HistoryStore store,
    required super.child,
    super.key,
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

  _Example(this.url);
  final String url;

  String label(AppLocalizations l10n) => switch (this) {
    balladChart => l10n.exampleBalladChart,
    floChart => l10n.exampleFloChart,
    winterPlaylist => l10n.exampleWinterPlaylist,
  };
}

// Compact height, from "Use window size classes" on developer.android.com:
// below 480 dp tall (phones in landscape) the header steps down. Width
// breakpoints are the shared ones in common.dart.
const _compactHeight = 480.0;

/// Widest the two-pane layout grows. Past it the panes stay put and the
/// margins take the rest, so lines and rows stay readable on a 1920 screen.
const _twoPaneMaxWidth = 1120.0;

/// Widest the single column grows.
const _columnMaxWidth = 560.0;

/// A "Clear history" waiting out its undo snack bar. The rows are hidden at
/// once and leave the store only when the snack bar closes without undo.
class _PendingClear {
  _PendingClear(this.store, Iterable<HistoryEntry> entries)
    : _openedAt = {for (final e in entries) e.link: e.openedAt};

  final HistoryStore store;
  final Map<FloLink, DateTime> _openedAt;
  bool settled = false;

  /// Whether [entry] was cleared. A link opened again after the clear has a
  /// new time and is not.
  bool covers(HistoryEntry entry) => _openedAt[entry.link] == entry.openedAt;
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

  _PendingClear? _pendingClear;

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
      if (source != null) unawaited(_loadCharts());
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
    } on Object {
      // Any failure gets the same short message and a retry button.
      if (!mounted || request != _chartsRequest) return;
      setState(() => _chartsFailed = true);
    }
  }

  @override
  void dispose() {
    // The snack bar may outlive the page; the clear goes through now.
    if (_pendingClear case final pending?) {
      _pendingClear = null;
      _commitClear(pending);
    }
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
    final String? text;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      text = data?.text?.trim();
    } on Object {
      // Browsers throw when the user denies or dismisses clipboard access.
      if (mounted) showSnack(context, l10n.clipboardPasteFailed);
      return;
    }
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

  /// History rows still on screen: the store's list minus a pending clear.
  List<HistoryEntry> _visibleHistory(HistoryStore store) {
    final pending = _pendingClear;
    if (pending == null) return store.history;
    return [
      for (final e in store.history)
        if (!pending.covers(e)) e,
    ];
  }

  /// Hides the history at once and offers undo. The store forgets the
  /// entries when the snack bar closes any other way.
  void _clearHistory(HistoryStore store) {
    final l10n = context.l10n;
    if (_pendingClear case final previous?) _commitClear(previous);
    final pending = _PendingClear(store, store.history);
    setState(() => _pendingClear = pending);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    unawaited(
      messenger
          .showSnackBar(
            SnackBar(
              content: Text(l10n.historyCleared),
              // An action keeps a snack bar up until dismissed by default;
              // this one times out, and the clear goes through.
              persist: false,
              action: SnackBarAction(
                label: l10n.undo,
                onPressed: () => _undoClear(pending),
              ),
            ),
          )
          .closed
          .then((_) => _commitClear(pending)),
    );
  }

  void _undoClear(_PendingClear pending) {
    if (pending.settled) return;
    pending.settled = true;
    if (mounted && _pendingClear == pending) {
      setState(() => _pendingClear = null);
    }
  }

  void _commitClear(_PendingClear pending) {
    if (pending.settled) return;
    pending.settled = true;
    // Only the hidden entries go: a link opened while the snack bar was up
    // stays in the history.
    final store = pending.store;
    for (final e in store.history.where(pending.covers).toList()) {
      unawaited(store.removeFromHistory(e.link));
    }
    if (_pendingClear != pending) return;
    // The store drops the rows in a microtask, before the next frame
    // builds, so they do not flash back when the filter goes.
    if (mounted) setState(() => _pendingClear = null);
  }

  @override
  Widget build(BuildContext context) {
    final store = HistoryScope.maybeOf(context);
    final history = store == null
        ? const <HistoryEntry>[]
        : _visibleHistory(store);
    final hasSaved =
        store != null && (store.favorites.isNotEmpty || history.isNotEmpty);
    final hasLanguage = LanguageScope.maybeOf(context) != null;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final shortHeight = constraints.maxHeight < _compactHeight;
            final twoPane = width >= wideLayoutBreakpoint && hasSaved;
            final horizontal = width < mediumLayoutBreakpoint ? 16.0 : 24.0;
            final vertical = shortHeight ? 16.0 : 32.0;
            // The language button sits in its own row at the top end, above
            // the header in one column and above both panes in two, so it
            // never covers a section title. The row takes most of the top
            // padding.
            final padding = EdgeInsets.fromLTRB(
              horizontal,
              hasLanguage ? 8 : vertical,
              horizontal,
              vertical,
            );

            final header = _Header(compact: shortHeight);
            final linkForm = _linkForm(context);
            final saved = store == null
                ? const <Widget>[]
                : _savedSections(context, store, history, first: !twoPane);
            final discover = _discover(context);

            final Widget content;
            if (twoPane) {
              content = ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _twoPaneMaxWidth),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [header, linkForm, ...discover],
                      ),
                    ),
                    const SizedBox(width: 48),
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: saved,
                      ),
                    ),
                  ],
                ),
              );
            } else {
              content = ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _columnMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [header, linkForm, ...saved, ...discover],
                ),
              );
            }

            return Center(
              child: SingleChildScrollView(
                padding: padding,
                child: hasLanguage
                    ? Column(
                        children: [
                          const Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: LanguageButton(),
                          ),
                          content,
                        ],
                      )
                    : content,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _linkForm(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
            // Between the paste and prefix icons the label gets cut off on a
            // phone with large text; on the border it is scaled down and
            // spans the whole field. The example link can wrap below it.
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hintText: l10n.linkFieldHint,
            hintMaxLines: 4,
            errorText: _error,
            errorMaxLines: 3,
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
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text(
            keepKoreanWords(l10n.showTracks),
            semanticsLabel: l10n.showTracks,
          ),
        ),
      ],
    );
  }

  /// Favorites and recent links. [first] says whether they open the column
  /// (side pane) or follow the link form, which sets the gap above.
  List<Widget> _savedSections(
    BuildContext context,
    HistoryStore store,
    List<HistoryEntry> history, {
    required bool first,
  }) {
    final l10n = context.l10n;
    final gap = EdgeInsets.only(top: first ? 32 : 0);
    final favorites = store.favorites;
    return [
      HomeSavedSlot(
        child: favorites.isNotEmpty
            ? Padding(
                key: const ValueKey('favorites'),
                padding: gap,
                child: HomeSavedSection(
                  title: l10n.favoritesTitle,
                  entries: favorites,
                  store: store,
                  onOpen: _openSaved,
                ),
              )
            : const SizedBox.shrink(key: ValueKey('no-favorites')),
      ),
      HomeSavedSlot(
        child: history.isNotEmpty
            ? Padding(
                key: const ValueKey('history'),
                padding: favorites.isNotEmpty || first
                    ? const EdgeInsets.only(top: 32)
                    : EdgeInsets.zero,
                child: HomeSavedSection(
                  title: l10n.historyTitle,
                  entries: history,
                  store: store,
                  onOpen: _openSaved,
                  onClear: () => _clearHistory(store),
                  isHistory: true,
                  staggerOffset: favorites.length,
                ),
              )
            : const SizedBox.shrink(key: ValueKey('no-history')),
      ),
    ];
  }

  /// Example links and FLO's chart list.
  List<Widget> _discover(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return [
      const SizedBox(height: 40),
      Semantics(
        header: true,
        child: Text(
          keepKoreanWords(l10n.examplesTitle),
          semanticsLabel: l10n.examplesTitle,
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, e) in _Example.values.indexed)
            Entrance(
              delay: Motion.staggerDelay(i),
              child: ActionChip(
                avatar: const Icon(Icons.play_circle_outline_rounded),
                // The avatar box is square to the label height by default,
                // so a wrapped label would widen it and squeeze itself.
                avatarBoxConstraints: const BoxConstraints.tightFor(width: 18),
                // Chips default to one unwrapped line, which cuts long
                // labels on narrow screens with large text. Let them wrap.
                label: Text(
                  keepKoreanWords(e.label(l10n)),
                  semanticsLabel: e.label(l10n),
                  softWrap: true,
                  maxLines: 4,
                ),
                onPressed: () => _openExample(e),
              ),
            ),
        ],
      ),
      if (_chartSource != null) ...[
        const SizedBox(height: 32),
        HomeChartsSection(
          charts: _charts,
          failed: _chartsFailed,
          onRetry: _loadCharts,
          onOpen: (chart) {
            _focus.unfocus();
            context.go(chart.link.appPath);
          },
        ),
      ],
    ];
  }
}

/// App mark, title and one line on what to paste. On a short window (a
/// phone in landscape) the mark goes and the type steps down, so the link
/// field is on screen without scrolling.
class _Header extends StatelessWidget {
  const _Header({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final titleStyle = compact
        ? theme.textTheme.titleLarge
        : theme.textTheme.headlineMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) ...[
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
        ],
        Semantics(
          header: true,
          child: Text(
            keepKoreanWords(l10n.appTitle),
            semanticsLabel: l10n.appTitle,
            style: titleStyle?.copyWith(fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
        ),
        SizedBox(height: compact ? 4 : 8),
        Text(
          keepKoreanWords(l10n.homeIntro),
          semanticsLabel: l10n.homeIntro,
          style:
              (compact ? theme.textTheme.bodyMedium : theme.textTheme.bodyLarge)
                  ?.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: compact ? 16 : 32),
      ],
    );
  }
}
