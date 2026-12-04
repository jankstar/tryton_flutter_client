import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/features/tabs/menu_scale.dart';

/// The local setting „Menu size“ (`tryton_menu_scale`).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> start() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(menuScaleProvider);
    await Future<void>.delayed(Duration.zero); // _load
    return container;
  }

  test('levels and factors; automatic by platform', () {
    expect(UiScale.small.factor(TargetPlatform.macOS), 0.9);
    expect(UiScale.normal.factor(TargetPlatform.iOS), 1.0);
    expect(UiScale.large.factor(TargetPlatform.windows), 1.25);
    expect(UiScale.xlarge.factor(TargetPlatform.linux), 1.5);
    for (final p in TargetPlatform.values) {
      expect(UiScale.auto.factor(p), isTouchPlatform(p) ? 1.25 : 1.0,
          reason: '$p');
    }
    expect(isTouchPlatform(TargetPlatform.iOS), isTrue);
    expect(isTouchPlatform(TargetPlatform.android), isTrue);
    expect(isTouchPlatform(TargetPlatform.macOS), isFalse);
  });

  test('default automatic; a chosen level is saved and loaded at the next '
      'start', () async {
    SharedPreferences.setMockInitialValues({});
    var container = await start();
    expect(container.read(menuScaleProvider), UiScale.auto);

    container.read(menuScaleProvider.notifier).preview(UiScale.large);
    expect(container.read(menuScaleProvider), UiScale.large);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(MenuScaleNotifier.prefKey), isNull,
        reason: 'the preview is not saved');
    await container.read(menuScaleProvider.notifier).save();
    expect(prefs.getString(MenuScaleNotifier.prefKey), 'large');

    // restart
    container.dispose();
    container = await start();
    expect(container.read(menuScaleProvider), UiScale.large);
  });

  test('an unknown stored value: automatic', () async {
    SharedPreferences.setMockInitialValues(
        {MenuScaleNotifier.prefKey: 'huge'});
    final container = await start();
    expect(container.read(menuScaleProvider), UiScale.auto);
  });

  test('row heights: 28 × factor, at least 44 on touch', () {
    expect(MenuMetrics(1, touch: false).rowHeight, 28);
    expect(MenuMetrics(1.5, touch: false).rowHeight, 42);
    expect(MenuMetrics(0.9, touch: true).rowHeight, 44);
    expect(MenuMetrics(1.25, touch: true).rowHeight, 44);
    expect(MenuMetrics(1.5, touch: true).rowHeight, 44);
    expect(MenuMetrics(2, touch: true).rowHeight, 56);
  });
}
