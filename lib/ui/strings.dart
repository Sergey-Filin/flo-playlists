import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flo_playlists/l10n/app_localizations.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

/// Localized text built from raw model values.
extension PlaylistStrings on AppLocalizations {
  String errorMessage(FloErrorKind kind) => switch (kind) {
    FloErrorKind.network => errorNetwork,
    FloErrorKind.timeout => errorTimeout,
    FloErrorKind.notFound => errorNotFound,
    FloErrorKind.badResponse => errorBadResponse,
  };

  String subtitleOf(Playlist p) {
    if (p.isChart) return chartSubtitle;
    final creator = p.creator?.trim();
    return creator == null || creator.isEmpty
        ? playlistSubtitle
        : playlistBy(creator);
  }

  /// FLO's own description, or a generated one when it is empty.
  ///
  /// Charts with a known update time get an extra "Updated ..." line,
  /// see [chartUpdatedOf]. [now] is for tests.
  String descriptionOf(Playlist p, {DateTime? now}) {
    final own = p.description.trim();
    if (p.isChart) {
      final lines = [
        if (own.isNotEmpty)
          own
        else if (p.period != null && p.period!.isNotEmpty)
          chartPeriod(p.period!),
        ?chartUpdatedOf(p, now: now),
      ];
      return lines.join('\n');
    }
    if (own.isNotEmpty) return own;
    if (p.updatedAt != null) return playlistUpdated(p.updatedAt!);
    return '';
  }

  /// "Updated 22:01" for a chart updated today (device time zone),
  /// "Updated Dec 7, 2026 22:01" otherwise. Null for playlists and for
  /// charts without an update time.
  String? chartUpdatedOf(Playlist p, {DateTime? now}) {
    final at = p.updatedAt;
    if (!p.isChart || at == null) return null;
    final local = at.toLocal();
    final today = (now ?? DateTime.now()).toLocal();
    final sameDay =
        local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
    final format = sameDay
        ? DateFormat.Hm(localeName)
        : DateFormat.yMMMd(localeName).add_Hm();
    return chartUpdated(format.format(local));
  }

  /// "6 hr 39 min", "39 min".
  String totalDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60);
    if (d.inHours == 0) return minutesShort(d.inMinutes);
    if (minutes == 0) return hoursShort(d.inHours);
    return '${hoursShort(d.inHours)} ${minutesShort(minutes)}';
  }

  /// "3 minutes 5 seconds", for screen readers.
  String spokenDuration(Duration d) {
    final seconds = d.inSeconds.remainder(60);
    if (d.inMinutes == 0) return secondsLong(seconds);
    if (seconds == 0) return minutesLong(d.inMinutes);
    return '${minutesLong(d.inMinutes)} ${secondsLong(seconds)}';
  }

  String? rankSemantics(RankChange? rank) => switch (rank?.trend) {
    null => null,
    RankTrend.up => rankUpSemantics(rank!.places),
    RankTrend.down => rankDownSemantics(rank!.places),
    RankTrend.same => rankSameSemantics,
    RankTrend.isNew => rankNewSemantics,
    RankTrend.rising => rankRisingSemantics,
  };
}

/// Shorthand for [AppLocalizations.of].
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
