import 'package:material_ui/material_ui.dart';

/// Motion tokens shared by the app's animations.
///
/// Exits run faster than enters: something leaving should get out of the
/// way, something arriving deserves a moment to be noticed. Curves are the
/// Material 3 [Easing] tokens: enters decelerate, exits accelerate.
abstract final class Motion {
  /// Small state changes: icon toggles, color swaps, hover feedback.
  static const short = Duration(milliseconds: 150);

  /// Content swaps: skeleton to data, sheet and menu reveals.
  static const medium = Duration(milliseconds: 250);

  /// Large surfaces: headers, page-level reveals.
  static const long = Duration(milliseconds: 400);

  static const shortExit = Duration(milliseconds: 100);
  static const mediumExit = Duration(milliseconds: 200);
  static const longExit = Duration(milliseconds: 300);

  /// Curve for things coming into view.
  static const Curve enter = Easing.emphasizedDecelerate;

  /// Curve for things leaving the view.
  static const Curve exit = Easing.emphasizedAccelerate;

  /// Curve for things that stay on screen and change in place.
  static const Curve standard = Easing.standard;

  /// Delay between consecutive items of a staggered entrance.
  static const staggerStep = Duration(milliseconds: 40);

  /// Longest delay any item of a staggered entrance waits. Items past the
  /// cap start together, so a long list never makes the user wait.
  static const staggerCap = Duration(milliseconds: 300);

  /// Entrance delay of the item at [index] (0-based) in a staggered list.
  static Duration staggerDelay(int index) {
    if (index <= 0) return Duration.zero;
    final delay = staggerStep * index;
    return delay > staggerCap ? staggerCap : delay;
  }
}

/// Whether the platform asks for less motion: Android "Remove animations"
/// ([MediaQueryData.disableAnimations]) or iOS "Reduce Motion"
/// ([MediaQueryData.reduceMotion]). When true, prefer a plain fade or no
/// animation over movement. False when there is no [MediaQuery] above.
bool reduceMotion(BuildContext context) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
    (MediaQuery.maybeReduceMotionOf(context) ?? false);
