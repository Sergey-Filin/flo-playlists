import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'common.dart';
import 'motion.dart';
import 'strings.dart';
import 'track_details_sheet.dart';

/// [key] with the platform's main shortcut modifier: Cmd on Apple
/// platforms, Ctrl elsewhere.
SingleActivator primaryShortcut(BuildContext context, LogicalKeyboardKey key) {
  final apple = switch (Theme.of(context).platform) {
    TargetPlatform.macOS || TargetPlatform.iOS => true,
    _ => false,
  };
  return SingleActivator(key, control: !apple, meta: apple);
}

/// Column geometry shared by the column header and every track row, so the
/// two always line up. Text column widths are measured with the current
/// [TextScaler], which keeps numbers and durations on one line at any
/// text size. When large text leaves too little room for titles, the
/// duration moves under the title and then the cover is dropped.
class TrackColumns {
  const TrackColumns._({
    required this.wide,
    required this.numberWidth,
    required this.durationWidth,
    this.durationInline = false,
    this.showCover = true,
  });

  static const numberGap = 8.0;
  static const coverGap = 16.0;
  static const columnGap = 16.0;
  static const titleFlex = 5;
  static const albumFlex = 3;
  static const rankIconSize = 14.0;

  final bool wide;
  final double numberWidth;
  final double durationWidth;

  /// Duration shown as a line under the title instead of its own column.
  final bool durationInline;
  final bool showCover;

  double get start => wide ? 16 : 8;
  double get end => wide ? 24 : 16;
  double get coverSize => wide ? 40 : 48;

  /// Width from the number column's start edge to the title.
  double get titleOffset =>
      numberWidth + numberGap + (showCover ? coverSize + coverGap : 0);
  EdgeInsetsDirectional get padding =>
      EdgeInsetsDirectional.only(start: start, end: end);

  static TextStyle? numberStyle(ThemeData theme) =>
      theme.textTheme.titleSmall?.copyWith(fontFeatures: tabularFigures);

  static TextStyle? durationStyle(ThemeData theme) =>
      theme.textTheme.bodyMedium?.copyWith(fontFeatures: tabularFigures);

  static TextStyle? rankStyle(ThemeData theme) => theme.textTheme.labelSmall
      ?.copyWith(fontWeight: FontWeight.w700, fontFeatures: tabularFigures);

  /// How many times [TrackColumns.measure] ran; lets tests check that
  /// [TrackColumnsCache] skips the text layout.
  @visibleForTesting
  static int debugMeasureCount = 0;

  /// Measures the widest number, rank badge and duration in [tracks] for a
  /// list that is [maxWidth] wide.
  ///
  /// Lays out a few text painters per track; use [TrackColumnsCache] in
  /// widgets that rebuild often.
  factory TrackColumns.measure(
    BuildContext context, {
    required bool wide,
    required List<Track> tracks,
    required double maxWidth,
  }) {
    debugMeasureCount++;
    final theme = Theme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    double width(String text, TextStyle? style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w.ceilToDouble();
    }

    // '8' is the widest digit in most fonts; tabular figures make them equal.
    String widest(String s) => s.replaceAll(RegExp(r'\d'), '8');

    final count = math.max(tracks.length, 10);
    var number = width(widest('$count'), numberStyle(theme));

    final badgeStyle = rankStyle(theme);
    for (final t in tracks) {
      final rank = t.rank;
      if (rank == null) continue;
      final label = width(widest(rank.placesLabel), badgeStyle);
      final w = switch (rank.trend) {
        RankTrend.up || RankTrend.down => rankIconSize + label,
        RankTrend.same => width('-', badgeStyle),
        RankTrend.isNew => width(context.l10n.rankNew, badgeStyle) + 8,
        RankTrend.rising => 8 + rankIconSize + (rank.places > 0 ? label : 0),
      };
      number = math.max(number, w);
    }

    var duration = width('8:88', durationStyle(theme));
    for (final t in tracks) {
      if (t.duration == null) continue;
      duration = math.max(
        duration,
        width(widest(formatTrackDuration(t.duration!)), durationStyle(theme)),
      );
    }

    var columns = TrackColumns._(
      wide: wide,
      // A little slack against rounding in the final layout.
      numberWidth: math.max(36, number + 4),
      durationWidth: math.max(48, duration + 4),
    );

    // Room left for the title (and album) with every column in place.
    final minTitle = scaler.scale(96);
    double titleRoom(TrackColumns c) =>
        maxWidth -
        c.start -
        c.end -
        c.titleOffset -
        (c.durationInline ? 0 : columnGap + c.durationWidth);

    if (titleRoom(columns) < minTitle) {
      columns = columns._copy(durationInline: true);
    }
    if (titleRoom(columns) < minTitle) {
      columns = columns._copy(showCover: false);
    }
    return columns;
  }

