import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tryton_flutter_client/app.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';
import 'package:tryton_flutter_client/core/session/session.dart';
import 'package:tryton_flutter_client/core/session/session_store.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/model/model_service.dart';

import '../views/form_harness.dart';

class _NoStore implements SessionStore {
  @override
  Future<StoredSession?> read([String? key]) async => null;
  @override
  Future<void> write(StoredSession session) async {}
  @override
  Future<void> delete([String? key]) async {}
}

class _Session extends TrytonSession {
  _Session(FakeFormRpc rpc) : super(rpcClient: rpc, store: _NoStore());
  @override
  Future<bool> restore([String? key]) async => true;
}

/// The form of [keyboardServer] in a tab.
const keyboardForm = ScreenAttributes('test.form', mode: ['form'], resId: 1);

/// A fake server with a form as the keyboard covers it: grid, notebook
/// with a list and a text that take the free height, a field below.
FakeFormRpc keyboardServer() {
  const fields = {
    'name': {'type': 'char', 'string': 'Name'},
    'code': {'type': 'char', 'string': 'Code'},
    'party': {'type': 'many2one', 'string': 'Party', 'relation': 'test.line'},
    'lines': {'type': 'one2many', 'string': 'Lines', 'relation': 'test.line'},
    'note': {'type': 'text', 'string': 'Note'},
    'last': {'type': 'char', 'string': 'Last'},
  };
  return FakeFormRpc({
    'model.res.user.get_preferences': (_) => {
          'language': 'en',
          'status_bar': 'Administrator',
          'pyson_menu': jsonEncode({
            'type': 'ir.action.act_window',
            'res_model': 'ir.ui.menu',
            'views': [
              [3, 'tree']
            ],
            'pyson_domain': '[]',
            'pyson_context': '{}',
          }),
        },
    'model.ir.ui.menu.fields_view_get': (_) => {
          'type': 'tree',
          'view_id': 3,
          'arch': '<tree><field name="name"/></tree>',
          'fields': {
            'name': {'type': 'char', 'string': 'Menu'},
          },
        },
    'model.ir.ui.menu.search': (_) => [1],
    'model.ir.ui.menu.read': (p) => [
          for (final id in p[0] as List)
            {'id': id, 'name': 'Parties', '_timestamp': '1'}
        ],
    'model.test.form.fields_view_get': (_) => formView(
        '<form col="4"><label name="name"/><field name="name"/>'
        '<label name="code"/><field name="code"/>'
        '<label name="party"/><field name="party"/><newline/>'
        '<notebook colspan="4"><page string="General" id="general" col="2">'
        '<field name="lines" colspan="2"/>'
        '<label name="note"/><field name="note"/></page>'
        '<page string="Other" id="other"><label name="code"/>'
        '<field name="code"/></page></notebook>'
        '<label name="last"/><field name="last"/></form>',
        fields),
    'model.test.form.read': (_) => [
          {
            'id': 1,
            'name': 'Contract',
            'code': 'C1',
            'party': null,
            'lines': [11, 12],
            'note': 'A note',
            'last': 'End',
            '_timestamp': '1',
          }
        ],
    'model.test.form.resources': (_) => <String, dynamic>{},
    'model.test.line.fields_view_get': (p) => p[1] == 'tree'
        ? {
            'type': 'tree',
            'view_id': 5,
            'arch': '<tree><field name="name"/></tree>',
            'fields': {
              'name': {'type': 'char', 'string': 'Name'},
            },
          }
        : {
            ...formView(
                '<form col="2"><label name="name"/><field name="name"/>'
                '<label name="remark"/><field name="remark"/></form>',
                {
                  'name': {'type': 'char', 'string': 'Name'},
                  'remark': {'type': 'text', 'string': 'Remark'},
                }),
            'view_id': 6,
          },
    'model.test.line.read': (p) => [
          for (final id in p[0] as List)
            {'id': id, 'name': 'L$id', 'remark': '', '_timestamp': '1'}
        ],
    'model.test.line.search': (_) => [11, 12],
    'model.test.line.search_count': (_) => 2,
    'model.ir.model.search_read': (_) => <dynamic>[],
    // all rights: without an answer the forms are read only
    'model.ir.model.access.get_access': (p) => {
          for (final model in p[0] as List)
            '$model': {'read': 1, 'write': 1, 'create': 1, 'delete': 1}
        },
    'model.ir.model.get_notification': (_) => <String, dynamic>{},
  });
}

/// The whole app, logged in, on [rpc].
Widget keyboardApp(FakeFormRpc rpc) {
  final svc = ModelService(
      rpc: rpc,
      getContext: () => {'language': 'en'},
      getDatabase: () => 'test');
  return ProviderScope(
    overrides: [
      rpcClientProvider.overrideWithValue(rpc),
      modelServiceProvider.overrideWithValue(svc),
      sessionProvider.overrideWithValue(_Session(rpc)),
    ],
    child: const TrytonFlutterClientApp(),
  );
}
