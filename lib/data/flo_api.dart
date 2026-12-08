export 'flo_exception.dart';

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/retry.dart';

import 'chart_menu.dart';
import 'flo_exception.dart';
import 'flo_link.dart';
import 'models.dart';

/// Client for the public JSON API behind www.music-flo.com.
///
/// Endpoints were taken from the site's own web bundle. Charts come without
/// play times, so durations are fetched in one batch call to track/list.
///
/// Every failure surfaces as a [FloException]; nothing here produces
/// user-facing text.
class FloApi implements ChartMenuSource {
  /// Without [client], requests go through a [RetryClient] that retries
  /// twice on 5xx responses and connection errors. An injected client is
  /// used as-is.
  FloApi({http.Client? client, this.timeout = const Duration(seconds: 15)})
    : _client = client ?? _defaultClient();

  static const _base = 'https://www.music-flo.com/api';
  static const _okCode = '2000000';
  static const _noResultCode = '2040001';
  static const _badParamCode = '4000099';
  static const _chartSize = 100;

  static final _dateTime = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$');

  final http.Client _client;
  final Duration timeout;

  static http.Client _defaultClient() => RetryClient(
    http.Client(),
    retries: 2,
    when: (res) => res.statusCode >= 500,
    whenError: (e, _) => e is http.ClientException,
  );

  Future<Playlist> fetch(FloLink link) async {
    try {
      return switch (link.kind) {
        FloLinkKind.chart => await _fetchChart(link),
        FloLinkKind.channel => await _fetchChannel(link),
      };
    } on FloException {
      rethrow;
    } catch (e) {
      // TypeError, RangeError etc. from a response of an unexpected shape.
      throw FloException(FloErrorKind.badResponse, 'parse: $e');
    }
  }

  /// FLO's chart list (`popularityChart`). It comes with chart 1, so the
  /// same endpoint without `/track/list` serves as the menu.
  @override
  Future<List<ChartMenuItem>> fetchChartMenu() async {
    try {
      final data = await _get('/display/v1/browser/chart/1');
      final items = <ChartMenuItem>[];
      for (final c in _requireList(data, 'popularityChart')) {
        final id = c['id'];
        final link = (id is int || id is String)
            ? FloLink.fromAppPath('chart', '$id')
            : null;
        final name = _string(c['name'])?.trim();
        // Skip entries that can't be opened or named rather than failing.
        if (link != null && name != null && name.isNotEmpty) {
          items.add(ChartMenuItem(id: link.id, name: name));
        }
      }
      if (items.isEmpty) {
        throw const FloException(
          FloErrorKind.badResponse,
          'popularityChart has no usable entries',
        );
      }
      return items;
    } on FloException {
      rethrow;
    } catch (e) {
      throw FloException(FloErrorKind.badResponse, 'parse: $e');
    }
  }

  void close() => _client.close();

  Future<Playlist> _fetchChart(FloLink link) async {
    // The track list answers updateDateTime: null (checked 2026-12-08), the
    // update time only comes with the chart endpoint without /track/list.
    // Asked in parallel and optional: the chart loads without it.
    final updatedAtFuture = _fetchChartUpdatedAt(link);
    final data = await _get(
      '/display/v1/browser/chart/${link.id}/track/list?size=$_chartSize',
    );
    final rawTracks = _requireList(data, 'trackList');

    // Durations are a nice-to-have: show the chart even if this call fails.
    var playTimes = const <int, Duration>{};
    try {
      playTimes = await _fetchPlayTimes(
        rawTracks.map((t) => t['id']).whereType<int>().toList(),
      );
    } catch (_) {
      playTimes = const {};
    }

    final tracks = [
      for (final t in rawTracks)
        _parseTrack(
          t,
          duration: playTimes[t['id']],
          rank: RankChange.fromJson(t['rank']),
        ),
    ];

    return Playlist(
      link: link,
      name: _requireString(data, 'name'),
      description: _description(data),
      period: _string(data['basedOnUpdate']),
      updatedAt:
          await updatedAtFuture ?? _parseKstDateTime(data['updateDateTime']),
      // Charts have no cover of their own, FLO shows the top track's album.
      coverUrl:
          _pickImage(data['imgList'], 500) ??
          (rawTracks.isEmpty ? null : _albumCover(rawTracks.first, 500)),
      tracks: tracks,
    );
  }

  Future<Playlist> _fetchChannel(FloLink link) async {
    final data = await _get('/meta/v1/channel/${link.id}');
    final creator = data['creator'];
    final img = data['img'];

    return Playlist(
      link: link,
      name: _requireString(data, 'name'),
      description: _description(data),
      creator: creator is Map ? _string(creator['name']) : null,
      updatedAt: _parseDateTime(data['updateDateTime']),
      coverUrl:
          _pickImage(data['imgList'], 500) ??
          (img is Map ? _string(img['urlFormat']) : null),
      tracks: [
        for (final t in _requireList(data, 'trackList'))
          _parseTrack(t, duration: parsePlayTime(t['playTime'])),
      ],
    );
  }