  TrackColumns _copy({bool? durationInline, bool? showCover}) => TrackColumns._(
    wide: wide,
    numberWidth: numberWidth,
    durationWidth: durationWidth,
    durationInline: durationInline ?? this.durationInline,
    showCover: showCover ?? this.showCover,
  );
}

/// Keeps the last [TrackColumns.measure] result and returns it again while
/// none of its inputs changed: the track list (by identity), layout, width,
/// text scale, direction, the text styles used for measuring and the
/// localized "new" badge. Typing in the search field or scrolling then
/// rebuilds the list without measuring every track again.
class TrackColumnsCache {
  _MeasureKey? _key;
  TrackColumns? _columns;

  TrackColumns measure(
    BuildContext context, {
    required bool wide,
    required List<Track> tracks,
    required double maxWidth,
  }) {
    final theme = Theme.of(context);
    final key = _MeasureKey(
      tracks: tracks,
      wide: wide,
      maxWidth: maxWidth,
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
      numberStyle: TrackColumns.numberStyle(theme),
      durationStyle: TrackColumns.durationStyle(theme),
      rankStyle: TrackColumns.rankStyle(theme),
      rankNew: context.l10n.rankNew,
    );
    final cached = _columns;
    if (cached != null && key == _key) return cached;
    _key = key;
    return _columns = TrackColumns.measure(
      context,
      wide: wide,
      tracks: tracks,
      maxWidth: maxWidth,
    );
  }
}

class _MeasureKey {
  const _MeasureKey({
    required this.tracks,
    required this.wide,
    required this.maxWidth,
    required this.scaler,
    required this.direction,
    required this.numberStyle,
    required this.durationStyle,
    required this.rankStyle,
    required this.rankNew,
  });

  final List<Track> tracks;
  final bool wide;
  final double maxWidth;
  final TextScaler scaler;
  final TextDirection direction;
  final TextStyle? numberStyle;
  final TextStyle? durationStyle;
  final TextStyle? rankStyle;
  final String rankNew;

  @override
  bool operator ==(Object other) =>
      other is _MeasureKey &&
      identical(other.tracks, tracks) &&
      other.wide == wide &&
      other.maxWidth == maxWidth &&
      other.scaler == scaler &&
      other.direction == direction &&
      other.numberStyle == numberStyle &&
      other.durationStyle == durationStyle &&
      other.rankStyle == rankStyle &&
      other.rankNew == rankNew;

  @override
  int get hashCode => Object.hash(
    identityHashCode(tracks),
    wide,
    maxWidth,
    scaler,
    direction,
    numberStyle,
    durationStyle,
    rankStyle,
    rankNew,
  );
}

/// Text that never wraps; shrinks instead if it still does not fit.
class _OneLine extends StatelessWidget {
  const _OneLine(this.text, {this.style, required this.alignment});

  final String text;
  final TextStyle? style;
  final AlignmentDirectional alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(text, style: style, maxLines: 1, softWrap: false),
  );
}

class ColumnHeader extends StatelessWidget {
  const ColumnHeader({super.key, required this.columns});

