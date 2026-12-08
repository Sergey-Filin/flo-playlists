import 'package:material_ui/material_ui.dart';

/// Keeps digits the same width so duration columns line up.
const tabularFigures = [FontFeature.tabularFigures()];

/// Breakpoint where the playlist screen switches to two panes.
const wideLayoutBreakpoint = 840.0;

/// Rounded image with a placeholder for loading and broken images.
///
/// Pass [image] to share one provider with other consumers (for example
/// [ColorScheme.fromImageProvider]) so the picture is downloaded once.
class Cover extends StatelessWidget {
  const Cover({
    super.key,
    required this.url,
    required this.size,
    this.image,
    this.radius = 8,
    this.semanticLabel,
  });

  final String? url;
  final ImageProvider? image;
  final double size;
  final double radius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: size * 0.4,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );

    ImageProvider? provider = image;
    if (provider == null && url != null) {
      final cacheSize = (size * MediaQuery.devicePixelRatioOf(context)).round();
      provider = ResizeImage(NetworkImage(url!), width: cacheSize);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: provider == null
            ? placeholder
            : Image(
                image: provider,
                fit: BoxFit.cover,
                semanticLabel: semanticLabel,
                excludeFromSemantics: semanticLabel == null,
                errorBuilder: (_, _, _) => placeholder,
                frameBuilder: (context, child, frame, syncLoaded) {
                  if (syncLoaded) return child;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      placeholder,
                      AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: const Duration(milliseconds: 250),
                        child: child,
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// Drives the pulse of every [SkeletonBox] below it with one controller.
///
/// The controller is stopped while the platform asks to reduce motion.
class SkeletonScope extends StatefulWidget {
  const SkeletonScope({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonScope> createState() => _SkeletonScopeState();
}

class _SkeletonScopeState extends State<SkeletonScope>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _SkeletonPulse(animation: _controller, child: widget.child);
}

class _SkeletonPulse extends InheritedWidget {
  const _SkeletonPulse({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_SkeletonPulse old) => old.animation != animation;
}

/// Grey placeholder block for skeleton screens. Pulses when placed under a
/// [SkeletonScope], stays still otherwise.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 6,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    final pulse = context
        .dependOnInheritedWidgetOfExactType<_SkeletonPulse>()
        ?.animation;
    return pulse == null ? box : FadeTransition(opacity: pulse, child: box);
  }
}

/// Centered message with an icon and an optional action, for error and
/// empty states.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              if (action != null) ...[const SizedBox(height: 24), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a short message, replacing the one on screen.
void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
