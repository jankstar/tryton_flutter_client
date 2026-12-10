import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/theme/tryton_sizes.dart';
import 'package:tryton_flutter_client/core/wizard/wizard.dart';
import 'package:tryton_flutter_client/features/views/text_area.dart';
import 'package:tryton_flutter_client/features/views/text_overflow.dart';
import 'package:tryton_flutter_client/features/views/wizard_widget.dart';

import 'form_harness.dart';
import 'text_area_harness.dart';

/// Multi-line texts (Python `TextBox`): at least 100 px or the view's
/// `height`; yexpand (default) takes the free height of the form, the
/// form dialog and the wizard.
void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

  Future<void> pumpWizard(WidgetTester tester, TrytonWizard wizard,
      {Size size = const Size(1000, 700)}) async {
    await pumpApp(
        tester,
        textForm('<form/>'),
        Builder(
            builder: (context) => TextButton(
                onPressed: () => runWizardDialog(context, wizard),
                child: const Text('Start'))),
        size: size);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
  }

  Future<void> pumpText(WidgetTester tester, String arch,
          {Size size = const Size(1000, 700),
          int lines = 12,
          String? rich,
          ThemeData? theme}) =>
      pumpForm(tester, textForm(arch, lines: lines, rich: rich),
          model: 'test.form', recordId: 1, size: size, theme: theme);

  double maxScroll(WidgetTester tester, Finder field) => tester
      .state<ScrollableState>(find
          .descendant(of: field, matching: find.byType(Scrollable))
          .first)
      .position
      .maxScrollExtent;

  double pageScroll(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .maxScrollExtent;

  testWidgets('wizard: the text fills the dialog, 12 lines visible',
      (tester) async {
    await pumpWizard(tester, textWizard());
    final field = find.byType(TextField);
    expect(maxScroll(tester, field), 0, reason: 'nothing to scroll');
    final bottom = tester.getRect(field).bottom;
    final button = tester.getRect(find.widgetWithText(FilledButton, 'Close'));
    expect(button.top - bottom, inInclusiveRange(0, 40),
        reason: 'down to the buttons');
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('wizard: two texts share the free height', (tester) async {
    await pumpWizard(
        tester,
        textWizard(
            lines: 2,
            arch: '<form col="2"><label name="name"/><field name="name"/>'
                '<label name="result"/><field name="result"/>'
                '<label name="note"/><field name="note"/></form>'));
    final fields = find.byType(TextField);
    final a = tester.getSize(fields.at(1)).height;
    final b = tester.getSize(fields.at(2)).height;
    expect(a, closeTo(b, 1));
    expect(a, greaterThan(150));
    expect(tester.getSize(fields.at(0)).height, lessThan(50),
        reason: 'char unchanged');
  }, variant: desktop);

  testWidgets('wizard in a narrow window: the text fills too',
      (tester) async {
    await pumpWizard(tester, textWizard(), size: const Size(420, 800));
    expect(tester.getSize(find.byType(TextField)).height, greaterThan(400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('form: the text takes the height down to the end',
      (tester) async {
    await pumpText(
        tester,
        '<form col="2"><label name="name"/><field name="name"/>'
        '<label name="comment"/><field name="comment"/></form>');
    expect(tester.getRect(textFieldOf('Comment')).bottom,
        inInclusiveRange(660, 700));
    expect(pageScroll(tester), 0);
  }, variant: desktop);

  testWidgets('yexpand="0": the minimum height; `height` is the minimum',
      (tester) async {
    await pumpText(
        tester,
        '<form col="2"><label name="comment"/>'
        '<field name="comment" yexpand="0"/>'
        '<label name="note"/><field name="note" yexpand="0" height="240"/>'
        '</form>',
        lines: 2);
    expect(tester.getSize(textFieldOf('Comment')).height, 100);
    expect(tester.getSize(textFieldOf('Note')).height, 240);
  }, variant: desktop);

  testWidgets('`height` is kept when the form is longer than the window',
      (tester) async {
    await pumpText(
        tester,
        '<form col="2"><label name="comment"/>'
        '<field name="comment" height="300"/>'
        '<label name="note"/><field name="note" height="300"/></form>',
        size: const Size(1000, 400));
    expect(tester.getSize(textFieldOf('Comment')).height, 300);
    expect(tester.getSize(textFieldOf('Note')).height, 300);
    expect(pageScroll(tester), greaterThan(0));
  }, variant: desktop);

  testWidgets('the minimum follows the size of the controls', (tester) async {
    await pumpText(
        tester,
        '<form col="2"><label name="comment"/>'
        '<field name="comment" yexpand="0"/></form>',
        lines: 2,
        theme: ThemeData(extensions: const [TrytonSizes(factor: 1.5)]));
    expect(tester.getSize(textFieldOf('Comment')).height, 150);
  }, variant: desktop);

  testWidgets('group: the text fills only with yexpand="1" of the group',
      (tester) async {
    Future<double> height(String attrs) async {
      await tester.pumpWidget(const SizedBox());
      await pumpText(
          tester,
          '<form col="1"><group id="g" col="2" $attrs>'
          '<label name="comment"/><field name="comment"/></group></form>',
          lines: 2);
      expect(tester.takeException(), isNull);
      return tester.getSize(textFieldOf('Comment')).height;
    }

    expect(await height(''), 100);
    expect(await height('yexpand="1"'), greaterThan(400));
    expect(await height('yexpand="1" string="Group"'), greaterThan(400));
    expect(await height('yexpand="1" string="Group" expandable="1"'),
        greaterThan(400));
  }, variant: desktop);

  testWidgets('notebook page (col="-1" and grid): the text fills',
      (tester) async {
    await pumpText(
        tester,
        '<form><notebook><page string="One" col="-1" id="a">'
        '<field name="comment"/></page></notebook></form>');
    expect(tester.getSize(find.byType(TextField)).height, greaterThan(400));
    expect(pageScroll(tester), 0);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('a translatable text fills and keeps its button',
      (tester) async {
    await pumpText(
        tester, '<form col="1"><field name="translated"/></form>');
    expect(tester.getSize(find.byType(TextField)).height, greaterThan(400));
    final button = find.byKey(const ValueKey('translate-translated'));
    expect(tester.getRect(button).left,
        greaterThanOrEqualTo(tester.getRect(find.byType(TextField)).right));
  }, variant: desktop);

  testWidgets('form dialog: the text fills the dialog', (tester) async {
    await pumpText(tester,
        '<form><label name="partner"/><field name="partner"/></form>');
    await tester.tap(find.byKey(const ValueKey('m2o-open-partner')));
    await tester.pumpAndSettle();
    final frame =
        tester.getRect(find.byKey(const ValueKey('form-dialog-frame')));
    expect(frame.height, closeTo(630, 1), reason: '90 % of the window');
    final field = find.descendant(
        of: find.byType(Dialog), matching: find.byType(TextField));
    expect(frame.bottom - tester.getRect(field).bottom,
        inInclusiveRange(0, 90));
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  for (final readonly in [0, 1]) {
    testWidgets('rich text fills too (readonly=$readonly)', (tester) async {
      await pumpText(
          tester,
          '<form col="2"><label name="rich"/><field name="rich" '
          'widget="richtext" readonly="$readonly"/></form>');
      final editor = tester.getRect(find.byType(QuillEditor));
      expect(editor.bottom, inInclusiveRange(660, 700));
      expect(pageScroll(tester), 0);
      expect(tester.takeException(), isNull);
    }, variant: desktop);

    testWidgets('rich text in a narrow window (readonly=$readonly)',
        (tester) async {
      await pumpText(
          tester,
          '<form col="2"><label name="rich"/><field name="rich" '
          'widget="richtext" readonly="$readonly"/>'
          '<label name="name"/><field name="name"/></form>',
          size: const Size(420, 700));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byType(QuillEditor)).bottom,
          greaterThan(500));
      expect(pageScroll(tester), 0);
    });
  }

  // a long scrolling form: no free height, the text grows
  const long = '<form col="2">'
      '<label name="comment"/><field name="comment"/>'
      '<label name="note"/><field name="note" height="900" yexpand="0"/>'
      '</form>';

  testWidgets('long form: the text grows with its content', (tester) async {
    final heights = <int, double>{};
    for (final lines in [2, 12, 15]) {
      await tester.pumpWidget(const SizedBox());
      await pumpText(tester, long, lines: lines);
      expect(pageScroll(tester), greaterThan(0));
      expect(maxScroll(tester, textFieldOf('Comment')), 0,
          reason: '$lines lines: nothing to scroll');
      heights[lines] = tester.getSize(textFieldOf('Comment')).height;
    }
    expect(heights[2], 100, reason: 'the minimum');
    expect(heights[12], greaterThan(100));
    expect(heights[15], greaterThan(heights[12]!));
  }, variant: desktop);

  testWidgets('long form: at most 50 % of the window, then scrolls',
      (tester) async {
    await pumpText(tester, long, lines: 200, size: const Size(1000, 500));
    expect(tester.getSize(textFieldOf('Comment')).height, 250);
    expect(maxScroll(tester, textFieldOf('Comment')), greaterThan(0));
  }, variant: desktop);

  testWidgets('long form: at most 20 lines, then scrolls', (tester) async {
    Future<double> height(int lines) async {
      await tester.pumpWidget(const SizedBox());
      await pumpText(tester, long.replaceFirst('900', '3000'),
          lines: lines, size: const Size(1000, 2000));
      return tester.getSize(textFieldOf('Comment')).height;
    }

    final twenty = await height(20);
    expect(maxScroll(tester, textFieldOf('Comment')), 0);
    expect(await height(200), closeTo(twenty, 1));
    expect(maxScroll(tester, textFieldOf('Comment')), greaterThan(0));
  }, variant: desktop);

  testWidgets('a `height` above the limit is kept', (tester) async {
    await pumpText(tester, long, size: const Size(1000, 500));
    expect(tester.getSize(textFieldOf('Note')).height, 900);
  }, variant: desktop);

  testWidgets('grows and shrinks while typing', (tester) async {
    await pumpText(tester, long, lines: 2);
    final field = textFieldOf('Comment');
    await tester.enterText(field, textLines(14));
    await tester.pumpAndSettle();
    expect(tester.getSize(textFieldOf('Comment')).height, greaterThan(150));
    expect(maxScroll(tester, textFieldOf('Comment')), 0);
    await tester.enterText(textFieldOf('Comment'), 'short');
    await tester.pumpAndSettle();
    expect(tester.getSize(textFieldOf('Comment')).height, 100);
  }, variant: desktop);

  testWidgets('wrapped lines count', (tester) async {
    await pumpText(tester, long,
        lines: 2, size: const Size(420, 700));
    await tester.enterText(find.byType(TextField).first, 'word ' * 120);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TextField).first).height,
        greaterThan(150));
    expect(tester.takeException(), isNull);
  });

  // like the payment file of account_banking_folder: several texts, the
  // last ones in a notebook page
  const payment = '<form col="4">'
      '<label name="name"/><field name="name"/>'
      '<label name="partner"/><field name="partner"/>'
      '<label name="note"/><field name="note" colspan="3" height="60"/>'
      '<notebook colspan="4"><page string="File" id="file">'
      '<label name="name"/><field name="name"/>'
      '<separator string="A" colspan="2"/><separator string="B" colspan="2"/>'
      '<field name="translated" colspan="2" height="80"/>'
      '<field name="comment" colspan="2" height="80"/>'
      '</page></notebook></form>';

  for (final lines in [1, 12, 200]) {
    testWidgets('growing never makes the form scroll ($lines lines)',
        (tester) async {
      // the heights at which the form fits without text
      final fits = <double>[];
      await pumpText(tester, payment, lines: 0);
      for (var h = 300.0; h <= 1400; h += 25) {
        tester.view.physicalSize = Size(1000, h);
        await tester.pump();
        if (pageScroll(tester) == 0) fits.add(h);
      }
      expect(fits, isNotEmpty);
      await tester.pumpWidget(const SizedBox());
      await pumpText(tester, payment, lines: lines);
      for (final h in fits) {
        tester.view.physicalSize = Size(1000, h);
        await tester.pump();
        expect(pageScroll(tester), 0, reason: 'window height $h');
        expect(tester.takeException(), isNull);
      }
      // a little too small: no jump, the texts stay near their minimum
      tester.view.physicalSize = Size(1000, fits.first - 25);
      await tester.pump();
      expect(tester.getSize(find.byType(TextField).last).height,
          lessThanOrEqualTo(80 + 25));
    }, variant: desktop);
  }

  testWidgets('typing never makes a fitting form scroll', (tester) async {
    await pumpText(tester, payment, lines: 1);
    expect(pageScroll(tester), 0);
    await tester.enterText(find.byType(TextField).last, textLines(100));
    await tester.pump();
    await tester.pump();
    expect(pageScroll(tester), 0);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('a text that does not fill (yexpand="0") grows into the free '
      'height only', (tester) async {
    await pumpText(
        tester,
        '<form col="2"><label name="comment"/>'
        '<field name="comment" yexpand="0"/>'
        '<label name="note"/><field name="note" yexpand="0" height="300"/>'
        '</form>',
        lines: 100);
    expect(pageScroll(tester), 0);
    expect(tester.getSize(textFieldOf('Comment')).height,
        inExclusiveRange(150, 300));
  }, variant: desktop);

  for (final readonly in [0, 1]) {
    testWidgets('rich text does not make the form scroll (readonly=$readonly)',
        (tester) async {
      await pumpText(
          tester,
          '<form col="2"><label name="rich"/><field name="rich" '
          'widget="richtext" readonly="$readonly"/>'
          '<label name="note"/><field name="note" height="300"/></form>',
          rich: [for (var i = 0; i < 80; i++) '<div>L$i</div>'].join());
      expect(pageScroll(tester), 0);
      expect(tester.takeException(), isNull);
    }, variant: desktop);

    testWidgets('rich text grows up to the limit (readonly=$readonly)',
        (tester) async {
      await pumpText(
          tester,
          '<form col="2"><label name="rich"/><field name="rich" '
          'widget="richtext" readonly="$readonly" yexpand="0"/></form>',
          rich: [for (var i = 0; i < 80; i++) '<div>L$i</div>'].join(),
          size: const Size(1000, 600));
      expect(tester.getSize(find.byType(QuillEditor)).height, 300);
      expect(tester.takeException(), isNull);
    }, variant: desktop);
  }

  final more = find.byKey(const ValueKey('text-more'));

  testWidgets('a long text: visible scrollbar and "more"; none at the end',
      (tester) async {
    await pumpWizard(tester, textWizard(lines: 100));
    expect(more, findsOneWidget);
    final bar = tester.widget<Scrollbar>(find.descendant(
        of: find.byType(TextOverflowHint), matching: find.byType(Scrollbar)));
    expect(bar.thumbVisibility, isTrue);
    // above the line of the field, left of the scrollbar
    final field = tester.getRect(find.byType(TextField));
    final button = tester.getRect(more);
    expect(button.bottom, lessThan(field.bottom));
    expect(button.right, lessThanOrEqualTo(field.right - 10));
    var presses = 0;
    while (more.evaluate().isNotEmpty && presses < 30) {
      await tester.tap(more);
      await tester.pumpAndSettle();
      presses++;
    }
    expect(presses, inInclusiveRange(2, 10), reason: 'a page per press');
    final position = tester
        .state<ScrollableState>(find
            .descendant(
                of: find.byType(TextField), matching: find.byType(Scrollable))
            .first)
        .position;
    expect(position.extentAfter, lessThanOrEqualTo(1));
    expect(tester.takeException(), isNull);
    // back up: it goes on below again
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(more, findsOneWidget);
  }, variant: desktop);

  testWidgets('a text that fits has no "more"', (tester) async {
    await pumpWizard(tester, textWizard());
    expect(find.byType(TextOverflowHint), findsOneWidget);
    expect(more, findsNothing);
  }, variant: desktop);

  testWidgets('"more" appears while typing and by the size of the window',
      (tester) async {
    await pumpText(tester, payment, lines: 1);
    expect(more, findsNothing);
    await tester.enterText(find.byType(TextField).last, textLines(100));
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find
            .descendant(
                of: find.byType(TextField).last,
                matching: find.byType(Scrollable))
            .first)
        .position;
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(more, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpText(tester, payment, lines: 12, size: const Size(1000, 1200));
    expect(more, findsNothing);
    tester.view.physicalSize = const Size(1000, 600);
    await tester.pumpAndSettle();
    expect(more, findsOneWidget);
  }, variant: desktop);

  testWidgets('"more" keeps the focus of the text', (tester) async {
    await pumpText(tester, payment, lines: 100);
    final field = find.byType(TextField).last;
    await tester.tap(field);
    await tester.pumpAndSettle();
    bool focused() => tester
        .state<EditableTextState>(
            find.descendant(of: field, matching: find.byType(EditableText)))
        .widget
        .focusNode
        .hasFocus;
    expect(focused(), isTrue);
    await tester.tap(more, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(focused(), isTrue);
  }, variant: desktop);

  testWidgets('the scrollbar stands beside the text', (tester) async {
    await pumpText(tester, payment, lines: 100);
    final field = find.byType(TextField).last;
    final text = tester.getRect(
        find.descendant(of: field, matching: find.byType(EditableText)));
    expect(tester.getRect(field).right - text.right,
        greaterThanOrEqualTo(textScrollbarSpace));
  }, variant: desktop);

  for (final readonly in [0, 1]) {
    testWidgets('rich text has "more" too (readonly=$readonly)',
        (tester) async {
      await pumpText(
          tester,
          '<form col="2"><label name="rich"/><field name="rich" '
          'widget="richtext" readonly="$readonly" yexpand="0"/></form>',
          rich: [for (var i = 0; i < 80; i++) '<div>L$i</div>'].join(),
          size: const Size(1000, 600));
      await tester.pumpAndSettle();
      expect(more, findsOneWidget);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, variant: desktop);
  }

  testWidgets('touch: scrollbar and "more" as well', (tester) async {
    await pumpText(tester, long, lines: 200, size: const Size(420, 700));
    expect(more, findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: const TargetPlatformVariant(
      {TargetPlatform.android, TargetPlatform.iOS}));

  final enlarge = find.byKey(const ValueKey('text-enlarge'));
  Finder key(String k) => find.byKey(ValueKey(k));

  testWidgets('enlarge (read only): the whole text, Copy', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await pumpWizard(tester, textWizard(lines: 100));
    await tester.tap(enlarge);
    await tester.pumpAndSettle();
    expect(tester.getSize(key('text-enlarged-frame')), const Size(800, 560),
        reason: '80 % of the window');
    final field = tester.widget<TextField>(key('text-enlarged'));
    expect(tester.widget<TextField>(key('text-enlarged')).scrollController!.offset,
        0, reason: 'from the start');
    expect(field.controller!.text, textLines(100));
    expect(field.readOnly, isTrue);
    expect(key('text-enlarged-ok'), findsNothing);
    await tester.tap(key('text-enlarged-copy'));
    await tester.pumpAndSettle();
    expect(clipboard, textLines(100));
    await tester.tap(key('text-enlarged-close'));
    await tester.pumpAndSettle();
    expect(key('text-enlarged'), findsNothing);
    expect(find.text('Check directories'), findsOneWidget,
        reason: 'the wizard stays open');
  }, variant: desktop);

  testWidgets('enlarge (editable): OK takes the text with on_change',
      (tester) async {
    final rpc = textForm('<form col="2"><label name="comment"/>'
        '<field name="comment"/></form>');
    await pumpForm(tester, rpc, model: 'test.form', recordId: 1);
    Iterable<FormCall> changes() =>
        rpc.calls.where((c) => c.method.contains('on_change'));

    // cancelled and unchanged: nothing happens
    for (final button in ['cancel', 'ok']) {
      await tester.tap(enlarge);
      await tester.pumpAndSettle();
      if (button == 'cancel') {
        await tester.enterText(key('text-enlarged'), 'Dropped');
      }
      await tester.tap(key('text-enlarged-$button'));
      await tester.pumpAndSettle();
      expect(find.text('Dropped'), findsNothing);
      expect(changes(), isEmpty);
    }

    await tester.tap(enlarge);
    await tester.pumpAndSettle();
    await tester.enterText(key('text-enlarged'), 'New text');
    await tester.tap(key('text-enlarged-ok'));
    await tester.pumpAndSettle();
    expect(find.text('New text'), findsOneWidget);
    expect(changes(), hasLength(1));
    expect('${changes().single.params}', contains('New text'));
    final save = tester.widget<IconButton>(find.descendant(
        of: key('toolbar-save'),
        matching: find.byType(IconButton),
        matchRoot: true));
    expect(save.onPressed, isNotNull);
  }, variant: desktop);

  testWidgets('enlarge: typed text not yet left is in the dialog',
      (tester) async {
    await pumpText(tester,
        '<form col="1"><field name="comment"/></form>', lines: 1);
    await tester.enterText(find.byType(TextField), 'Typed');
    await tester.tap(enlarge, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(key('text-enlarged')).controller!.text,
        'Typed');
    await tester.enterText(key('text-enlarged'), 'Typed more');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(key('text-enlarged'), findsNothing);
    expect(find.text('Typed'), findsOneWidget, reason: 'Escape cancels');
  }, variant: desktop);

  testWidgets('enlarge in a narrow window: full screen', (tester) async {
    await pumpText(tester,
        '<form col="1"><field name="comment"/></form>',
        size: const Size(420, 700));
    await tester.tap(enlarge);
    await tester.pumpAndSettle();
    expect(tester.getSize(key('text-enlarged')).width, 380);
    expect(tester.takeException(), isNull);
  });

  for (final readonly in [0, 1]) {
    testWidgets('enlarge rich text (readonly=$readonly)', (tester) async {
      await pumpText(
          tester,
          '<form col="1"><field name="rich" widget="richtext" '
          'readonly="$readonly"/></form>');
      await tester.tap(enlarge);
      await tester.pumpAndSettle();
      final editor = tester.widget<QuillEditor>(key('richtext-enlarged'));
      expect(editor.controller.document.toPlainText(), 'Rich\n');
      if (readonly == 0) {
        editor.controller.document.insert(0, 'Very ');
        await tester.tap(key('text-enlarged-ok'));
        await tester.pumpAndSettle();
        expect(
            tester
                .widget<QuillEditor>(key('richtext-rich'))
                .controller
                .document
                .toPlainText(),
            'Very Rich\n');
      } else {
        expect(key('text-enlarged-copy'), findsOneWidget);
        await tester.tap(key('text-enlarged-close'));
        await tester.pumpAndSettle();
      }
      expect(key('richtext-enlarged'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: desktop);
  }

  final handle = find.byKey(const ValueKey('text-resize'));

  /// Drags the [index]th handle by [dy] in small steps.
  Future<void> drag(WidgetTester tester, double dy, {int index = 0}) async {
    final gesture = await tester.startGesture(
        tester.getCenter(handle.at(index)),
        kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, dy / 10));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Future<void> doubleClick(WidgetTester tester) async {
    await tester.tap(handle.first);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(handle.first);
    await tester.pumpAndSettle();
  }

  for (final size in [const Size(1000, 700), const Size(420, 700)]) {
    testWidgets('handle: changes the height, double click resets ($size)',
        (tester) async {
      await pumpText(
          tester,
          '<form col="2"><label name="name"/><field name="name"/>'
          '<label name="comment"/><field name="comment"/></form>',
          size: size);
      double height() =>
          tester.getSize(find.byType(TextField).last).height;
      final before = height();
      await drag(tester, -200);
      expect(height(), closeTo(before - 200, 1));
      expect(tester.takeException(), isNull);
      await drag(tester, 120);
      expect(height(), closeTo(before - 80, 1));
      await drag(tester, -2000);
      expect(height(), 100, reason: 'not below the minimum');
      await doubleClick(tester);
      expect(height(), before);
      // larger than the window: wanted, the form scrolls
      await drag(tester, 200);
      expect(height(), closeTo(before + 200, 1));
      expect(pageScroll(tester), greaterThan(0));
      expect(tester.takeException(), isNull);
    }, variant: desktop);
  }

  testWidgets('handle: a smaller text leaves its space to the other',
      (tester) async {
    await pumpText(
        tester,
        '<form col="2"><label name="comment"/><field name="comment"/>'
        '<label name="note"/><field name="note"/></form>',
        lines: 2);
    final a = tester.getSize(textFieldOf('Comment')).height;
    final b = tester.getSize(textFieldOf('Note')).height;
    await drag(tester, -100);
    expect(tester.getSize(textFieldOf('Comment')).height, closeTo(a - 100, 1));
    expect(tester.getSize(textFieldOf('Note')).height, closeTo(b + 100, 1));
    expect(pageScroll(tester), 0);
  }, variant: desktop);

  testWidgets('handle: alone in a box page; kept for the session',
      (tester) async {
    const arch = '<form><notebook><page string="One" col="-1" id="a">'
        '<field name="comment"/></page></notebook></form>';
    await pumpText(tester, arch);
    double height() => tester.getSize(find.byType(TextField)).height;
    await drag(tester, -150);
    final chosen = height();
    expect(chosen, lessThan(450));
    final kept = TextAreaHeights.instance['test.form.comment'];
    expect(kept, chosen);
    // the form again (the harness clears the heights: set after it)
    await tester.pumpWidget(const SizedBox());
    await pumpText(tester, arch);
    expect(height(), greaterThan(chosen));
    TextAreaHeights.instance.set('test.form.comment', kept);
    await tester.pumpAndSettle();
    expect(height(), chosen);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('handle: keeps the focus; not below `height` of the view',
      (tester) async {
    await pumpText(tester,
        '<form col="1"><field name="comment" height="180"/></form>');
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await drag(tester, -2000);
    expect(tester.getSize(find.byType(TextField)).height, 180);
    expect(
        tester.widget<EditableText>(find.byType(EditableText)).focusNode
            .hasFocus,
        isTrue);
  }, variant: desktop);

  testWidgets('handle in the wizard', (tester) async {
    await pumpWizard(tester, textWizard());
    final before = tester.getSize(find.byType(TextField)).height;
    await drag(tester, -150);
    expect(tester.getSize(find.byType(TextField)).height,
        closeTo(before - 150, 1));
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  for (final readonly in [0, 1]) {
    testWidgets('handle of rich text (readonly=$readonly)', (tester) async {
      await pumpText(
          tester,
          '<form col="2"><label name="rich"/><field name="rich" '
          'widget="richtext" readonly="$readonly"/></form>');
      double height() => tester.getSize(find.byType(QuillEditor)).height;
      final before = height();
      await drag(tester, -150);
      expect(height(), closeTo(before - 150, 1));
      await drag(tester, 300);
      expect(height(), closeTo(before + 150, 1));
      expect(tester.takeException(), isNull);
    }, variant: desktop);
  }

  testWidgets('no handle on touch platforms', (tester) async {
    await pumpText(tester, '<form col="1"><field name="comment"/></form>');
    expect(enlarge, findsOneWidget);
    expect(handle, findsNothing);
  });

  testWidgets('no overflow at any size', (tester) async {
    await pumpText(
        tester,
        '<form col="4"><label name="name"/><field name="name"/>'
        '<label name="comment"/><field name="comment"/>'
        '<group id="g" col="2" colspan="4" yexpand="1" string="G">'
        '<label name="note"/><field name="note"/>'
        '<label name="translated"/><field name="translated"/></group></form>');
    final errors = <String>[];
    for (var width = 1400.0; width >= 320; width -= 20) {
      tester.view.physicalSize = Size(width, width < 800 ? 300 : 900);
      await tester.pump();
      final e = tester.takeException();
      if (e != null) errors.add('$width: $e');
    }
    expect(errors, isEmpty);
  }, variant: desktop);
}