  final TrackColumns columns;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final style = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      letterSpacing: 0.4,
    );
    return ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: columns.padding.add(
              const EdgeInsets.symmetric(vertical: 12),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: columns.numberWidth,
                  child: Text('#', style: style, textAlign: TextAlign.center),
                ),
                SizedBox(width: columns.titleOffset - columns.numberWidth),
                Expanded(
                  flex: TrackColumns.titleFlex,
                  child: Text(
                    l10n.columnTitle,
                    style: style,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: TrackColumns.columnGap),
                Expanded(
                  flex: TrackColumns.albumFlex,
                  child: Text(
                    l10n.columnAlbum,
                    style: style,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!columns.durationInline) ...[
                  const SizedBox(width: TrackColumns.columnGap),
                  SizedBox(
                    width: columns.durationWidth,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: style?.color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

/// Chart movement under the rank number, styled after FLO.
class RankIndicator extends StatelessWidget {
  const RankIndicator({super.key, required this.rank});

  final RankChange rank;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = TrackColumns.rankStyle(theme);

    Widget arrow(IconData icon, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: TrackColumns.rankIconSize, color: color),
        Text(rank.placesLabel, style: style?.copyWith(color: color)),
      ],
    );

    Widget badge(Color background, Color foreground, List<Widget> children) =>
        DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: IconTheme.merge(
              data: IconThemeData(color: foreground),
              child: DefaultTextStyle.merge(
                style: style?.copyWith(color: foreground),
                child: Row(mainAxisSize: MainAxisSize.min, children: children),
              ),
            ),
          ),
        );

    final child = switch (rank.trend) {
      RankTrend.up => arrow(Icons.arrow_drop_up_rounded, scheme.primary),
      RankTrend.down => arrow(Icons.arrow_drop_down_rounded, scheme.error),
      RankTrend.same => Text(
        '-',
        style: style?.copyWith(color: scheme.onSurfaceVariant),
      ),
      RankTrend.isNew => badge(
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
        [Text(context.l10n.rankNew)],
      ),
      RankTrend.rising => badge(
        scheme.errorContainer,
        scheme.onErrorContainer,
        [
          const Icon(
            Icons.trending_up_rounded,
            size: TrackColumns.rankIconSize,
          ),
          if (rank.places > 0) Text(rank.placesLabel),
        ],
      ),
    };
    return FittedBox(fit: BoxFit.scaleDown, child: child);
  }
}

