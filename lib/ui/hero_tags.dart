import 'package:flo_playlists/data/flo_link.dart';

/// Hero tag of a playlist cover: `'cover:'` followed by [FloLink.appPath],
/// e.g. `cover:/detail/chart/3550`. The playlist header uses it; any page
/// that shows the same cover (home history and favorites) wraps it in a
/// `Hero` with this tag, so the cover flies into the header on navigation.
/// Only one Hero per tag may exist on a route.
String playlistCoverHeroTag(FloLink link) => 'cover:${link.appPath}';
