import 'package:flutter/foundation.dart' show immutable;

/// Kind of FLO resource a link points to.
enum FloLinkKind { chart, channel }

/// A parsed FLO playlist link, e.g. https://www.music-flo.com/detail/chart/3550.
@immutable
class FloLink {
  const FloLink(this.kind, this.id);

  final FloLinkKind kind;
  final String id;

  // Splits a URL into scheme, authority, path, query and fragment.
  // The scheme group only matches http/https; any other "xxx://" prefix
  // leaves a ':' in the authority and is rejected below.
  static final _url = RegExp(
    r'^(?:(https?)://)?([^/?#]*)(/[^?#]*)?(\?[^#]*)?(#.*)?$',
    caseSensitive: false,
  );

  // music-flo.com or any subdomain of it, made of valid DNS labels.
  static final _host = RegExp(
    r'^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)*music-flo\.com$',
  );

  static final _path = RegExp(
    r'^/detail/(chart|channel)/(\d+)/?$',
    caseSensitive: false,
  );

  static final _digits = RegExp(r'^\d+$');

  // Candidate FLO URLs inside free text. With an explicit http(s) scheme
  // a letter, digit or URL path/query delimiter may not come right before
  // it, so "FLO:https://..." and "차트:https://..." still match while
  // "xhttps://..." and a link nested in another URL
  // ("https://evil.com/?u=https://music-flo.com/...") do not. A link
  // without a scheme has a stricter lookbehind that keeps the match from
  // starting in the middle of another host (evilmusic-flo.com), inside a
  // URL with a different scheme (ftp://music-flo.com) or inside another
  // URL's path or query. The tail is limited to URL characters, so text
  // glued to the link (Korean, quotes, brackets) is cut off. Other
  // delimiters (",", ";", "!" etc.) are allowed right before a match, so
  // [extract] also rejects a match whose word already has a "/", "?" or "#"
  // before it: that word is another URL with the link nested in it.
  static final _candidate = RegExp(
    r'(?:(?<![A-Za-z0-9/=?&#%])https?://|(?<![A-Za-z0-9.\-/:@=?&#%]))'
    r'(?:[A-Za-z0-9-]+\.)*music-flo\.com'
    r'[A-Za-z0-9\-._~:/?#@!$&*+,;=%]*',
    caseSensitive: false,
  );

  static final _trailingPunctuation = RegExp(r'[.,!?;:]+$');

  static final _urlPartBefore = RegExp(r'[/?#][^\s]*$');

  /// Parses a single URL. Returns null unless it is a supported FLO
  /// playlist link.
  ///
  /// Rules: scheme is http, https or absent; no explicit port and no user
  /// info; host is music-flo.com or a subdomain; path is
  /// /detail/(chart|channel)/digits with an optional trailing slash, matched
  /// case-insensitively. Query and fragment are allowed and ignored. Leading
  /// zeros in the id are dropped, see [fromAppPath].
  static FloLink? tryParse(String url) {
    final text = url.trim();
    if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;

    final m = _url.firstMatch(text);
    if (m == null) return null;

    final authority = m.group(2)!.toLowerCase();
    if (authority.contains(':') || authority.contains('@')) return null;
    if (!_host.hasMatch(authority)) return null;

    final path = _path.firstMatch(m.group(3) ?? '');
    if (path == null) return null;

    return fromAppPath(path.group(1)!, path.group(2)!);
  }

  /// Finds the first supported FLO link anywhere in [text], e.g. in share
  /// text like "FLO chart https://www.music-flo.com/detail/chart/3550".
  /// Falls back to [tryParse] on the whole trimmed text.
  static FloLink? extract(String text) {
    for (final m in _candidate.allMatches(text)) {
      if (_urlPartBefore.hasMatch(text.substring(0, m.start))) continue;
      final candidate = m.group(0)!.replaceFirst(_trailingPunctuation, '');
      final link = tryParse(candidate);
      if (link != null) return link;
    }
    return tryParse(text.trim());
  }

  static final _leadingZeros = RegExp(r'^0+(?=\d)');

  /// Builds a link from router parameters. [kind] is matched
  /// case-insensitively, [id] must be ASCII digits only. Leading zeros are
  /// dropped ("03550" becomes "3550", "000" becomes "0"), so equal ids give
  /// equal links and one cache entry.
  static FloLink? fromAppPath(String kind, String id) {
    if (!_digits.hasMatch(id)) return null;
    final k = kind.toLowerCase();
    for (final value in FloLinkKind.values) {
      if (value.name == k) {
        return FloLink(value, id.replaceFirst(_leadingZeros, ''));
      }
    }
    return null;
  }

  /// In-app route for this link, e.g. /detail/chart/3550.
  String get appPath => '/detail/${kind.name}/$id';

  Uri get webUrl =>
      Uri.parse('https://www.music-flo.com/detail/${kind.name}/$id');

  @override
  bool operator ==(Object other) =>
      other is FloLink && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => 'FloLink(${kind.name}, $id)';
}