class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.position,
    required Track this.track,
    required this.columns,
    this.highlightTop = true,
    this.isChart = false,
  });

  const TrackRow.skeleton({super.key, required this.columns})
    : position = 0,
      track = null,
      highlightTop = false,
      isChart = false;

  /// Zero-based position in the original list.
  final int position;
  final Track? track;
  final TrackColumns columns;

  /// Colors the first three numbers, like chart podium places.
  final bool highlightTop;

  /// The row belongs to a chart, so its number is read out as a rank
  /// rather than a plain position in the list.
  final bool isChart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final t = track;
    final wide = columns.wide;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    final number = SizedBox(
      width: columns.numberWidth,
      child: t == null
          ? const Center(child: SkeletonBox(width: 16, height: 14))
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _OneLine(
                  '${position + 1}',
                  alignment: AlignmentDirectional.center,
                  style: TrackColumns.numberStyle(theme)?.copyWith(
                    color: highlightTop && position < 3
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                ),
                if (t.rank != null) ...[
                  const SizedBox(height: 2),
                  RankIndicator(rank: t.rank!),
                ],
              ],
            ),
    );

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: t == null
          ? const [
              SkeletonBox(width: 180, height: 16),
              SizedBox(height: 6),
              SkeletonBox(width: 110, height: 13),
            ]
          : [
              Text(
                t.title,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                // Narrow rows have no album column, so put it next to the artist.
                wide || t.album.isEmpty ? t.artist : '${t.artist} · ${t.album}',
                style: muted,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (columns.durationInline && t.duration != null)
                _OneLine(
                  formatTrackDuration(t.duration!),
                  alignment: AlignmentDirectional.centerStart,
                  style: TrackColumns.durationStyle(theme)
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
            ],
    );

    final duration = SizedBox(
      width: columns.durationWidth,
      child: t == null
          ? const Align(
              alignment: AlignmentDirectional.centerEnd,
              child: SkeletonBox(width: 32, height: 14),
            )
          : _OneLine(
              t.duration == null ? '-' : formatTrackDuration(t.duration!),
              alignment: AlignmentDirectional.centerEnd,
              style: TrackColumns.durationStyle(theme)
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
    );

    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: wide ? 60 : 68),
      child: Padding(
        padding: columns.padding.add(const EdgeInsets.symmetric(vertical: 6)),
        child: Row(
          children: [
            number,
            const SizedBox(width: TrackColumns.numberGap),
            if (columns.showCover) ...[
              t == null
                  ? SkeletonBox(
                      width: columns.coverSize,
                      height: columns.coverSize,
                    )
                  : Cover(url: t.coverUrl, size: columns.coverSize, radius: 6),
              const SizedBox(width: TrackColumns.coverGap),
            ],
            Expanded(flex: TrackColumns.titleFlex, child: titleBlock),
            if (wide) ...[
              const SizedBox(width: TrackColumns.columnGap),
              Expanded(
                flex: TrackColumns.albumFlex,
                child: t == null
                    ? const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SkeletonBox(width: 120, height: 14),
                      )
                    : Text(
                        t.album,
                        style: muted,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
            ],
            if (!columns.durationInline) ...[
              const SizedBox(width: TrackColumns.columnGap),
              duration,
            ],
          ],
        ),
      ),
    );

    if (t == null) return ExcludeSemantics(child: row);
    return _TrackRowActions(
      track: t,
      isChart: isChart,
      position: position,
      // Inside the row's MergeSemantics, so the row stays one node.
      child: _RowEntrance(
        child: Semantics(
          label: [
            isChart
                ? l10n.chartPosition(position + 1)
                : l10n.trackPosition(position + 1),
            ?l10n.rankSemantics(t.rank),
            t.title,
            if (t.artist.trim().isNotEmpty) l10n.byArtist(t.artist),
            if (t.album.isNotEmpty) l10n.albumSemantics(t.album),
            if (t.duration != null) l10n.spokenDuration(t.duration!),
          ].join(', '),
          excludeSemantics: true,
          child: row,
        ),
      ),
    );
  }
}

/// Rows that enter in one frame of one scroll view, counted in build order.
class _EntranceBatch {
  var open = true;
  var next = 0;
}

/// Fades and lifts a track row into place when the list first shows up.
///
/// Only rows built in the same frame as the first row of their scroll view
/// take part, so the first screenful enters once, one row after another
/// ([Motion.staggerDelay]). Rows built later, by scrolling or by a search
/// or filter change, appear at once. Under [reduceMotion], or outside a
/// scroll view, rows appear at once too.
class _RowEntrance extends StatefulWidget {
  const _RowEntrance({required this.child});

  /// How far below its place a row starts.
  static const lift = 8.0;

  final Widget child;

  @override
  State<_RowEntrance> createState() => _RowEntranceState();
}

class _RowEntranceState extends State<_RowEntrance>
    with SingleTickerProviderStateMixin {
  static final _batches = Expando<_EntranceBatch>('row entrance');

  /// Null until the first [didChangeDependencies] decides how the row
  /// enters; the decision is never revisited.
  Animation<double>? _progress;
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_progress != null) return;
    final index = _entranceIndex();
    if (index == null) {
      _progress = kAlwaysCompleteAnimation;
      return;
    }
    final delay = Motion.staggerDelay(index);
    final total = delay + Motion.medium;
    final controller = _controller = AnimationController(
      vsync: this,
      duration: total,
    )..forward();
    _progress = CurvedAnimation(
      parent: controller,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: Motion.enter,
      ),
    );
  }

  /// Place of this row in the entrance, or null when it should not animate.
  int? _entranceIndex() {
    if (reduceMotion(context)) return null;
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return null;
    var batch = _batches[scrollable];
    if (batch == null) {
      final created = batch = _batches[scrollable] = _EntranceBatch();
      SchedulerBinding.instance.addPostFrameCallback((_) {
        created.open = false;
      });
    }
    if (!batch.open) return null;
    return batch.next++;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress!;
    return FadeTransition(
      opacity: progress,
      // Screen readers get the row right away, even while it fades in.
      alwaysIncludeSemantics: true,
      child: AnimatedBuilder(
        animation: progress,
        child: widget.child,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, _RowEntrance.lift * (1 - progress.value)),
          child: child,
        ),
      ),
    );
  }
}

