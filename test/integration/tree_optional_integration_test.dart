@Tags(['integration'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';
import 'package:tryton_flutter_client/core/xml/form_xml_parser.dart';
import 'package:tryton_flutter_client/core/xml/view_definition.dart';
import 'package:tryton_flutter_client/features/views/tree_view.dart';

/// Optional columns against the 8.2 test server (MIGRATION-8.2 M3):
/// a column is shown/hidden with `set_optional` in the format of the
/// client (`optionalFields`, a list per field) and is still so after
/// reloading the view (`fields_view_get` puts the stored value into the
/// arch per occurrence). Writes the admin's column choice of the party
/// list and restores it afterwards.
///
///     TRYTON_PASSWORD=… TRYTON_WRITE_TEST=1 \\
///       flutter test --run-skipped -t integration \\
///       test/integration/tree_optional_integration_test.dart
const _database = 'tryton';
const _model = 'party.party';

void main() {
  test('optional column on/off is kept after reloading the view', () async {
    final password = Platform.environment['TRYTON_PASSWORD'];
    if (password == null || Platform.environment['TRYTON_WRITE_TEST'] != '1') {
      markTestSkipped('TRYTON_PASSWORD and TRYTON_WRITE_TEST=1 needed');
      return;
    }
    HttpOverrides.global = null;
    final rpc = RpcClient(baseUrl: 'http://127.0.0.1:8000/');
    final version = await rpc.serverVersion();
    expect(version.split('.').take(2).join('.'), '8.2',
        reason: 'the test server must run the series of this branch');
    final login = await rpc.call(_database, 'common.db.login', [
      'admin',
      {'password': password},
      'en'
    ], reAuth: false) as List;
    rpc.auth = SessionAuth('admin', login[0] as int, login[1] as String);

    Future<(int, List<TreeColumn>)> view() async {
      rpc.cache.clear('model.$_model.fields_view_get');
      final v = await rpc.call(_database, 'model.$_model.fields_view_get',
          [null, 'tree', <String, dynamic>{}], reAuth: false) as Map;
      final tree = TreeXmlParser().parse(
          v['arch'] as String, Map<String, dynamic>.from(v['fields'] as Map));
      return (v['view_id'] as int, tree.columns);
    }

    Future<void> setOptional(int viewId, Map<String, List<bool>> fields) =>
        rpc.call(_database, 'model.ir.ui.view_tree_optional.set_optional',
            [viewId, fields, <String, dynamic>{}], reAuth: false);

    Future<List<int>> stored(int viewId) async => [
          for (final id in await rpc.call(
              _database,
              'model.ir.ui.view_tree_optional.search',
              [
                [
                  ['view', '=', viewId],
                  ['user', '=', login[0]],
                ],
                0,
                null,
                null,
                <String, dynamic>{}
              ],
              reAuth: false) as List)
            id as int
        ];

    final (viewId, before) = await view();
    final existing = await stored(viewId);
    final optional = [
      for (final c in before)
        if (c.optional != null && !c.isButton) c
    ];
    expect(optional, isNotEmpty, reason: 'the party list has optional columns');
    final original = optionalFields(before, const {});
    final column = optional.first;
    final wasHidden = column.optional!;
    try {
      // toggle the first optional column like the column menu does
      await setOptional(
          viewId, optionalFields(before, {column.key: !wasHidden}));
      final (_, toggled) = await view();
      final after = toggled.firstWhere((c) => c.key == column.key);
      expect(after.optional, !wasHidden,
          reason: '${column.key} stored and back in the arch');
      for (final c in toggled) {
        if (c.optional != null && !c.isButton && c.key != column.key) {
          expect(c.optional,
              before.firstWhere((b) => b.key == c.key).optional,
              reason: 'the other optional columns stay (${c.key})');
        }
      }

      // and back
      await setOptional(
          viewId, optionalFields(toggled, {column.key: wasHidden}));
      final (_, back) = await view();
      expect(back.firstWhere((c) => c.key == column.key).optional, wasHidden);
    } finally {
      // cleanup: the former values, and no records the test created
      await setOptional(viewId, original);
      final created = [
        for (final id in await stored(viewId))
          if (!existing.contains(id)) id
      ];
      if (created.isNotEmpty) {
        await rpc.call(_database, 'model.ir.ui.view_tree_optional.delete',
            [created, <String, dynamic>{}], reAuth: false);
      }
      await rpc.call(_database, 'common.db.logout', [], reAuth: false);
    }
  });
}
