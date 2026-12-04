import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/ui_scale.dart';

export '../../core/theme/ui_scale.dart';

/// Size of the menu in the sidebar (local setting, „Appearance…“ of the
/// user menu): icons, texts, row height and indentation of the menu are
/// scaled by the [UiScale] factor.
/// Smallest row height on touch platforms (Apple's 44 pt tap target).
const menuTouchRowHeight = touchTargetSize;

/// Largest text scale of the menu: menu factor × the system's text scale.
const menuMaxTextScale = 2.0;

/// Sizes of the menu for a [UiScale] on a platform; [UiScale.normal] on
/// the desktop gives the sizes of before the setting (factor 1).
class MenuMetrics {
  MenuMetrics(this.factor, {required this.touch});

  factory MenuMetrics.of(BuildContext context, UiScale scale) {
    final platform = Theme.of(context).platform;
    return MenuMetrics(
      scale.factor(platform),
      touch: isTouchPlatform(platform),
    );
  }

  final double factor;
  final bool touch;

  /// A size of the menu at factor 1, scaled.
  double call(double size) => size * factor;

  /// Height of a menu row (28 px at factor 1; at least 44 px on touch).
  double get rowHeight =>
      touch ? math.max(28 * factor, menuTouchRowHeight) : 28 * factor;

  /// Smallest height of other tappable rows (favorites): none on the
  /// desktop (their padding decides, as before).
  double get minTapHeight => touch ? menuTouchRowHeight : 0;

  /// The system's text scale, limited so that factor × system scale stays
  /// at most [menuMaxTextScale].
  Widget clampTextScale(Widget child) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: math.max(1.0, menuMaxTextScale / factor),
    child: child,
  );
}

/// The chosen menu size, kept in `shared_preferences` like the theme.
class MenuScaleNotifier extends UiScaleNotifier {
  MenuScaleNotifier() : super(prefKey);

  static const prefKey = 'tryton_menu_scale';
}

final menuScaleProvider =
    StateNotifierProvider<MenuScaleNotifier, UiScale>(
        (ref) => MenuScaleNotifier());
