import 'package:flo_playlists/data/flo_link.dart';
import 'package:flo_playlists/data/playlist_repository.dart';
import 'package:flo_playlists/ui/common.dart';
import 'package:flo_playlists/ui/home_page.dart';
import 'package:flo_playlists/ui/playlist_page.dart';
import 'package:flo_playlists/ui/strings.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Routes: `/` is home, `/detail/:kind/:id` a chart or playlist. The detail
/// route is nested under home so `go` keeps a back button to home.
GoRouter buildRouter(
  PlaylistRepository repository, {
  GlobalKey<NavigatorState>? navigatorKey,
}) => GoRouter(
  navigatorKey: navigatorKey,
  routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => const HomePage(),
      routes: [
        GoRoute(
          path: 'detail/:kind/:id',
          // FloLink.tryParse ignores case in the path, so the router must
          // too: /Detail/chart/3550 opens the same page as /detail/chart/3550.
          caseSensitive: false,
          builder: (_, state) {
            final link = FloLink.fromAppPath(
              state.pathParameters['kind'] ?? '',
              state.pathParameters['id'] ?? '',
            );
            if (link == null) return const InvalidLinkPage();
            return PlaylistPage(
              key: ValueKey(link),
              link: link,
              repository: repository,
            );
          },
        ),
      ],
    ),
  ],
  errorBuilder: (_, _) => const InvalidLinkPage(),
);

/// Shown for app addresses that don't name a FLO chart or playlist.
class InvalidLinkPage extends StatelessWidget {
  const InvalidLinkPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(),
      body: MessageView(
        icon: Icons.link_off_rounded,
        title: l10n.invalidRouteTitle,
        message: l10n.invalidRouteMessage,
        action: FilledButton.icon(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.home_rounded),
          label: Text(l10n.goHome),
        ),
      ),
    );
  }
}
