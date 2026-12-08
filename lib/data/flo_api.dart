import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flo_playlists/data/chart_menu.dart';
import 'package:flo_playlists/data/flo_exception.dart';
import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/models.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/retry.dart';

export 'flo_exception.dart';

/// Client for the public JSON API behind www.music-flo.com.
///
/// Endpoints were taken from the site's own web bundle. Charts come without
/// play times, so durations are fetched in one batch call to track/list.
///
/// Every failure surfaces as a [FloException]; nothing here produces
/// user-facing text.
class FloApi implements ChartMenuSource {
  /// Without [client], requests go through [retryingClient]: up to three
  /// attempts, each with its own [timeout]. An injected client gets the
  /// per-attempt [timeout] but no retries.
  FloApi({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
    this.optionalTimeout = const Duration(seconds: 3),
  }) : _client = client != null
           ? AttemptTimeoutClient(client, timeout)
           : retryingClient(http.Client(), timeout: timeout);

  static const _base = 'https://www.music-flo.com/api';
  static const _okCode = '2000000';
  static const _noResultCode = '2040001';
  static const _badParamCode = '4000099';
  static const _chartSize = 100;

  static final _dateTime = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$');

  final http.Client _client;

  /// Limit for one attempt: from sending the request to the last byte of
  /// the body. With retries the worst case is about three timeouts plus
  /// the backoff delays (0.5 s and 0.75 s by default).
  final Duration timeout;

  /// How long a chart waits for its optional extras (play times, update
  /// time) once the track list is in. Whatever is not done by then is left
  /// out; the requests themselves are not cancelled.
  final Duration optionalTimeout;

  /// [inner] with a per-attempt [timeout], wrapped in a [RetryClient] that
  /// retries twice on 5xx responses, connection errors and timed-out
  /// attempts. Each attempt reads the whole body before [RetryClient] sees
  /// the response, so a body that hangs or breaks off after the headers is
  /// retried too. A timed-out attempt is aborted through http's
  /// [http.Abortable] API, so the client can drop the connection. A caller
  /// abort ends in [http.RequestAbortedException] and is never retried.
  @visibleForTesting
  static http.Client retryingClient(
    http.Client inner, {
    required Duration timeout,
    Duration Function(int retryCount)? delay,
  }) => RetryClient(
    _BufferedBodyClient(AttemptTimeoutClient(inner, timeout)),
    retries: 2,
    when: (res) => res.statusCode >= 500,
    whenError: (e, _) => e is http.ClientException || e is TimeoutException,
    delay: delay ?? _defaultRetryDelay,
  );

  // Same schedule as RetryClient's default: 500 ms, then x1.5.
  static Duration _defaultRetryDelay(int retryCount) =>
      const Duration(milliseconds: 500) * math.pow(1.5, retryCount);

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

