import 'package:animations/animations.dart';
import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/history_store.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/hero_tags.dart';
import 'package:flo_playlists/ui/motion.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:material_ui/material_ui.dart';

/// FLO's chart list as chips, or a spinner while loading, or an error with a
/// retry button.
class HomeChartsSection extends StatelessWidget {
  const HomeChartsSection({
    super.key,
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
        key: const ValueKey('failed'),
        children: [
          Text(
            keepKoreanWords(l10n.chartsLoadFailed),
            semanticsLabel: l10n.chartsLoadFailed,
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.error),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(
              keepKoreanWords(l10n.tryAgain),
              semanticsLabel: l10n.tryAgain,
            ),
          ),
        ],
      );
    } else if (charts == null) {
      body = const Center(
        key: ValueKey('loading'),
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    } else {
      body = Wrap(
        key: const ValueKey('charts'),
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, chart) in charts.indexed)
            Entrance(
              delay: Motion.staggerDelay(i),
              child: ActionChip(
                avatar: const Icon(Icons.leaderboard_rounded),
                // Same wrapping setup as the example chips on the home page.
                avatarBoxConstraints: const BoxConstraints.tightFor(width: 18),
                label: Text(
                  keepKoreanWords(chart.name),
                  semanticsLabel: chart.name,
                  softWrap: true,
                  maxLines: 4,
                ),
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
            keepKoreanWords(l10n.chartsTitle),
            semanticsLabel: l10n.chartsTitle,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        // Spinner, error and chips replace one another: fade through, so
        // the old state is gone before the new one arrives. Under reduced
        // motion the swap is instant.
        PageTransitionSwitcher(
          duration: reduceMotion(context) ? Duration.zero : Motion.medium,
          transitionBuilder: (child, animation, secondaryAnimation) =>
              FadeThroughTransition(
                animation: animation,
                secondaryAnimation: secondaryAnimation,
                // No backdrop: the default canvas fill would paint a box
                // over the page background.
                fillColor: Colors.transparent,
                child: child,
              ),
          child: body,
        ),
      ],
    );
  }
}

/// Grows a saved section in when it gets its first entry and shrinks it
/// out when the last one goes. The outgoing section's covers drop out of
/// hero flights, so a cover never has two heroes with one tag.
class HomeSavedSlot extends StatelessWidget {
  const HomeSavedSlot({super.key, required this.child});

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
          if (current != null) HeroMode(key: current.key, child: current),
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
class HomeSavedSection extends StatefulWidget {
  const HomeSavedSection({
    super.key,
    required this.title,
    required this.entries,
    required this.store,
    required this.onOpen,
    this.onClear,
    this.isHistory = false,
    this.staggerOffset = 0,
  });

  final String title;

  /// Shown as a "Clear history" button in the header when set.
  final VoidCallback? onClear;
  final List<HistoryEntry> entries;
  final HistoryStore store;
  final ValueChanged<HistoryEntry> onOpen;
  final bool isHistory;

  /// Stagger index of the first row, to follow the rows of a section above.
  final int staggerOffset;

  @override
  State<HomeSavedSection> createState() => _HomeSavedSectionState();
}

class _HomeSavedSectionState extends State<HomeSavedSection> {
  late List<_SavedRow> _rows = [for (final e in widget.entries) _SavedRow(e)];

  @override
  void didUpdateWidget(HomeSavedSection oldWidget) {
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
        // Heading and the clear button share a line while both fit; under
        // large text the button drops below instead of squeezing the
        // heading into a mid-word break.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(
                keepKoreanWords(widget.title),
                semanticsLabel: widget.title,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (widget.onClear case final onClear?)
              TextButton(
                onPressed: onClear,
                child: Text(
                  keepKoreanWords(l10n.clearHistory),
                  semanticsLabel: l10n.clearHistory,
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (final (i, row) in _rows.indexed)
          Entrance(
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
                keepKoreanWords(row.entry.name),
                semanticsLabel: row.entry.name,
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
        switchInCurve: Motion.enter,
        switchOutCurve: Motion.exit,
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: animation,
          child: RotationTransition(
            turns: Tween<double>(begin: -0.1, end: 0).animate(animation),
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
