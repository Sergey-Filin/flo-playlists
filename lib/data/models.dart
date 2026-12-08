import 'package:flo_playlists/data/flo_link.dart';
import 'package:flutter/foundation.dart' show immutable;

/// Direction of a chart position change, as FLO's web client shows it.
enum RankTrend { up, down, same, isNew, rising }

/// Chart position change for one track.
///
/// Mirrors FLO's web bundle: newYn == "Y" is NEW, soaringYn == "Y" is
/// rising, otherwise the sign of rankBadge gives up/down and its absolute
/// value the number of places.
@immutable
class RankChange {
  const RankChange(this.trend, [this.places = 0]);

  final RankTrend trend;

  /// Absolute number of places moved; 0 for same/new/rising without a number.
  final int places;

  /// Parses the `rank` object of a chart track; null when absent or invalid.
  static RankChange? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final badge = raw['rankBadge'];
    final places = badge is int ? badge.abs() : 0;
    if (raw['newYn'] == 'Y') return RankChange(RankTrend.isNew, places);
    if (raw['soaringYn'] == 'Y') return RankChange(RankTrend.rising, places);
    if (badge is! int) return null;
    if (badge > 0) return RankChange(RankTrend.up, places);
    if (badge < 0) return RankChange(RankTrend.down, places);
    return const RankChange(RankTrend.same);
  }

  /// "999+" above 999, like FLO.
  String get placesLabel => places >= 1000 ? '999+' : '$places';

  @override
  bool operator ==(Object other) =>
      other is RankChange && other.trend == trend && other.places == places;

  @override
  int get hashCode => Object.hash(trend, places);
}

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    this.duration,
    this.coverUrl,
    this.rank,
  });

  final int id;
  final String title;
  final String artist;
  final String album;

  /// Null when the service did not report a play time.
  final Duration? duration;
  final String? coverUrl;

  /// Only set for chart tracks.
  final RankChange? rank;
}

/// A chart or a curated playlist. Holds raw values only: user-facing
/// strings (subtitle, description fallbacks) are built in the UI so they
/// can be localized.
class Playlist {
  const Playlist({
    required this.link,
    required this.name,
    required this.tracks,
    this.description = '',
    this.creator,
    this.period,
    this.updatedAt,
    this.coverUrl,
  });

  final FloLink link;
  final String name;

  /// Description written by FLO; often empty.
  final String description;

  /// Curator name for playlists, e.g. "FLO".
  final String? creator;

  /// Chart counting period, e.g. "11/30 ~ 12/07".
  final String? period;

  /// When FLO last updated the list.
  ///
  /// Charts: a UTC instant (FLO sends Korea time, the parser converts it),
  /// call toLocal() before showing it. Playlists: FLO's date and time as
  /// written, not converted. Null when FLO did not send it.
  final DateTime? updatedAt;
  final String? coverUrl;
  final List<Track> tracks;

  bool get isChart => link.kind == FloLinkKind.chart;

  Duration get totalDuration => tracks.fold(
    Duration.zero,
    (sum, t) => sum + (t.duration ?? Duration.zero),
  );
}

final _playTimeDigits = RegExp(r'^\d+$');

/// Parses FLO play time strings like "03:00" or "1:02:03".
///
/// Returns null for negative parts, or for minutes/seconds above 59
/// in any position but the first.
Duration? parsePlayTime(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  final parts = raw.split(':');
  if (parts.length > 3) return null;
  var seconds = 0;
  for (var i = 0; i < parts.length; i++) {
    final p = parts[i];
    if (!_playTimeDigits.hasMatch(p)) return null;
    // Null on overflow: one bad track must not fail the whole playlist.
    final v = int.tryParse(p);
    if (v == null || (i > 0 && v > 59)) return null;
    seconds = seconds * 60 + v;
  }
  return Duration(seconds: seconds);
}

/// "3:05" or "1:02:03". Language independent, so it lives here.
String formatTrackDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}