    // Durations are a nice-to-have too. Both extras share one short budget
    // that starts now, so a hung or retried call can't hold a loaded chart.
    final (playTimes, updatedAt) = await (
      _fetchPlayTimes(rawTracks.map((t) => t['id']).whereType<int>().toList())
          .timeout(optionalTimeout, onTimeout: () => const {}),
      updatedAtFuture.timeout(optionalTimeout, onTimeout: () => null),
    ).wait;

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
      updatedAt: updatedAt ?? _parseKstDateTime(data['updateDateTime']),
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
    } on Object {
      return null;
    }
  }

  /// Play times by track id; empty when the call fails. Never throws.
  Future<Map<int, Duration>> _fetchPlayTimes(List<int> ids) async {
    if (ids.isEmpty) return const {};
    try {
      final data = await _get(
        '/meta/v1/track/list?trackIdList=${ids.join(',')}',
      );
      final result = <int, Duration>{};
      for (final t in _list(data['list'])) {
        final id = t['id'];
        final time = parsePlayTime(t['playTime']);
        if (id is int && time != null) result[id] = time;
      }
      return result;
    } on Object {
      return const {};
    }
  }

  /// GETs [path] and returns the `data` object of a successful FLO envelope.
  Future<Map<String, dynamic>> _get(String path) async {
    final http.Response res;
    try {
      // The timeout is applied per attempt by [AttemptTimeoutClient].
      res = await _client.get(
        Uri.parse('$_base$path'),
        headers: {'Accept': 'application/json'},
      );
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

/// Gives every request sent through the inner client its own deadline of
/// [timeout], covering the response headers and the whole body.
///
/// Each request is resent to the inner client as an
/// `http.AbortableStreamedRequest`; when the deadline passes, its abort
/// trigger fires (clients that support
/// aborting, like IOClient and BrowserClient, drop the connection) and the
/// caller gets a [TimeoutException], either from [send] or from the body
/// stream. Placed under a [RetryClient], it makes a hung attempt fail on its
/// own so the next attempt can start. An abort trigger on the original
/// request is forwarded and still ends in `http.RequestAbortedException`.
@visibleForTesting
class AttemptTimeoutClient extends http.BaseClient {
  AttemptTimeoutClient(this._inner, this.timeout);

  final http.Client _inner;
  final Duration timeout;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final abort = Completer<void>();
    void fireAbort() {
      if (!abort.isCompleted) abort.complete();
    }

    if (request case http.Abortable(:final abortTrigger?)) {
      unawaited(abortTrigger.whenComplete(fireAbort));
    }

    final copy =
        http.AbortableStreamedRequest(
            request.method,
            request.url,
            abortTrigger: abort.future,
          )
          ..contentLength = request.contentLength
          ..followRedirects = request.followRedirects
          ..headers.addAll(request.headers)
          ..maxRedirects = request.maxRedirects
          ..persistentConnection = request.persistentConnection;
    request.finalize().listen(
      copy.sink.add,
      onError: copy.sink.addError,
      onDone: copy.sink.close,
      cancelOnError: true,
    );

    final error = TimeoutException('No complete response in $timeout', timeout);
    final headersTimeout = Completer<http.StreamedResponse>();
    // Set once the headers are in: the deadline then ends the body instead.
    void Function()? onBodyTimeout;
    var timedOut = false;
    final timer = Timer(timeout, () {
      timedOut = true;
      fireAbort();
      final body = onBodyTimeout;
      if (body != null) {
        body();
      } else {
        headersTimeout.completeError(error);
      }
    });

    final http.StreamedResponse response;
    try {
      // Future.any keeps listening to the loser, so a late error from the
      // aborted send is not reported as unhandled.
      response = await Future.any([_inner.send(copy), headersTimeout.future]);
    } catch (_) {
      timer.cancel();
      if (timedOut) throw error;
      rethrow;
    }
    if (timedOut) {
      // The headers raced the timer and lost; drop the response.
      unawaited(response.stream.listen(null).cancel().catchError((_) {}));
      throw error;
    }

    late final StreamSubscription<List<int>> sub;
    final body = StreamController<List<int>>(sync: true);
    var listening = false;
    var upstreamClosed = false;
    onBodyTimeout = () {
      if (body.isClosed) return;
      if (listening && !upstreamClosed) {
        upstreamClosed = true;
        unawaited(sub.cancel().catchError((_) {}));
      }
      body.addError(error);
      unawaited(body.close());
    };
    body
      ..onListen = () {
        listening = true;
        sub = response.stream.listen(
          body.add,
          onError: body.addError,
          onDone: () {
            upstreamClosed = true;
            timer.cancel();
            if (!body.isClosed) unawaited(body.close());
          },
        );
      }
      ..onPause = (() => sub.pause())
      ..onResume = (() => sub.resume())
      ..onCancel = () {
        timer.cancel();
        // Only wait for a live upstream. Returning the cancel future of a
        // finished one held back the done event until the end of a widget
        // test (fake clock).
        if (upstreamClosed || !listening) return null;
        return sub.cancel();
      };

    return http.StreamedResponse(
      body.stream,
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}

/// Reads the whole response body inside [send], so an error in the body
/// (a [TimeoutException] from [AttemptTimeoutClient], a dropped connection)
/// comes out of [send], where [RetryClient] can retry it. Without this,
/// [RetryClient] only sees errors that happen before the headers.
class _BufferedBodyClient extends http.BaseClient {
  _BufferedBodyClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    final bytes = await response.stream.toBytes();
    return http.StreamedResponse(
      Stream.value(bytes),
      response.statusCode,
      contentLength: bytes.length,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
