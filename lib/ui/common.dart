import 'package:material_ui/material_ui.dart';

import 'motion.dart';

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

/// Drives the shimmer of every [SkeletonBox] below it with one controller.
///
/// One gradient spans the whole scope and slides across it, so the
/// highlight moves over all placeholders together instead of each box
/// shimmering on its own (the Flutter cookbook shimmer recipe). While the
/// platform asks to reduce motion the controller is stopped and the boxes
/// stay a flat color.
class SkeletonScope extends StatefulWidget {
  const SkeletonScope({super.key, required this.child});

  /// One sweep of the highlight across the scope.
  static const period = Duration(milliseconds: 1200);

  final Widget child;

  @override
  State<SkeletonScope> createState() => _SkeletonScopeState();
}

class _SkeletonScopeState extends State<SkeletonScope>
    with SingleTickerProviderStateMixin {
  // Slides from -0.5 to 1.5 so the highlight band enters and leaves the
  // scope fully off screen.
  late final _controller = AnimationController.unbounded(vsync: this);
  var _animate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate = !reduceMotion(context);
    if (!_animate) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(min: -0.5, max: 1.5, period: SkeletonScope.period);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The scope's own box: the first render object below this state.
  RenderBox? get _box {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  @override
  Widget build(BuildContext context) => _SkeletonShimmer(
    animation: _controller,
    animate: _animate,
    scope: this,
    child: widget.child,
  );
}

class _SkeletonShimmer extends InheritedWidget {
  const _SkeletonShimmer({
    required this.animation,
    required this.animate,
    required this.scope,
    required super.child,
  });

  final Animation<double> animation;
  final bool animate;
  final _SkeletonScopeState scope;

  @override
  bool updateShouldNotify(_SkeletonShimmer old) =>
      old.animation != animation || old.animate != animate;
}

/// Moves a gradient sideways by [slide] times the painted width.
class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.slide);

  final double slide;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    // Mirror the sweep in right-to-left layouts.
    final dx = textDirection == TextDirection.rtl ? -slide : slide;
    return Matrix4.translationValues(bounds.width * dx, 0, 0);
  }
}

/// Grey placeholder block for skeleton screens. Shimmers when placed under
/// a [SkeletonScope], stays still otherwise.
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
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest;
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    final shimmer = context
        .dependOnInheritedWidgetOfExactType<_SkeletonShimmer>();
    if (shimmer == null || !shimmer.animate) return box;

    final highlight = scheme.surfaceContainerLow;
    final direction = Directionality.of(context);
    return AnimatedBuilder(
      animation: shimmer.animation,
      child: box,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) {
          final gradient = LinearGradient(
            colors: [base, highlight, base],
            stops: const [0.1, 0.3, 0.4],
            begin: const Alignment(-1, -0.3),
            end: const Alignment(1, 0.3),
            transform: _SlideGradient(shimmer.animation.value),
          );
          // Paint the scope-wide gradient, shifted to where this box sits,
          // so neighbouring boxes show one continuous sweep.
          final scopeBox = shimmer.scope._box;
          final self = context.findRenderObject();
          if (scopeBox == null || self is! RenderBox || !self.attached) {
            return gradient.createShader(bounds, textDirection: direction);
          }
          final offset = self.localToGlobal(Offset.zero, ancestor: scopeBox);
          return gradient.createShader(
            Rect.fromLTWH(
              -offset.dx,
              -offset.dy,
              scopeBox.size.width,
              scopeBox.size.height,
            ),
            textDirection: direction,
          );
        },
        child: child,
      ),
    );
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
