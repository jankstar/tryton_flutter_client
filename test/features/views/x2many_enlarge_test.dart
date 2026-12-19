import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';
import 'package:tryton_flutter_client/features/shell/tab_manager.dart';
import 'package:tryton_flutter_client/features/views/embedded_tree_widget.dart';
import 'package:tryton_flutter_client/features/views/form_dialog.dart';

import 'form_harness.dart';

/// „Enlarge“ of an x2many widget (spec T10, a deliberate extension): the
/// same child group in a large dialog.
void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

  FakeFormRpc server({
    List<int> ids = const [11, 12, 13],
    String attrs = '',
    String treeAttrs = '',
    String type = 'one2many',
  }) =>
      FakeFormRpc({
        'model.test.form.fields_view_get': (_) =>
            formView('<form><field name="lines" $attrs/></form>', {
              'lines': {
                'type': type,
                'string': 'Lines',
                'relation': 'test.line',
              },
            }),
        'model.test.form.read': (_) => [
              {'id': 1, '_timestamp': '1', 'lines': ids}
            ],
        'model.test.form.write': (_) => null,
        'model.test.line.fields_view_get': (p) => p[1] == 'tree'
            ? {
                'type': 'tree',
                'view_id': 5,
                'arch': '<tree $treeAttrs><field name="name"/></tree>',
                'fields': {
                  'name': {'type': 'char', 'string': 'Name'},
                },
              }
            : {
                ...formView('<form><field name="name"/></form>', {
                  'name': {'type': 'char', 'string': 'Name'},
                }),
                'view_id': 6,
              },
        'model.test.line.read': (p) => [
              for (final id in p[0] as List)
                {'id': id, 'name': 'L$id', '_timestamp': '1'}
            ],
        'model.test.line.default_get': (_) => {'name': 'New line'},
        'model.ir.model.search_read': (_) => <dynamic>[],
        'model.ir.model.get_notification': (_) => <String, dynamic>{},
        'model.test.form.resources': (_) => <String, dynamic>{},
      });

  final frame = find.byKey(const ValueKey('enlarged-frame'));
  final enlarged = find.byKey(const ValueKey('x2m-enlarged'));
  final embedded = find.byKey(const ValueKey('x2m_lines'));
  Finder within(Finder of, Finder matching) =>
      find.descendant(of: of, matching: matching);
  Finder key(Finder of, String name) => within(of, find.byKey(ValueKey(name)));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 10));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tap(tester, key(embedded, 'x2m-enlarge'));
    expect(enlarged, findsOneWidget);
  }

  Future<void> shrink(WidgetTester tester) async {
    await tap(tester, key(enlarged, 'x2m-shrink'));
    expect(enlarged, findsNothing);
  }

  String position(WidgetTester tester, Finder of) =>
      tester.widget<Text>(key(of, 'x2m-position')).data!;

  VoidCallback? action(WidgetTester tester, Finder of, String name) => tester
      .widget<IconButton>(within(key(of, name), find.byType(IconButton)))
      .onPressed;

  testWidgets('the button is the last of the header; the dialog shows the '
      'same records of the same group, no cascade', (tester) async {
    final rpc = server();
    await pumpForm(tester, rpc, model: 'test.form', recordId: 1);
    final button = tester.getRect(key(embedded, 'x2m-enlarge'));
    expect(button.left,
        greaterThan(tester.getRect(key(embedded, 'x2m-undelete')).right - 1));
    final views = rpc.named('model.test.line.fields_view_get').length;
    final reads = rpc.named('model.test.line.read').length;

    await open(tester);
    for (final text in ['L11', 'L12', 'L13']) {
      expect(within(enlarged, find.text(text)), findsOneWidget);
    }
    final small = tester.widget<EmbeddedTreeWidget>(embedded);
    final large = tester.widget<EmbeddedTreeWidget>(enlarged);
    expect(large.parent, same(small.parent));
    expect(large.node, same(small.node));
    expect(rpc.named('model.test.line.fields_view_get').length, views);
    expect(rpc.named('model.test.line.read').length, reads);

    expect(key(enlarged, 'x2m-enlarge'), findsNothing);
    expect(
        tester.widget<Text>(find.byKey(const ValueKey('x2m-enlarged-title'))).data,
        'Lines');
    await shrink(tester);
    expect(key(embedded, 'x2m-enlarge'), findsOneWidget);
  }, variant: desktop);

  testWidgets('many2many has the button too', (tester) async {
    await pumpForm(tester, server(type: 'many2many'),
        model: 'test.form', recordId: 1);
    await open(tester);
    expect(key(enlarged, 'x2m-add-entry'), findsOneWidget);
    await shrink(tester);
  }, variant: desktop);

  testWidgets('narrow: the button is in the „More“ menu; the dialog fills '
      'the window, „Shrink“ is always shown', (tester) async {
    await pumpForm(tester, server(),
        model: 'test.form', recordId: 1, size: const Size(360, 800));
    expect(key(embedded, 'x2m-enlarge'), findsNothing);
    await tap(tester, key(embedded, 'x2m-more'));
    await tap(tester, find.byKey(const ValueKey('x2m-more-enlarge')));
    expect(enlarged, findsOneWidget);
    expect(frame, findsNothing);
    final dialog = find.ancestor(of: enlarged, matching: find.byType(Dialog));
    expect(tester.getSize(within(dialog, find.byType(Material)).first),
        const Size(360, 800));
    await shrink(tester);
  }, variant: desktop);

  testWidgets('size: 95 % of the window, at least 16 px margin inside the '
      'safe area', (tester) async {
    await pumpForm(tester, server(), model: 'test.form', recordId: 1);
    await open(tester);
    expect(tester.getSize(frame),
        const Size(1400 * enlargedDialogFactor, 1000 * enlargedDialogFactor));
    expect(tester.getCenter(frame), const Offset(700, 500));

    // iPad portrait with status bar and home indicator
    tester.view.physicalSize = const Size(744, 1133);
    tester.view.padding = const FakeViewPadding(top: 40, bottom: 34);
    await tester.pumpAndSettle();
    final rect = tester.getRect(frame);
    expect(rect.width, closeTo(744 * enlargedDialogFactor, 0.01));
    expect(rect.left, greaterThanOrEqualTo(16));
    expect(rect.top, greaterThanOrEqualTo(40 + 16));
    expect(rect.bottom, lessThanOrEqualTo(1133 - 34 - 16));
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('not closed by a click beside it, but by Escape and Back',
      (tester) async {
    await pumpForm(tester, server(), model: 'test.form', recordId: 1);
    await open(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(enlarged, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(enlarged, findsNothing);

    await open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(enlarged, findsNothing);
    expect(embedded, findsOneWidget, reason: 'the form stays');
  }, variant: desktop);

  testWidgets('the selection goes into the dialog and back', (tester) async {
    await pumpForm(tester, server(), model: 'test.form', recordId: 1);
    await tap(tester, key(embedded, 'x2m-check-12'));
    await tap(tester, key(embedded, 'x2m-check-13'));
    expect(position(tester, embedded), '2#2/3');
    await open(tester);
    expect(position(tester, enlarged), '2#2/3');
    await tap(tester, within(enlarged, find.text('L11')));
    expect(position(tester, enlarged), '1/3');
    await shrink(tester);
    expect(position(tester, embedded), '1/3');
  }, variant: desktop);

  testWidgets('a record far down the list keeps selected', (tester) async {
    await pumpForm(tester, server(ids: [for (var i = 1; i <= 150; i++) i]),
        model: 'test.form', recordId: 1);
    await open(tester);
    await tap(tester, key(enlarged, 'x2m-previous')); // the last shown row
    // the rest is rendered while scrolling
    await tap(tester, key(enlarged, 'x2m-switch'));
    for (var i = 0; i < 20; i++) {
      await tap(tester, key(enlarged, 'x2m-next'));
    }
    final at = position(tester, enlarged);
    expect(at, '120/150');
    await tap(tester, key(enlarged, 'x2m-switch'));
    await shrink(tester);
    expect(position(tester, embedded), startsWith('120/'));
  }, variant: desktop);

  testWidgets('inline form: the record goes into the dialog, mode and '
      'record come back; typed text is written before', (tester) async {
    final rpc = server();
    await pumpForm(tester, rpc, model: 'test.form', recordId: 1);
    await tap(tester, within(embedded, find.text('L12')));
    await tap(tester, key(embedded, 'x2m-switch'));
    Finder input(Finder of) => within(of, find.byType(TextField));
    String text(Finder of) =>
        tester.widget<TextField>(input(of)).controller!.text;
    await tester.enterText(input(embedded), 'typed');
    await open(tester);
    expect(position(tester, enlarged), '2/3');
    expect(text(enlarged), 'typed');

    await tester.enterText(input(enlarged), 'large');
    await shrink(tester);
    expect(text(embedded), 'large');

    await open(tester);
    await tap(tester, key(enlarged, 'x2m-next'));
    await shrink(tester);
    expect(position(tester, embedded), '3/3');
    expect(text(embedded), 'L13');

    // the table in the dialog → the table afterwards
    await open(tester);
    await tap(tester, key(enlarged, 'x2m-switch'));
    await shrink(tester);
    expect(position(tester, embedded), '3/3');
    expect(within(embedded, find.text('large')), findsOneWidget);

    await tester.tap(find.byIcon(Icons.save));
    await tester.pumpAndSettle();
    expect(rpc.named('model.test.form.write').single.params[1], {
      'lines': [
        ['add', [12]], // (like Python `O2MField.get`)
        ['write', [12], {'name': 'large'}]
      ]
    });
  }, variant: desktop);

  testWidgets('editable table: a cell changed, a new and a deleted record in '
      'the dialog are shown embedded and saved with the parent',
      (tester) async {
    final rpc = server(treeAttrs: 'editable="1"');
    await pumpForm(tester, rpc, model: 'test.form', recordId: 1);
    await open(tester);
    await tap(tester, within(enlarged, find.text('L11')));
    await tester.enterText(within(enlarged, find.byType(TextField)), 'changed');
    await tap(tester, within(enlarged, find.text('L13')));
    await tap(tester, key(enlarged, 'x2m-delete'));
    await tap(tester, key(enlarged, 'x2m-new'));
    // left open: the cell is written by „Shrink“
    await tester.enterText(within(enlarged, find.byType(TextField)), 'added');
    await shrink(tester);

    expect(within(embedded, find.text('changed')), findsOneWidget);
    expect(within(embedded, find.text('added')), findsOneWidget);
    await tap(tester, within(embedded, find.text('L13')));
    expect(action(tester, embedded, 'x2m-undelete'), isNotNull,
        reason: 'marked as deleted');

    await tester.tap(find.byIcon(Icons.save));
    await tester.pumpAndSettle();
    final commands = (rpc.named('model.test.form.write').single.params[1]
        as Map)['lines'].toString();
    expect(commands, contains('[write, [11], {name: changed}]'));
    expect(commands, contains('name: added'));
    expect(commands, contains('[delete, [13]]'));
  }, variant: desktop);

  testWidgets('a readonly field: the button is active, New and Delete are '
      'disabled in the dialog too', (tester) async {
    await pumpForm(tester, server(attrs: 'readonly="1"'),
        model: 'test.form', recordId: 1);
    await open(tester);
    await tap(tester, within(enlarged, find.text('L11')));
    expect(tester.widget<EmbeddedTreeWidget>(enlarged).readOnly, isTrue);
    expect(action(tester, enlarged, 'x2m-new'), isNull);
    expect(action(tester, enlarged, 'x2m-delete'), isNull);
    expect(action(tester, enlarged, 'x2m-open'), isNotNull, reason: 'view only');
    await shrink(tester);
  }, variant: desktop);

  testWidgets('a tab opened from the dialog: the dialog closes',
      (tester) async {
    await pumpForm(tester, server(), model: 'test.form', recordId: 1);
    await open(tester);
    ProviderScope.containerOf(tester.element(enlarged))
        .read(tabsProvider.notifier)
        .openTab(title: 'Other', attributes: ScreenAttributes('test.other'));
    await tester.pumpAndSettle();
    expect(enlarged, findsNothing);
  }, variant: desktop);
}
