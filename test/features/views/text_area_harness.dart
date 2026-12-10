import 'package:tryton_flutter_client/core/wizard/wizard.dart';

import '../../core/model/fake_rpc.dart';
import 'form_harness.dart';

/// Multi-line text fields: a wizard and a form on fake servers.

/// [count] numbered lines.
String textLines(int count) =>
    [for (var i = 1; i <= count; i++) 'Line $i: directory checked'].join('\n');

/// A wizard with one view of [arch] (like SFirm's "check directories").
TrytonWizard textWizard({
  String arch = '<form col="2"><label name="result"/>'
      '<field name="result" readonly="1"/></form>',
  int lines = 12,
}) =>
    TrytonWizard(
      action: 'test.wiz',
      name: 'Check directories',
      session: fakeSession(FakeRpc()),
      rpc: (method, params, {context}) async =>
          switch (method.split('.').last) {
        'create' => [1, 'start', 'end'],
        'execute' => {
            'view': {
              'fields_view': {
                'model': 'test.wiz.start',
                'type': 'form',
                'arch': arch,
                'fields': {
                  'result': {'type': 'text', 'string': 'Result'},
                  'note': {'type': 'text', 'string': 'Note'},
                  'name': {'type': 'char', 'string': 'Name'},
                },
              },
              'buttons': [
                {'state': 'end', 'string': 'Close', 'default': true},
              ],
              'defaults': {
                'result': textLines(lines),
                'note': 'Note',
                'name': 'N',
              },
              'values': <String, dynamic>{},
              'state': 'start',
            }
          },
        _ => null,
      },
    );

/// A form server for [arch] (fields `name`, `comment`, `note`, `rich`,
/// `partner`; the partner's form has a text too).
FakeFormRpc textForm(String arch, {int lines = 12, String? rich}) => FakeFormRpc({
      'model.test.form.fields_view_get': (_) => formView(arch, {
            'name': {'type': 'char', 'string': 'Name'},
            'comment': {
              'type': 'text',
              'string': 'Comment',
              'on_change': ['comment'],
            },
            'note': {'type': 'text', 'string': 'Note'},
            'translated': {
              'type': 'text',
              'string': 'Translated',
              'translate': true
            },
            'rich': {'type': 'text', 'string': 'Rich'},
            'partner': {
              'type': 'many2one',
              'string': 'Partner',
              'relation': 'test.party'
            },
          }),
      'model.test.form.read': (_) => [
            {
              'id': 1,
              '_timestamp': '1',
              'name': 'N',
              'comment': textLines(lines),
              'note': 'Note',
              'translated': 'T',
              'rich': rich ?? '<div>Rich</div>',
              'partner': 5,
              'partner.': {'rec_name': 'P5'},
            }
          ],
      'model.test.party.fields_view_get': (_) => formView(
            '<form><label name="comment"/><field name="comment" colspan="3"/></form>',
            {
              'comment': {'type': 'text', 'string': 'Comment'}
            }),
      'model.test.party.read': (_) => [
            {'id': 5, 'rec_name': 'P5', 'comment': textLines(lines), '_timestamp': '1'}
          ],
      'model.test.form.on_change': (_) => [<String, dynamic>{}],
      'model.test.form.resources': (_) => <String, dynamic>{},
      'model.ir.model.search_read': (_) => <dynamic>[],
      'model.ir.model.get_notification': (_) => <String, dynamic>{},
    });
