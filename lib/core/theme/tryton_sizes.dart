import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ui_scale.dart';

/// Sizes of the controls of forms, lists and toolbars („Size of the
/// controls“, a local [UiScale] setting): icons, buttons and tap targets,
/// rows and the height of the inputs scale by [factor]; texts keep their
/// size (the system's text scale stays). On touch platforms tap targets
/// are at least [touchTargetSize].
///
/// [TrytonSizes.normal] (factor 1, not touch) gives the sizes of before
/// the setting – also the fallback without the extension (tests, other
/// apps). [scaled] says whether anything differs from it; widgets that
/// relied on a Material default keep it then (no explicit value).
@immutable
class TrytonSizes extends ThemeExtension<TrytonSizes> {
  const TrytonSizes({this.factor = 1, this.touch = false});

  /// The sizes of before the setting.
  static const normal = TrytonSizes();

  /// The sizes of [scale] on [platform].
  factory TrytonSizes.forScale(UiScale scale, TargetPlatform platform) =>
      TrytonSizes(
          factor: scale.factor(platform), touch: isTouchPlatform(platform));

  final double factor;

  /// iOS/Android: tap targets at least [touchTargetSize].
  final bool touch;

  static TrytonSizes of(BuildContext context) =>
      Theme.of(context).extension<TrytonSizes>() ?? normal;

  /// Anything differs from [normal].
  bool get scaled => factor != 1 || touch;

  /// An icon of [base] px at factor 1.
  double icon(double base) => base * factor;

  /// [icon] where a widget's default ([base]) was used before: null
  /// (the default) unless [scaled].
  double? iconOrDefault(double base) => factor == 1 ? null : base * factor;

  /// A tap target of [base] px at factor 1 (at least [touchTargetSize] on
  /// touch).
  double tapTarget(double base) =>
      touch ? math.max(base * factor, touchTargetSize) : base * factor;

  /// Size of a button of the toolbar of form and list (40 px).
  double get toolbarButton => tapTarget(40);

  /// Height of the band of form and list (the AppBar's 56 px; room for
  /// the buttons and their margin).
  double get toolbarHeight =>
      math.max(kToolbarHeight * factor, toolbarButton + 16);

  /// Minimum width of the record position of the toolbar (72 px).
  double get positionWidth => 72 * factor;

  /// Size of a button of the x2many header (32 px).
  double get headerButton => tapTarget(32);

  /// Height of a table row (31 px; touch at least [touchTargetSize]).
  double get rowHeight => tapTarget(31);

  /// Height of the table header (34 px).
  double get headerHeight => 34 * factor;

  /// Height of the single-line inputs of forms (40 px; touch at least
  /// [touchTargetSize]).
  double get fieldHeight => tapTarget(40);

  /// [child] (a Material widget of fixed size like the checkbox) drawn
  /// [factor] times larger around its centre; the parent gives it the
  /// room. Unchanged at 1.
  Widget scale(Widget child) =>
      factor == 1 ? child : Transform.scale(scale: factor, child: child);

  @override
  TrytonSizes copyWith({double? factor, bool? touch}) =>
      TrytonSizes(factor: factor ?? this.factor, touch: touch ?? this.touch);

  @override
  TrytonSizes lerp(TrytonSizes? other, double t) => other == null
      ? this
      : TrytonSizes(
          factor: lerpDouble(factor, other.factor, t) ?? factor,
          touch: t < 0.5 ? touch : other.touch);

  @override
  bool operator ==(Object other) =>
      other is TrytonSizes && other.factor == factor && other.touch == touch;

  @override
  int get hashCode => Object.hash(factor, touch);
}

/// [ThemeData] of the app with the [TrytonSizes] of [scale] (its other
/// extensions kept).
ThemeData withTrytonSizes(ThemeData theme, UiScale scale) => theme.copyWith(
      extensions: [
        ...theme.extensions.values.where((e) => e is! TrytonSizes),
        TrytonSizes.forScale(scale, theme.platform),
      ],
    );

/// The size of the controls, kept in `shared_preferences`
/// (`tryton_controls_scale`) like the theme.
class ControlsScaleNotifier extends UiScaleNotifier {
  ControlsScaleNotifier() : super(prefKey);

  static const prefKey = 'tryton_controls_scale';
}

final controlsScaleProvider =
    StateNotifierProvider<ControlsScaleNotifier, UiScale>(
        (ref) => ControlsScaleNotifier());
