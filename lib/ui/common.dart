import 'package:flo_playlists/ui/motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Keeps digits the same width so duration columns line up.
const tabularFigures = [FontFeature.tabularFigures()];

/// Breakpoint where the playlist screen switches to two panes: the start
/// of the Material 3 "expanded" window size class.
const wideLayoutBreakpoint = 840.0;

/// Start of the Material 3 "medium" window size class. Narrower windows are
/// "compact" (phones in portrait).
const mediumLayoutBreakpoint = 600.0;

/// Joins Hangul syllables inside a word with U+2060 WORD JOINER, so Korean
/// text wraps only at spaces, like CSS `word-break: keep-all`. Without it
/// the line breaker may split a Korean word between any two syllables.
/// Other scripts are left as they are. Use the original string for
/// semantics labels and copying.
String keepKoreanWords(String text) {
  bool hangul(int c) =>
      (c >= 0xAC00 && c <= 0xD7A3) ||
      (c >= 0x1100 && c <= 0x11FF) ||
      (c >= 0x3130 && c <= 0x318F);
  final runes = text.runes.toList();
  final out = StringBuffer();
  for (var i = 0; i < runes.length; i++) {
    if (i > 0 && hangul(runes[i - 1]) && hangul(runes[i])) {
      out.writeCharCode(0x2060);
    }
    out.writeCharCode(runes[i]);
  }
  return out.toString();
}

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

    var provider = image;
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
                        duration: Motion.medium,
                        curve: Motion.standard,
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

/// One sweep of the loading shimmer's highlight across a [Skeletonizer].
const skeletonShimmerPeriod = Duration(milliseconds: 1200);

/// Paint for [Skeletonizer] bones, taken from the current color scheme so
/// it follows light and dark mode and the cover palette of [AnimatedTheme].
///
/// A lighter band sweeps over a [ColorScheme.surfaceContainerHighest] base.
/// Under [reduceMotion] the bones are the flat base color and nothing
/// animates.
PaintingEffect skeletonEffect(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final base = scheme.surfaceContainerHighest;
  if (reduceMotion(context)) return SolidColorEffect(color: base);
  // In dark schemes the low containers are darker than the base, so the
  // highlight is the base lifted toward the text color instead.
  final highlight = scheme.brightness == Brightness.light
      ? scheme.surfaceContainerLow
      : Color.alphaBlend(scheme.onSurface.withValues(alpha: 0.08), base);
  return ShimmerEffect(
    baseColor: base,
    highlightColor: highlight,
    duration: skeletonShimmerPeriod,
  );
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

/// Fades and slides [child] up by [slide] pixels into place, once, after
/// [delay]. With [grow] it opens up from zero height instead of sliding,
/// for items added to a list that is already on screen. Once [leaving]
/// turns true it shrinks and fades out, then calls [onGone].
///
/// With [animate] false, or under [reduceMotion], it shows and hides at
/// once. [alwaysIncludeSemantics] keeps [child] visible to screen readers
/// while it is still transparent.
///
/// The width follows [child], so items in a [Wrap] keep sharing a line.
class Entrance extends StatefulWidget {
  const Entrance({
    required this.child,
    super.key,
    this.delay = Duration.zero,
    this.slide = 12,
    this.grow = false,
    this.leaving = false,
    this.onGone,
    this.animate = true,
    this.alwaysIncludeSemantics = false,
  });

  final Duration delay;
  final double slide;
  final bool grow;
  final bool leaving;
  final VoidCallback? onGone;
  final bool animate;
  final bool alwaysIncludeSemantics;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;
  bool _started = false;

  bool get _instant => !widget.animate || reduceMotion(context);

  @override
  void initState() {
    super.initState();
    final total = widget.delay + Motion.medium;
    _controller = AnimationController(
      vsync: this,
      duration: total,
      reverseDuration: Motion.mediumExit,
    )..addStatusListener(_onStatus);
    final start = widget.delay.inMicroseconds / total.inMicroseconds;
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1, curve: Motion.enter),
      reverseCurve: Motion.exit,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_instant) {
      if (!widget.leaving) _controller.value = 1;
    } else if (!_started) {
      _controller.forward();
    }
    _started = true;
  }

  @override
  void didUpdateWidget(Entrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving == oldWidget.leaving) return;
    if (_instant) {
      _controller.value = widget.leaving ? 0 : 1;
    } else if (widget.leaving) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed && widget.leaving) widget.onGone?.call();
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resize = widget.grow || widget.leaving;
    final slide = resize ? 0.0 : widget.slide;
    return SizeTransition(
      sizeFactor: resize ? _animation : kAlwaysCompleteAnimation,
      alignment: Alignment.topCenter,
      // Without it the transition takes the full width, so chips in a Wrap
      // would each get a line of their own.
      fixedCrossAxisSizeFactor: 1,
      child: FadeTransition(
        opacity: _animation,
        alwaysIncludeSemantics: widget.alwaysIncludeSemantics,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, (1 - _animation.value) * slide),
            child: child,
          ),
          child: IgnorePointer(
            ignoring: widget.leaving,
            child: ExcludeSemantics(
              excluding: widget.leaving,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
