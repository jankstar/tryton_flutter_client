// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/features/shell/app_shell.dart';
import 'package:tryton_flutter_client/features/shell/tab_manager.dart';
import 'package:tryton_flutter_client/features/views/text_area.dart';

import '../views/form_harness.dart';
import 'keyboard_harness.dart';

/// The on-screen keyboard over a form in a tab of the real shell (T13):
/// its height is taken off once. The shell handed its insets on to the
/// tabs although its Scaffold had already shrunk, so the form's Scaffold
/// took them off again and left a white area.
void main() {
  const landscape = Size(1194, 834), portrait = Size(834, 1194);

  Future<void> keyboard(WidgetTester tester, double height) async {
    tester.view.viewInsets = FakeViewPadding(bottom: height);
    // the keyboard covers the home indicator
    tester.view.padding =
        FakeViewPadding(top: 24, bottom: height > 0 ? 0 : 20);
    await pumpFrames(tester);
  }

  Future<void> pump(WidgetTester tester, Size size) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(keyboardApp(keyboardServer()));
    await pumpFrames(tester, 40);
    ProviderScope.containerOf(tester.element(find.byType(AppShell)))
        .read(tabsProvider.notifier)
        .openTab(title: 'Contract', attributes: keyboardForm);
    await pumpFrames(tester, 40);
  }

  final area = find.byType(FormScrollArea);

  for (final (size, height) in [
    (landscape, 417.0), // 50 %
    (portrait, 398.0), // 33 %
    (landscape, 634.0), // 200 px are left
  ]) {
    for (final label in ['Name', 'Last']) {
      testWidgets(
          'window $size, keyboard $height, field $label: the form is lower '
          'by the keyboard once', (tester) async {
        await pump(tester, size);
        final before = tester.getRect(area);
        await tester.tap(textFieldOf(label));
        await keyboard(tester, height);
        expect(tester.takeException(), isNull);
        final open = tester.getRect(area);
        // the strip of the home indicator (20 px) is below the keyboard
        expect(open.height, before.height + 20 - height);
        expect(open.bottom, size.height - height);
        final field = tester.getRect(textFieldOf(label));
        expect(field.top, greaterThanOrEqualTo(open.top));
        expect(field.bottom, lessThanOrEqualTo(open.bottom));

        await keyboard(tester, 0);
        expect(tester.getRect(area), before, reason: 'as before');
        expect(tester.takeException(), isNull);
      });
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 10));
    await pumpFrames(tester);
  }

  Finder key(String name) => find.byKey(ValueKey(name));

  /// With the keyboard [frame] ends above it and shows the focused
  /// [field]; nothing overflows. The keyboard is taken off once: [frame]
  /// keeps its height or takes the whole free height less [margins].
  Future<void> expectAbove(WidgetTester tester, Size size, double height,
      Finder frame, Finder field,
      {required double margins}) async {
    final before = tester.getRect(frame);
    await tester.tap(field);
    await keyboard(tester, height);
    expect(tester.takeException(), isNull);
    final open = tester.getRect(frame);
    expect(open.bottom, lessThanOrEqualTo(size.height - height));
    final focused = tester.getRect(find.descendant(
        of: field, matching: find.byType(EditableText), matchRoot: true));
    expect(focused.top, greaterThanOrEqualTo(open.top));
    expect(focused.top, lessThan(open.bottom), reason: 'the field is shown');
    final free = size.height - height - 24 - margins; // 24: status bar
    expect(open.height,
        moreOrLessEquals(before.height < free ? before.height : free));
    await keyboard(tester, 0);
    expect(tester.getRect(frame), before, reason: 'as before');
    expect(tester.takeException(), isNull);
  }

  for (final (size, height) in [(landscape, 417.0), (portrait, 398.0)]) {
    testWidgets('form popup, window $size, keyboard $height', (tester) async {
      await pump(tester, size);
      await tap(tester, find.text('L11'));
      final frame = key('form-dialog-frame');
      expect(frame, findsOneWidget);
      await expectAbove(tester, size, height, frame,
          find.descendant(of: frame, matching: find.byType(TextField)).last,
          margins: size.height * 0.1);
    });

    testWidgets('enlarged list, window $size, keyboard $height',
        (tester) async {
      await pump(tester, size);
      if (key('x2m-enlarge').evaluate().isNotEmpty) {
        await tap(tester, key('x2m-enlarge'));
      } else {
        await tap(tester, key('x2m-more'));
        await tap(tester, key('x2m-more-enlarge'));
      }
      final frame = key('enlarged-frame');
      expect(frame, findsOneWidget);
      // the inline form of the first record
      for (final button in ['x2m-next', 'x2m-switch']) {
        await tap(tester, find.descendant(of: frame, matching: key(button)));
      }
      await expectAbove(tester, size, height, frame,
          find.descendant(of: frame, matching: find.byType(TextField)).last,
          margins: 32);
    });

    testWidgets('search dialog, window $size, keyboard $height',
        (tester) async {
      await pump(tester, size);
      await tester.enterText(textFieldOf('Party'), 'L');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pumpFrames(tester);
      final frame = key('search-dialog-frame');
      expect(frame, findsOneWidget);
      await expectAbove(tester, size, height, frame,
          find.descendant(of: frame, matching: find.byType(TextField)).first,
          margins: size.height * 0.1);
    });

    testWidgets('multi-line text and its enlarged dialog, window $size, '
        'keyboard $height', (tester) async {
      await pump(tester, size);
      await expectAbove(tester, size, height, area, textFieldOf('Note'),
          margins: 135 - 24); // tab bar, title and toolbar
      await tester.ensureVisible(key('text-enlarge').first);
      await tap(tester, key('text-enlarge').first);
      final frame = key('text-enlarged-frame');
      expect(frame, findsOneWidget);
      await expectAbove(tester, size, height, frame,
          find.descendant(of: frame, matching: find.byType(TextField)),
          margins: 0);
    });
  }
}
