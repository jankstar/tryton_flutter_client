import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';
import 'package:tryton_flutter_client/features/views/screen_widget.dart';

import 'form_harness.dart';

/// The columns of a list stay filled after the form (Python list view:
/// every shown cell loads its field with `record[name]`): the billing unit
/// list of real_estate has `name` (a function field) only in the list,
/// the first column `company` also in the form – after the form view was
/// loaded, the eager read of `company` (fields of all its views) left
/// `name` out, and „Reload“ (new records) showed it empty except for the
/// edited row.
void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
  const attributes = ScreenAttributes(
    'test.unit',
    mode: ['tree', 'form'],
    limit: 1000,
  );
  const ids = [1, 2, 3, 4, 5, 6];

  FakeFormRpc server() => FakeFormRpc({
    'model.test.unit.fields_view_get': (p) => p[1] == 'tree'
        ? {
            'type': 'tree',
            'view_id': 10,
            'arch':
                '<tree><field name="company"/>'
                '<field name="start_date"/><field name="name"/>'
                '<field name="state"/></tree>',
            'fields': {
              for (final f in ['company', 'start_date', 'name', 'state'])
                f: _fields[f],
            },
          }
        : {
            ...formView(
              '<form><field name="company"/><field name="start_date"/>'
              '<field name="description"/><field name="state"/></form>',
              {
                for (final f in [
                  'company',
                  'start_date',
                  'description',
                  'state',
                ])
                  f: _fields[f],
              },
            ),
            'view_id': 11,
          },
    'model.test.unit.search': (_) => ids,
    'model.test.unit.search_count': (_) => ids.length,
    'model.test.unit.read': (p) => [
      for (final id in p[0] as List)
        {
          'id': id,
          if ((p[1] as List).contains('company.rec_name'))
            'company.': {'rec_name': 'ACME'},
          for (final f in p[1] as List)
            if (f != 'company.rec_name')
              f as String: switch (f) {
                'company' => 1,
                'start_date' => null,
                'name' => 'Unit $id',
                'description' => 'Description $id',
                'state' => 'draft',
                'rec_name' => 'Unit $id',
                '_timestamp' => '1',
                '_write' || '_delete' => true,
                _ => null,
              },
        },
    ],
    'model.test.unit.write': (_) => null,
    'model.test.unit.view_toolbar_get': (_) => <String, dynamic>{},
    'model.test.unit.resources': (_) => <String, dynamic>{},
    'model.ir.model.search_read': (_) => <dynamic>[],
    'model.ir.model.get_notification': (_) => <String, dynamic>{},
  });

  List<String> namesShown() => [
    for (final id in ids)
      if (find.text('Unit $id').evaluate().isNotEmpty) 'Unit $id',
  ];

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await pumpFrames(tester, 20);
  }

  testWidgets('form, change, back to the list, reload: every column of every '
      'row filled, with few reads', (tester) async {
    final rpc = server();
    await pumpScreen(tester, rpc, attributes, settle: false);
    await pumpFrames(tester, 20);
    expect(namesShown(), [for (final id in ids) 'Unit $id']);

    // a row into the form, a field changed, back to the list
    await tester.tap(find.text('Unit 2'));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 10));
    await pumpFrames(tester, 10);
    await tapKey(tester, 'toolbar-switch');
    final description = textFieldOf('Description');
    await tester.enterText(description, 'Changed');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFrames(tester, 10);
    await tapKey(tester, 'toolbar-switch');
    if (find.byKey(const ValueKey('dialog-yes')).evaluate().isNotEmpty) {
      await tapKey(tester, 'dialog-yes');
    }
    expect(namesShown(), [
      for (final id in ids) 'Unit $id',
    ], reason: 'back in the list');

    // reload: new records, all columns again
    final before = rpc.named('model.test.unit.read').length;
    await tapKey(tester, 'toolbar-reload');
    if (find.byKey(const ValueKey('dialog-yes')).evaluate().isNotEmpty) {
      await tapKey(tester, 'dialog-yes');
    }
    await pumpFrames(tester, 20);
    expect(namesShown(), [
      for (final id in ids) 'Unit $id',
    ], reason: 'after reload');
    expect(find.text('ACME'), findsNWidgets(ids.length));
    final reads = rpc.named('model.test.unit.read').skip(before).toList();
    expect(
      reads.length,
      lessThanOrEqualTo(2),
      reason:
          'one read per field group for all rows, not one per row: '
          '${[for (final r in reads) r.params]}',
    );
    for (final r in reads) {
      expect(
        (r.params[0] as List).length,
        ids.length,
        reason: 'all rows in one read',
      );
    }
  }, variant: desktop);

  testWidgets('records cancelled and reloaded (same records): the cells ask '
      'again, one read for all rows', (tester) async {
    final rpc = server();
    late TrytonScreen screen;
    await pumpApp(
        tester,
        rpc,
        ScreenWidget(
            attributes: attributes,
            title: 'Units',
            onScreen: (s) => screen = s),
        settle: false);
    await pumpFrames(tester, 20);
    // the form view loaded: `company` belongs to both views now
    await tester.runAsync(() => screen.addViewId(null, 'form'));
    await pumpFrames(tester, 5);
    expect(namesShown(), [for (final id in ids) 'Unit $id']);

    final before = rpc.named('model.test.unit.read').length;
    await tester.runAsync(() => screen.reload(ids));
    await pumpFrames(tester, 20);
    expect(namesShown(), [for (final id in ids) 'Unit $id']);
    final reads = rpc.named('model.test.unit.read').skip(before).toList();
    expect(reads.where((r) => (r.params[1] as List).contains('name')),
        hasLength(1),
        reason: 'name of all rows in one read');
  }, variant: desktop);
}

const _fields = {
  'company': {
    'type': 'many2one',
    'string': 'Company',
    'relation': 'test.company',
    'loading': 'lazy',
  },
  'start_date': {'type': 'date', 'string': 'Start Date', 'loading': 'eager'},
  'name': {'type': 'char', 'string': 'Name', 'loading': 'lazy'},
  'description': {'type': 'char', 'string': 'Description', 'loading': 'eager'},
  'state': {
    'type': 'selection',
    'string': 'State',
    'selection': [
      ['draft', 'Draft'],
      ['done', 'Done'],
    ],
    'loading': 'eager',
  },
};
