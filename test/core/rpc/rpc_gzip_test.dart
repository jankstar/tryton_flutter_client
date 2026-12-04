import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';

/// A request as the server got it.
class _Received {
  _Received(this.path, this.encoding, this.raw, this.body);
  final String path;
  final String? encoding;
  final List<int> raw;
  final String body;
}

/// gzip of RPC requests and responses (Python `jsonrpc.Transport`:
/// `accept_gzip_encoding`, `encode_threshold` 1400 with a session) against
/// a local HTTP server – real sockets, so no `testWidgets` in this file.
void main() {
  late HttpServer server;
  late List<_Received> received;
  late RpcClient rpc;

  /// The server's answer: the request's params echoed back as result
  /// ([large]: a big result, gzip-compressed when the client accepts it).
  var large = false;

  setUp(() async {
    received = [];
    large = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await request.fold<List<int>>([], (a, b) => a..addAll(b));
      final encoding = request.headers.value('content-encoding');
      final text = utf8.decode(encoding == 'gzip' ? gzip.decode(raw) : raw);
      received.add(_Received(request.uri.path, encoding, raw, text));
      final json = jsonDecode(text) as Map;
      final result = large
          ? [
              for (var i = 0; i < 2000; i++) {'id': i, 'name': 'Record $i'},
            ]
          : json['params'];
      final answer = utf8.encode(
        jsonEncode({'id': json['id'], 'result': result}),
      );
      final response = request.response..headers.contentType = ContentType.json;
      final accepts =
          request.headers.value('accept-encoding')?.contains('gzip') ?? false;
      if (large && accepts) {
        response.headers.set('content-encoding', 'gzip');
        response.add(gzip.encode(answer));
      } else {
        response.add(answer);
      }
      await response.close();
    });
    rpc = RpcClient(baseUrl: 'http://127.0.0.1:${server.port}');
  });

  tearDown(() => server.close(force: true));

  const session = SessionAuth('admin', 1, 'token');
  final bigParams = [
    [for (var i = 0; i < 500; i++) i],
    ['name', 'rec_name'],
    <String, dynamic>{},
  ];

  test('small body with a session: sent as text', () async {
    rpc.auth = session;
    final result = await rpc.call('db', 'model.party.party.read', [
      [1],
      ['name'],
      <String, dynamic>{},
    ]);
    expect(received.single.encoding, isNull);
    expect(utf8.decode(received.single.raw), received.single.body);
    expect(result, [
      [1],
      ['name'],
      <String, dynamic>{},
    ]);
  });

  test(
    'large body with a session: gzip with header, unpacked identical',
    () async {
      rpc.auth = session;
      final result = await rpc.call('db', 'model.party.party.read', bigParams);
      final r = received.single;
      expect(r.path, '/db/rpc/');
      expect(r.encoding, 'gzip');
      expect(r.body.length, greaterThan(RpcClient.encodeThreshold));
      expect(r.raw.length, lessThan(r.body.length), reason: 'compressed');
      final json = jsonDecode(r.body) as Map;
      expect(json.keys, [
        'id',
        'method',
        'params',
      ], reason: 'the JSON-RPC 1.0 body unchanged');
      expect(json['method'], 'model.party.party.read');
      expect(json['params'], jsonDecode(jsonEncode(bigParams)));
      expect(result, jsonDecode(jsonEncode(bigParams)));
    },
  );

  test('without a session: never compressed', () async {
    await rpc.call('db', 'model.party.party.read', bigParams);
    expect(received.single.encoding, isNull);
  });

  test('login and server calls are never compressed', () async {
    rpc.auth = session; // e.g. the re-login of an expired session
    await rpc.call('db', 'common.db.login', [
      'admin',
      {'password': 'x' * 3000},
      'en',
    ], reAuth: false);
    expect(received.single.encoding, isNull);
    await rpc.listDatabases();
    await rpc.serverVersion();
    expect(received.map((r) => r.encoding), [null, null, null]);
  });

  test('switched off (web): sent as text', () async {
    rpc.auth = session;
    RpcClient.compressRequests = false;
    addTearDown(() => RpcClient.compressRequests = true);
    await rpc.call('db', 'model.party.party.read', bigParams);
    expect(received.single.encoding, isNull);
  });

  test('a gzip answer is unpacked', () async {
    rpc.auth = session;
    large = true;
    final result =
        await rpc.call('db', 'model.party.party.read', [
              [1],
              ['name'],
              <String, dynamic>{},
            ])
            as List;
    expect(result, hasLength(2000));
    expect(result.last, {'id': 1999, 'name': 'Record 1999'});
  });
}
