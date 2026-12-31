import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/config/tryton_config.dart';
import 'package:tryton_flutter_client/core/rpc/bus_service.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_exceptions.dart';
import 'package:tryton_flutter_client/core/rpc/tls.dart';

/// `ca_certs` and `known_hosts` with a real TLS server (spec T12). The
/// certificates are made for the test (openssl); no `testWidgets` here:
/// its fake HTTP answers 400.
void main() {
  late Directory temp;
  late HttpServer server;
  late bool openssl;
  final paths = <String>[];

  bool certificate(String name, String subjectAltName) {
    try {
      return Process.runSync('openssl', [
            ...['req', '-x509', '-newkey', 'rsa:2048', '-nodes'],
            ...['-days', '30', '-subj', '/CN=$name'],
            ...['-keyout', '${temp.path}/$name.key'],
            ...['-out', '${temp.path}/$name.pem'],
            ...['-addext', 'subjectAltName=$subjectAltName'],
            ...['-addext', 'extendedKeyUsage=serverAuth'],
          ]).exitCode ==
          0;
    } on ProcessException {
      return false;
    }
  }

  Future<void> start(String name) async {
    server = await HttpServer.bindSecure(
        '127.0.0.1',
        0,
        SecurityContext()
          ..useCertificateChain('${temp.path}/$name.pem')
          ..usePrivateKey('${temp.path}/$name.key'));
    server.listen((request) async {
      paths.add(request.uri.path);
      await request.drain<void>();
      request.response.write(request.uri.path.endsWith('/bus')
          ? jsonEncode({'channel': 'c', 'message': {'message_id': 1}})
          : jsonEncode({'id': 1, 'result': '8.2.0'}));
      await request.response.close();
    });
  }

  String pem(String name) => File('${temp.path}/$name.pem').readAsStringSync();
  void trust(String text) =>
      TrytonConfig.instance.storage.write('ca_certs', text);
  String? known() =>
      TrytonConfig.instance.fingerprint('localhost:${server.port}');
  RpcClient client() => RpcClient(baseUrl: 'https://localhost:${server.port}');

  setUpAll(() {
    temp = Directory.systemTemp.createTempSync('tryton_tls_');
    openssl = certificate('good', 'DNS:localhost') &&
        certificate('wrong', 'DNS:other.example.com');
  });
  tearDownAll(() => temp.deleteSync(recursive: true));
  setUp(() {
    paths.clear();
    HttpOverrides.global = TrytonHttpOverrides();
  });
  tearDown(() => HttpOverrides.global = null);

  void tlsTest(String description, String name, Future<void> Function() body) =>
      test(description, () async {
        if (!openssl) return markTestSkipped('no openssl');
        await start(name);
        try {
          await body();
        } finally {
          await server.close(force: true);
        }
      });

  tlsTest('self-signed, not in ca_certs: refused, nothing sent, no '
      'fingerprint', 'good', () async {
    await expectLater(client().serverVersion(), throwsA(isA<RpcTlsException>()));
    trust(pem('wrong')); // another certificate does not help
    await expectLater(client().serverVersion(), throwsA(isA<RpcTlsException>()));
    // a remembered fingerprint is no trust either
    final x509 = await Process.run('openssl', [
      ...['x509', '-in', '${temp.path}/good.pem'],
      ...['-noout', '-fingerprint', '-sha1'],
    ]);
    final fingerprint = (x509.stdout as String).trim().split('=').last;
    TrytonConfig.instance.storage.write('ca_certs', '');
    expect(known(), isNull);
    TrytonConfig.instance
        .setFingerprint('localhost:${server.port}', fingerprint);
    await expectLater(client().serverVersion(), throwsA(isA<RpcTlsException>()));
    expect(paths, isEmpty);
  });

  tlsTest('in ca_certs (beside a broken one): trusted, the fingerprint like '
      'openssl', 'good', () async {
    trust('# comment\n-----BEGIN CERTIFICATE-----\nAAAA\n'
        '-----END CERTIFICATE-----\n${pem('good')}${pem('good')}');
    expect(await client().serverVersion(), '8.2.0');
    final x509 = await Process.run('openssl', [
      ...['x509', '-in', '${temp.path}/good.pem'],
      ...['-noout', '-fingerprint', '-sha1'],
    ]);
    expect(known(), hasLength(59));
    expect((x509.stdout as String).trim(), endsWith('=${known()}'));
  });

  tlsTest('trusted, but for another host name: refused, no fingerprint',
      'wrong', () async {
    trust(pem('wrong'));
    await expectLater(client().serverVersion(), throwsA(isA<RpcTlsException>()));
    expect(known(), isNull);
    expect(paths, isEmpty);
  });

  tlsTest('the bus trusts ca_certs, the release check only the system',
      'good', () async {
    trust(pem('good'));
    final bus = BusService()
      ..start(
          host: 'https://localhost:${server.port}/',
          database: 'db',
          auth: const SessionAuth('u', 1, 't'));
    for (var i = 0; i < 100 && bus.lastMessage == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    bus.stop();
    expect(bus.lastMessage, 1);
    final dio = Dio()..httpClientAdapter = systemTrustAdapter()!;
    await expectLater(dio.get<String>('https://localhost:${server.port}/'),
        throwsA(isA<DioException>()));
  });

  test('no code accepts a refused certificate', () {
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is File && file.path.endsWith('.dart')) {
        expect(file.readAsStringSync(),
            isNot(matches(RegExp(r'badCertificateCallback\s*[=:]|onBadCertificate'))),
            reason: file.path);
      }
    }
  });
}
