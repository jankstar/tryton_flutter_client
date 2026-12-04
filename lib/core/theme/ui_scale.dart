// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Levels of the local size settings („Appearance…“ of the user menu:
/// menu size, size of the controls): [auto] is [large] on touch platforms
/// (iOS, Android) and [normal] on the desktop.
enum UiScale {
  auto(null),
  small(0.9),
  normal(1.0),
  large(1.25),
  xlarge(1.5);

  const UiScale(this._factor);
  final double? _factor;

  /// The factor on [platform] ([auto] resolved).
  double factor(TargetPlatform platform) =>
      _factor ??
      (isTouchPlatform(platform) ? UiScale.large : UiScale.normal)._factor!;
}

/// iOS and Android: tap targets at least [touchTargetSize], [UiScale.auto]
/// is large.
bool isTouchPlatform(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.android;

/// Smallest tap target on touch platforms (Apple's 44 pt).
const touchTargetSize = 44.0;

/// A chosen [UiScale], kept in `shared_preferences` under [storageKey] like
/// the theme; [preview] shows a level at once, [save] keeps it.
class UiScaleNotifier extends StateNotifier<UiScale> {
  UiScaleNotifier(this.storageKey) : super(UiScale.auto) {
    _load();
  }

  final String storageKey;
  bool _changed = false;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    final match = UiScale.values.where((s) => s.name == raw).firstOrNull;
    // a choice made while loading wins
    if (match != null && mounted && !_changed) state = match;
  }

  /// Shows [scale] at once (live preview), not saved yet.
  void preview(UiScale scale) {
    _changed = true;
    state = scale;
  }

  /// Saves the current level (the appearance dialog closes).
  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, state.name);
  }
}
