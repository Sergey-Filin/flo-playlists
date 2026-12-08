import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chart_menu.dart';
import '../data/flo_link.dart';
import '../data/history_store.dart';
import '../l10n/app_localizations.dart';
import 'common.dart';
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
                  if (store != null && store.favorites.isNotEmpty) ...[
                    const SizedBox(height: 32),
                    _SavedSection(
                      title: l10n.favoritesTitle,
                      entries: store.favorites,
                      store: store,
                      onOpen: _openSaved,
                    ),
                  ],
                  if (store != null && store.history.isNotEmpty) ...[
                    const SizedBox(height: 32),
                    _SavedSection(
                      title: l10n.historyTitle,
                      entries: store.history,
                      store: store,
                      onOpen: _openSaved,
                      isHistory: true,
                    ),
                  ],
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
                      for (final e in _Example.values)
                        ActionChip(
                          avatar: const Icon(Icons.play_circle_outline_rounded),
                          label: Text(e.label(l10n)),
                          onPressed: () => _openExample(e),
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
          for (final chart in charts)
            ActionChip(
              avatar: const Icon(Icons.leaderboard_rounded),
              label: Text(chart.name),
              onPressed: () => onOpen(chart),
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

/// Favorites or recent links: a header and one row per entry with a cover,
/// the name, a star toggle and, for history, a remove button.
class _SavedSection extends StatelessWidget {
  const _SavedSection({
    required this.title,
    required this.entries,
    required this.store,
    required this.onOpen,
    this.isHistory = false,
  });

  final String title;
  final List<HistoryEntry> entries;
  final HistoryStore store;
  final ValueChanged<HistoryEntry> onOpen;
  final bool isHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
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
        for (final entry in entries)
          ListTile(
            key: ValueKey((isHistory, entry.link)),
            contentPadding: EdgeInsets.zero,
            leading: Cover(url: entry.coverUrl, size: 40),
            title: Text(
              entry.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => onOpen(entry),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FavoriteButton(store: store, entry: entry),
                if (isHistory)
                  IconButton(
                    tooltip: l10n.removeFromHistory,
                    onPressed: () => store.removeFromHistory(entry.link),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.store, required this.entry});

  final HistoryStore store;
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final starred = store.isFavorite(entry.link);
    return IconButton(
      tooltip: starred ? l10n.removeFavorite : l10n.addFavorite,
      isSelected: starred,
      onPressed: () => store.toggleFavorite(entry),
      icon: const Icon(Icons.star_border_rounded),
      selectedIcon: const Icon(Icons.star_rounded),
    );
  }
}
