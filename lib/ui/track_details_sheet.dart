import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// FLO web page of a track, the same address FLO's own site links to.
Uri floTrackUrl(Track track) =>
    Uri.parse('https://www.music-flo.com/detail/track/${track.id}/details');

/// Shows title, artist, album and duration of [track] in a modal bottom
/// sheet (a dialog in expanded windows), with "Open track in FLO" and
/// "Copy title" actions.
///
/// [position] is the 1-based row number; charts ([isChart]) show it as a
/// rank together with the rank change.
Future<void> showTrackDetails(
  BuildContext context,
  Track track, {
  bool isChart = false,
  int? position,
}) {
  // A bottom sheet on a desktop window opens far from the row that was
  // clicked and leaves most of its width empty; expanded windows (840 and
  // up) get a dialog of the same content instead.
  if (MediaQuery.sizeOf(context).width >= wideLayoutBreakpoint) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: TrackDetailsSheet(
              track: track,
              isChart: isChart,
              position: position,
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        TrackDetailsSheet(track: track, isChart: isChart, position: position),
  );
}

class TrackDetailsSheet extends StatelessWidget {
  const TrackDetailsSheet({
    super.key,
    required this.track,
    this.isChart = false,
    this.position,
  });

  final Track track;
  final bool isChart;
  final int? position;

  // Actions close the sheet first, then report through the messenger of
  // the page below, so the snack bar is not hidden behind the sheet.
  Future<void> _openInFlo(BuildContext context) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    bool opened;
    try {
      opened = await launchUrl(
        floTrackUrl(track),
        mode: LaunchMode.externalApplication,
      );
    } on Object {
      opened = false;
    }
    if (!opened) _snack(messenger, l10n.openInFloFailed);
  }

  Future<void> _copyTitle(BuildContext context) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: track.title));
      message = l10n.titleCopied;
    } on Object {
      message = l10n.clipboardCopyFailed;
    }
    _snack(messenger, message);
  }

  static void _snack(ScaffoldMessengerState? messenger, String text) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Width of the widest of [labels] on one line, as [Text] would lay it
  /// out here (same style, text scale and locale).
  static double _widestLabel(
    BuildContext context,
    List<String> labels,
    TextStyle style,
  ) {
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final artist = track.artist.trim();
    final album = track.album.trim();
    final duration = track.duration;

    final positionText = position == null
        ? null
        : [
            if (isChart)
              l10n.chartPosition(position!)
            else
              l10n.trackPosition(position!),
            if (isChart) ?l10n.rankSemantics(track.rank),
          ].join(', ');

    final labelStyle = _DetailRow.labelStyle(context);
    final details = [
      if (artist.isNotEmpty)
        (label: l10n.trackArtist, value: artist, spoken: null),
      if (album.isNotEmpty)
        (label: l10n.trackAlbum, value: album, spoken: null),
      if (duration != null)
        (
          label: l10n.trackDuration,
          value: formatTrackDuration(duration),
          spoken: l10n.spokenDuration(duration),
        ),
    ];
    final labelWidth = _widestLabel(context, [
      for (final d in details) d.label,
    ], labelStyle);
    final rows = [
      for (final d in details)
        _DetailRow(
          label: d.label,
          value: d.value,
          semanticsValue: d.spoken,
          labelWidth: labelWidth,
        ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.trackDetails,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ExcludeSemantics(
                child: Cover(url: track.coverUrl, size: 72, radius: 8),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      track.title,
                      style: theme.textTheme.titleLarge,
                    ),
                    if (positionText != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        positionText,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (rows.isNotEmpty) ...[const SizedBox(height: 16), ...rows],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _openInFlo(context),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(l10n.openTrackInFlo),
              ),
              OutlinedButton.icon(
                onPressed: () => _copyTitle(context),
                icon: const Icon(Icons.copy_rounded),
                label: Text(l10n.copyTitle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One "label: value" line of the sheet.
///
/// Labels are single words in some languages (ru "Длительность"), so a
/// fixed label column would split them letter by letter once the word is
/// wider than the column. The column is as wide as the widest label
/// ([labelWidth], measured by the sheet). When that would leave the value
/// too little room (narrow phone, large text), the label goes above the
/// value instead and shrinks only if the word is wider than the sheet.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.labelWidth,
    this.semanticsValue,
  });

  final String label;
  final String value;
  final double labelWidth;
  final String? semanticsValue;

  static const _gap = 12.0;

  /// Share of the row width the label column may take before the row
  /// switches to label-above-value.
  static const _maxLabelShare = 0.4;

  static TextStyle labelStyle(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTextStyle.of(context).style.merge(
      theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelText = Text(label, style: labelStyle(context));
    final valueText = Text(
      value,
      semanticsLabel: semanticsValue,
      style: theme.textTheme.bodyLarge?.copyWith(fontFeatures: tabularFigures),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: MergeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (labelWidth <= constraints.maxWidth * _maxLabelShare) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: labelWidth, child: labelText),
                  const SizedBox(width: _gap),
                  Expanded(child: valueText),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: labelText,
                ),
                const SizedBox(height: 2),
                valueText,
              ],
            );
          },
        ),
      ),
    );
  }
}