class _OpenMenuIntent extends Intent {
  const _OpenMenuIntent();
}

class _CopyTitleIntent extends Intent {
  const _CopyTitleIntent();
}

/// Mouse and keyboard handling of a track row: hover and focus highlight,
/// tap (or Enter) for the track details sheet, a context menu (right click,
/// long press, Shift+F10 or the menu key), Ctrl/Cmd+C to copy the title,
/// and up/down arrows to the next row (web maps arrows to scrolling by
/// default).
class _TrackRowActions extends StatefulWidget {
  const _TrackRowActions({
    required this.track,
    required this.isChart,
    required this.position,
    required this.child,
  });

  final Track track;
  final bool isChart;

  /// Zero-based position in the original list.
  final int position;
  final Widget child;

  @override
  State<_TrackRowActions> createState() => _TrackRowActionsState();
}

class _TrackRowActionsState extends State<_TrackRowActions> {
  final _menu = MenuController();
  final _focusNode = FocusNode(debugLabel: 'TrackRow');

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _openMenu([Offset? position]) => _menu.open(position: position);

  Future<void> _copyTitle() async {
    final l10n = context.l10n;
    await Clipboard.setData(ClipboardData(text: widget.track.title));
    if (mounted) showSnack(context, l10n.titleCopied);
  }

  void _showDetails() => showTrackDetails(
    context,
    widget.track,
    isChart: widget.isChart,
    position: widget.position + 1,
  );

  @override
  Widget build(BuildContext context) {
    // MergeSemantics sits outermost so the row is one node from its top
    // render object down; the menu itself renders in the overlay.
    return MergeSemantics(
      child: MenuAnchor(
        controller: _menu,
        childFocusNode: _focusNode,
        menuChildren: [
          MenuItemButton(
            leadingIcon: const Icon(Icons.info_outline_rounded),
            onPressed: _showDetails,
            child: Text(context.l10n.trackDetails),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.copy_rounded),
            onPressed: _copyTitle,
            child: Text(context.l10n.copyTitle),
          ),
        ],
        child: Shortcuts(
          shortcuts: {
            const SingleActivator(LogicalKeyboardKey.arrowUp):
                const DirectionalFocusIntent(TraversalDirection.up),
            const SingleActivator(LogicalKeyboardKey.arrowDown):
                const DirectionalFocusIntent(TraversalDirection.down),
            const SingleActivator(LogicalKeyboardKey.contextMenu):
                const _OpenMenuIntent(),
            const SingleActivator(LogicalKeyboardKey.f10, shift: true):
                const _OpenMenuIntent(),
            primaryShortcut(context, LogicalKeyboardKey.keyC):
                const _CopyTitleIntent(),
          },
          child: Actions(
            actions: {
              _OpenMenuIntent: CallbackAction<_OpenMenuIntent>(
                onInvoke: (_) => _openMenu(),
              ),
              _CopyTitleIntent: CallbackAction<_CopyTitleIntent>(
                onInvoke: (_) => _copyTitle(),
              ),
            },
            child: InkWell(
              focusNode: _focusNode,
              onTap: _showDetails,
              onLongPress: _openMenu,
              onSecondaryTapUp: (details) => _openMenu(details.localPosition),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
