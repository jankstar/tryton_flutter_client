@Tags(['integration'])
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';

/// gzip-compressed requests against the Tryton test server, read only: a
/// large `read` (body > `encodeThreshold`) is sent with
/// `Content-Encoding: gzip` and answered correctly (trytond
/// `Request.decoded_data`).
///
///     TRYTON_PASSWORD=… flutter test --run-skipped -t integration
const _server = 'http://127.0.0.1:8000';
const _database = 'tryton';

void main() {
  final password = Platform.environment['TRYTON_PASSWORD'];

  test('a large read with a compressed request', () async {
    if (password == null) {
      markTestSkipped('TRYTON_PASSWORD not set');
      return;
    }
    final encodings = <String, Object?>{};
    final dio = Dio(RpcClient.defaultOptions())
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            encodings[options.path] = options.headers['Content-Encoding'];
            handler.next(options);
          },
        ),
      );
    final rpc = RpcClient(baseUrl: _server, dio: dio);
    final login =
        await rpc.call(_database, 'common.db.login', [
              'admin',
              {'password': password},
              'en',
            ], reAuth: false)
            as List;
    expect(encodings.values.single, isNull, reason: 'login: never gzip');
    rpc.auth = SessionAuth('admin', login[0] as int, login[1] as String);
    try {
      final ids =
          await rpc.call(_database, 'model.ir.model.field.search', [
                [],
                0,
                2000,
                null,
                <String, dynamic>{},
              ])
              as List;
      expect(
        ids.length,
        greaterThan(300),
        reason: 'enough ids for a body above the threshold',
      );
      encodings.clear();
      final rows =
          await rpc.call(_database, 'model.ir.model.field.read', [
                ids,
                ['name', 'model', 'ttype'],
                <String, dynamic>{},
              ])
              as List;
      expect(encodings.values.single, 'gzip');
      expect(rows, hasLength(ids.length));
      expect({for (final r in rows) (r as Map)['id']}, ids.toSet());
      expect((rows.first as Map)['name'], isA<String>());
    } finally {
      await rpc.call(_database, 'common.db.logout', [], reAuth: false);
    }
  });
}