  /// `chart.updateDateTime` of /display/v1/browser/chart/{id} as a UTC
  /// instant; null when the call fails or the field is missing. Never throws.
  Future<DateTime?> _fetchChartUpdatedAt(FloLink link) async {
    try {
      final data = await _get('/display/v1/browser/chart/${link.id}');
      final chart = data['chart'];
      return chart is Map ? _parseKstDateTime(chart['updateDateTime']) : null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<int, Duration>> _fetchPlayTimes(List<int> ids) async {
    if (ids.isEmpty) return const {};
    final data = await _get('/meta/v1/track/list?trackIdList=${ids.join(',')}');
    final result = <int, Duration>{};
    for (final t in _list(data['list'])) {
      final id = t['id'];
      final time = parsePlayTime(t['playTime']);
      if (id is int && time != null) result[id] = time;
    }
    return result;
  }

  /// GETs [path] and returns the `data` object of a successful FLO envelope.
  Future<Map<String, dynamic>> _get(String path) async {
    final http.Response res;
    try {
      res = await _client
          .get(
            Uri.parse('$_base$path'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(timeout);
    } on TimeoutException {
      throw FloException(FloErrorKind.timeout, path);
    } catch (e) {
      // SocketException, http.ClientException and friends.
      throw FloException(FloErrorKind.network, '$path: $e');
    }

    // Decode once, but judge the HTTP status before the body: error pages
    // are often HTML.
    Object? body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      body = null;
    }
    final code = body is Map ? _string(body['code']) : null;

    final status = res.statusCode;
    if (status == 404 || status == 400 || code == _badParamCode) {
      throw FloException(FloErrorKind.notFound, 'HTTP $status, code $code');
    }
    if (status < 200 || status >= 300) {
      throw FloException(FloErrorKind.badResponse, 'HTTP $status');
    }
    if (body is! Map<String, dynamic>) {
      throw FloException(
        FloErrorKind.badResponse,
        'HTTP $status, body is not a JSON object',
      );
    }

    // The real API answers HTTP 200 with this code, and without a data field
    // for channels.
    if (code == _noResultCode) {
      throw FloException(FloErrorKind.notFound, 'code $code');
    }
    final data = body['data'];
    if (code != _okCode || data is! Map<String, dynamic>) {
      throw FloException(FloErrorKind.badResponse, 'code $code');
    }
    return data;
  }

  static String? _string(Object? raw) => raw is String ? raw : null;

  static String _requireString(Map<String, dynamic> data, String key) {
    final v = data[key];
    if (v is String) return v;
    throw FloException(
      FloErrorKind.badResponse,
      '$key is ${v.runtimeType}, expected String',
    );
  }

  static List<Map<String, dynamic>> _requireList(
    Map<String, dynamic> data,
    String key,
  ) {
    final v = data[key];
    if (v is List) return v.whereType<Map<String, dynamic>>().toList();
    throw FloException(
      FloErrorKind.badResponse,
      '$key is ${v.runtimeType}, expected List',
    );
  }

  static List<Map<String, dynamic>> _list(Object? raw) =>
      raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];

  static String _description(Map<String, dynamic> data) =>
      _string(data['description'])?.trim() ?? '';

  /// Parses FLO's "yyyy-MM-dd HH:mm:ss"; null for anything else.
  static DateTime? _parseDateTime(Object? raw) {
    if (raw is! String || !_dateTime.hasMatch(raw)) return null;
    return DateTime.tryParse(raw);
  }

  /// Parses FLO's "yyyy-MM-dd HH:mm:ss" as Korea time (UTC+9, no DST) and
  /// returns the UTC instant; null for anything else.
  ///
  /// The zone comes from the data: on 2026-12-08 at 13:16 UTC chart 1 said
  /// updateDateTime "2026-12-08 22:01:05" with basedOnUpdate "22시 기준",
  /// which is only in the past as KST.
  static DateTime? _parseKstDateTime(Object? raw) {
    final local = _parseDateTime(raw);
    if (local == null) return null;
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    ).subtract(_kstOffset);
  }

  static const _kstOffset = Duration(hours: 9);

  static Track _parseTrack(
    Map<String, dynamic> t, {
    Duration? duration,
    RankChange? rank,
  }) {
    final artists = _list(t['artistList'])
        .map((a) => a['name'])
        .whereType<String>()
        .toList();
    final rep = t['representationArtist'];
    final album = t['album'];
    final id = t['id'];
    return Track(
      id: id is int ? id : 0,
      title: _string(t['name']) ?? '',
      artist: artists.isNotEmpty
          ? artists.join(', ')
          : (rep is Map ? _string(rep['name']) : null) ?? '',
      album: (album is Map ? _string(album['title']) : null) ?? '',
      duration: duration,
      coverUrl: _albumCover(t, 140),
      rank: rank,
    );
  }

  static String? _albumCover(Map<String, dynamic> track, int size) {
    final album = track['album'];
    return album is Map ? _pickImage(album['imgList'], size) : null;
  }

  /// Picks the smallest image that is at least [size] px, or the largest one.
  static String? _pickImage(Object? imgList, int size) {
    final images =
        _list(imgList)
            .where((i) => i['url'] is String && i['size'] is int)
            .toList()
          ..sort((a, b) => (a['size'] as int).compareTo(b['size'] as int));
    if (images.isEmpty) return null;
    final fit = images.firstWhere(
      (i) => (i['size'] as int) >= size,
      orElse: () => images.last,
    );
    return fit['url'] as String;
  }
}
