// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';

import 'form_harness.dart';

/// M10 (Python 8.2 `screen_readonly`): a screen read only by its
/// `readonly` attribute (action, many2one popup of a read-only field,
/// search window) shows no `<button>`s – in the form (grid and footer) and
/// in the list (button columns, `multiple` footer); missing rights do not
/// hide them.
void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
  final fields = {
    'name': {'type': 'char', 'string': 'Name'},
    'code': {'type': 'char', 'string': 'Code'},
  };

  FakeFormRpc server() => FakeFormRpc({
        'model.test.party.fields_view_get': (p) => p[1] == 'tree'
            ? {
                'type': 'tree',
                'view_id': 10,
                'arch': '<tree><field name="name"/>'
                    '<button name="check" string="Check"/>'
                    '<button name="run" string="Run" multiple="1"/></tree>',
                'fields': fields,
              }
            : {
                'type': 'form',
                'view_id': 11,
                'arch': '<form><field name="name"/>'
                    '<group id="g" col="4"><field name="code"/>'
                    '<button name="inner" string="Inner"/></group>'
                    '<button name="do_it" string="Do it"/></form>',
                'fields': fields,
              },
        'model.test.party.search': (_) => [1, 2],
        'model.test.party.search_count': (_) => 2,
        'model.test.party.read': (p) => [
              for (final id in p[0] as List)
                {
                  'id': id,
                  'name': 'N$id',
                  'code': 'C$id',
                  'rec_name': 'N$id',
                  '_timestamp': '1',
                }
            ],
        'model.test.party.view_toolbar_get': (_) => <String, dynamic>{},
        'model.ir.model.search_read': (_) => <dynamic>[],
        'model.ir.model.get_notification': (_) => <String, dynamic>{},
        'model.test.party.resources': (_) => <String, dynamic>{},
      });

  for (final readonly in [false, true]) {
    testWidgets('form of a screen ${readonly ? '' : 'not '}read only: buttons '
        '${readonly ? 'left out' : 'shown'}', (tester) async {
      await pumpScreen(
          tester,
          server(),
          ScreenAttributes('test.party',
              mode: const ['form'], resId: 1, readonly: readonly));
      expect(find.text('Do it'), readonly ? findsNothing : findsOneWidget,
          reason: 'footer');
      expect(find.text('Inner'), readonly ? findsNothing : findsOneWidget,
          reason: 'in the grid');
      expect(textFieldOf('Code'), findsOneWidget, reason: 'fields stay');
    }, variant: desktop);

    testWidgets('list of a screen ${readonly ? '' : 'not '}read only: button '
        'columns and multiple buttons ${readonly ? 'left out' : 'shown'}',
        (tester) async {
      await pumpScreen(
          tester,
          server(),
          ScreenAttributes('test.party',
              mode: const ['tree'], readonly: readonly));
      expect(find.text('N1'), findsOneWidget);
      expect(find.byKey(const ValueKey('header-button:1')),
          readonly ? findsNothing : findsOneWidget);
      expect(find.byKey(const ValueKey('multi-button-run')),
          readonly ? findsNothing : findsOneWidget);
    }, variant: desktop);
  }
}
