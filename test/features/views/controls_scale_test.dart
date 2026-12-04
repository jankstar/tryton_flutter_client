import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';
import 'package:tryton_flutter_client/core/theme/tryton_sizes.dart';
import 'package:tryton_flutter_client/core/theme/ui_scale.dart';
import 'package:tryton_flutter_client/features/tabs/user_chip.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

import 'controls_harness.dart';
import 'form_harness.dart';

/// „Size of the controls“ (`tryton_controls_scale`, [TrytonSizes]): icons,
/// buttons and rows of toolbars, x2many headers, tables and fields grow
/// with the level; texts keep their size; „Normal“ is the look of before.
void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
  const form = ScreenAttributes('test.party', mode: ['form'], resId: 1);
  const list = ScreenAttributes('test.party', mode: ['tree', 'form']);

  /// The theme of the app at [scale] (MaterialApp gets it the same way).
  ThemeData themeOf(UiScale? scale) =>
      scale == null ? ThemeData() : withTrytonSizes(ThemeData(), scale);

  Size sizeOf(WidgetTester tester, Finder finder) =>
      tester.getSize(finder.first);
  Finder inside(String key, Type type) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(type),
  );
  Finder iconIn(String key, IconData icon) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byIcon(icon),
  );

  /// Height of the row of [checkKey] with its bottom line.
  double rowHeight(WidgetTester tester, String checkKey) =>
      tester
          .getSize(
            find
                .ancestor(
                  of: find.byKey(ValueKey(checkKey)),
                  matching: find.byType(Material),
                )
                .first,
          )
          .height +
      1;

  group('provider', () {
    test('levels and automatic by platform', () {
      for (final p in TargetPlatform.values) {
        final sizes = TrytonSizes.forScale(UiScale.auto, p);
        expect(sizes.factor, isTouchPlatform(p) ? 1.25 : 1.0, reason: '$p');
        expect(sizes.touch, isTouchPlatform(p));
      }
      expect(
        TrytonSizes.forScale(UiScale.small, TargetPlatform.macOS).factor,
        0.9,
      );
      expect(
        TrytonSizes.forScale(UiScale.xlarge, TargetPlatform.macOS).factor,
        1.5,
      );
      expect(
        TrytonSizes.forScale(UiScale.normal, TargetPlatform.macOS),
        TrytonSizes.normal,
      );
      expect(TrytonSizes.normal.scaled, isFalse);
    });

    test('chosen, saved, loaded at the next start', () async {
      SharedPreferences.setMockInitialValues({});
      var container = ProviderContainer();
      container.read(controlsScaleProvider);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(controlsScaleProvider), UiScale.auto);
      container.read(controlsScaleProvider.notifier).preview(UiScale.xlarge);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ControlsScaleNotifier.prefKey), isNull);
      await container.read(controlsScaleProvider.notifier).save();
      expect(prefs.getString('tryton_controls_scale'), 'xlarge');
      container.dispose();

      container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(controlsScaleProvider);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(controlsScaleProvider), UiScale.xlarge);
    });

    test('the theme keeps its other extensions', () {
      final base = ThemeData(extensions: const [TrytonSizes(factor: 3)]);
      final theme = withTrytonSizes(base, UiScale.large);
      expect(theme.extensions.values.whereType<TrytonSizes>(), hasLength(1));
      expect(theme.extension<TrytonSizes>()!.factor, 1.25);
    });
  });

  // ── Normal: the sizes of before (with and without the extension) ──────

  for (final scale in [null, UiScale.normal, UiScale.auto]) {
    testWidgets('normal (${scale?.name ?? 'no extension'}): toolbar, x2many '
        'header, table and many2one as before', (tester) async {
      await pumpScreen(
        tester,
        controlsServer(),
        form,
        settle: false,
        size: const Size(1040, 900),
        theme: themeOf(scale),
      );
      await pumpFrames(tester, 20);
      expect(
        sizeOf(tester, inside('toolbar-new', IconButton)),
        const Size(40, 40),
      );
      expect(sizeOf(tester, inside('toolbar-new', Icon)), const Size(24, 24));
      expect(
        sizeOf(tester, iconIn('toolbar-previous', Icons.arrow_back_ios)).width,
        16,
      );
      expect(tester.getSize(find.byType(AppBar)).height, 56);
      expect(sizeOf(tester, inside('x2m-new', IconButton)), const Size(32, 32));
      expect(sizeOf(tester, inside('x2m-new', Icon)).width, 16);
      expect(rowHeight(tester, 'x2m-check-11'), 31);
      expect(sizeOf(tester, iconIn('m2o-lang', Icons.open_in_new)).width, 16);
      expect(
        sizeOf(
          tester,
          find.ancestor(
            of: iconIn('m2o-lang', Icons.open_in_new),
            matching: find.byType(IconButton),
          ),
        ).height,
        32,
      );
    }, variant: desktop);
  }

  // ── Levels ──────────────────────────────────────────────────────────

  for (final scale in [UiScale.small, UiScale.large, UiScale.xlarge]) {
    final f = scale.factor(TargetPlatform.macOS);
    testWidgets(
      '${scale.name}: icons, buttons and rows × $f, texts unchanged',
      (tester) async {
        await pumpScreen(
          tester,
          controlsServer(),
          form,
          settle: false,
          size: const Size(1040, 900),
          theme: themeOf(scale),
        );
        await pumpFrames(tester, 20);
        // toolbar
        expect(
          sizeOf(tester, inside('toolbar-new', IconButton)).height,
          closeTo(40 * f, 0.01),
        );
        expect(
          sizeOf(tester, inside('toolbar-new', Icon)).width,
          closeTo(24 * f, 0.01),
        );
        expect(
          sizeOf(
            tester,
            iconIn('toolbar-previous', Icons.arrow_back_ios),
          ).width,
          closeTo(16 * f, 0.01),
        );
        expect(
          tester.getSize(find.byType(AppBar)).height,
          closeTo(56 * f > 40 * f + 16 ? 56 * f : 40 * f + 16, 0.01),
        );
        // x2many header
        expect(
          sizeOf(tester, inside('x2m-new', IconButton)).height,
          closeTo(32 * f, 0.01),
        );
        expect(
          sizeOf(tester, inside('x2m-new', Icon)).width,
          closeTo(16 * f, 0.01),
        );
        // table
        expect(rowHeight(tester, 'x2m-check-11'), closeTo(31 * f, 0.01));
        // many2one
        expect(
          sizeOf(tester, iconIn('m2o-lang', Icons.open_in_new)).width,
          closeTo(16 * f, 0.01),
        );
        // texts keep their size
        expect(tester.widget<Text>(find.text('Street 11')).style?.fontSize, 13);
        expect(tester.takeException(), isNull);
      },
      variant: desktop,
    );
  }

  testWidgets('list: header, boolean cells and the column menu grow; rows '
      'at least the row height', (tester) async {
    for (final (scale, f) in [(UiScale.normal, 1.0), (UiScale.xlarge, 1.5)]) {
      await pumpScreen(
        tester,
        controlsServer(),
        list,
        settle: false,
        size: const Size(1040, 600),
        theme: themeOf(scale),
      );
      await pumpFrames(tester, 20);
      expect(rowHeight(tester, 'check-1'), greaterThanOrEqualTo(31 * f));
      expect(
        tester.getSize(find.byKey(const ValueKey('header-name#0'))).height,
        closeTo(34 * f, 0.01),
      );
      expect(
        tester
            .getSize(
              find.descendant(
                of: find
                    .ancestor(
                      of: find.byKey(const ValueKey('check-2')),
                      matching: find.byType(Material),
                    )
                    .first,
                matching: find.byIcon(Icons.check_box_outline_blank),
              ),
            )
            .height,
        closeTo(18 * f, 0.01),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('list-column-menu'))).width,
        closeTo(36 * f, 0.01),
      );
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: desktop);

  testWidgets(
    'touch: tap targets at least 44 px, also „Normal“',
    (tester) async {
      for (final scale in [UiScale.small, UiScale.normal]) {
        await pumpScreen(
          tester,
          controlsServer(),
          form,
          settle: false,
          size: const Size(1040, 900),
          theme: themeOf(scale),
        );
        await pumpFrames(tester, 20);
        expect(
          sizeOf(tester, inside('toolbar-new', IconButton)).height,
          greaterThanOrEqualTo(44),
        );
        expect(
          sizeOf(tester, inside('x2m-new', IconButton)).height,
          greaterThanOrEqualTo(44),
        );
        expect(rowHeight(tester, 'x2m-check-11'), greaterThanOrEqualTo(44));
        expect(
          sizeOf(
            tester,
            find.ancestor(
              of: iconIn('m2o-lang', Icons.open_in_new),
              matching: find.byType(IconButton),
            ),
          ).height,
          greaterThanOrEqualTo(44),
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('automatic: large on touch, normal on the desktop', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      controlsServer(),
      form,
      settle: false,
      size: const Size(1040, 900),
      theme: themeOf(UiScale.auto),
    );
    await pumpFrames(tester, 20);
    final touch = isTouchPlatform(defaultTargetPlatform);
    expect(sizeOf(tester, inside('toolbar-new', Icon)).width, touch ? 30 : 24);
    expect(sizeOf(tester, inside('x2m-new', Icon)).width, touch ? 20 : 16);
  }, variant: TargetPlatformVariant.all());

  testWidgets('„Appearance…“: the controls change at once, saved when the '
      'dialog closes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: withTrytonSizes(
              ThemeData(),
              ref.watch(controlsScaleProvider),
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: Builder(
                builder: (context) => Text(
                  'factor ${TrytonSizes.of(context).factor}',
                  key: const ValueKey('probe'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('factor 1.0'), findsOneWidget);
    final dialog = showAppearanceDialog(
      tester.element(find.byKey(const ValueKey('probe'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Size of the controls'), findsOneWidget);
    final large = find.byKey(const ValueKey('controls-scale-large'));
    await tester.ensureVisible(large);
    await tester.pumpAndSettle();
    await tester.tap(large);
    await tester.pumpAndSettle();
    expect(find.text('factor 1.25'), findsOneWidget, reason: 'live preview');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ControlsScaleNotifier.prefKey), isNull);
    await tester.tap(find.byKey(const ValueKey('appearance-close')));
    await tester.pumpAndSettle();
    await dialog;
    expect(prefs.getString(ControlsScaleNotifier.prefKey), 'large');
  }, variant: desktop);
}
