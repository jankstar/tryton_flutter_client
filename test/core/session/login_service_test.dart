import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/core/config/ini_file.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';
import 'package:tryton_flutter_client/core/session/login_service.dart';
import 'package:tryton_flutter_client/core/session/profiles.dart';
import 'package:tryton_flutter_client/core/session/session.dart';
import 'package:tryton_flutter_client/core/session/session_store.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/auth/login_errors.dart';
import 'package:tryton_flutter_client/l10n/app_localizations_en.dart';

// External login services (spec T9). Real sockets: no testWidgets in this
// file (its fake HTTP would answer 400).

/// A GET to the local receiver like the browser's redirect; the answer
/// (status line, headers, body) as text.
Future<String> redirect(int port, String pathAndQuery) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  socket.write(
    'GET $pathAndQuery HTTP/1.1\r\n'
    'Host: localhost:$port\r\nConnection: close\r\n\r\n',
  );
  await socket.flush();
  final answer = await utf8.decoder.bind(socket).join();
  socket.destroy();
  return answer;
}

String query(Map<String, String> params) =>
    '/?${Uri(queryParameters: params).query}';

const _params = {
  'login_service': '/r/authentication/saml/keycloak/login',
  'database': 'tryton',
  'login': 'jan',
  'user_id': '7',
  'session': 'secret-token',
  'bus_url_host': 'http://localhost:8000/',
};

class _MemoryStore implements SessionStore {
  StoredSession? value;
  @override
  Future<StoredSession?> read([String? key]) async => value;
  @override
  Future<void> write(StoredSession session) async => value = session;
  @override
  Future<void> delete([String? key]) async => value = null;
}

/// Answers RPC calls with [handler] (method, Authorization header).
class _Adapter implements HttpClientAdapter {
  final Object? Function(String method, String? auth) handler;
  _Adapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = jsonDecode(options.data as String) as Map<String, dynamic>;
    final result = handler(
      body['method'] as String,
      options.headers['Authorization'] as String?,
    );
    return ResponseBody.fromString(
      jsonEncode({'id': body['id'], 'result': result}),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('service list', () {
    test('8.2 objects, empty icon, 8.0 lists, broken entries', () {
      expect(
        parseLoginServices([
          {
            'name': 'Keycloak',
            'url': '/r/authentication/saml/keycloak/login',
            'icon': '',
          },
          {'name': 'Entra', 'url': '/r/x/login', 'icon': '/static/e.svg'},
          ['Old', '/r/old/login'],
          {'name': '', 'url': '/r/y'},
          {'name': 'No url'},
          42,
        ]),
        const [
          LoginService(
            name: 'Keycloak',
            url: '/r/authentication/saml/keycloak/login',
          ),
          LoginService(name: 'Entra', url: '/r/x/login', icon: '/static/e.svg'),
          LoginService(name: 'Old', url: '/r/old/login'),
        ],
      );
      expect(parseLoginServices(null), isEmpty);
      expect(parseLoginServices({'name': 'x'}), isEmpty);
    });

    test('a relative icon is resolved against the server address', () {
      const relative = LoginService(
        name: 'E',
        url: '/r/e',
        icon: '/static/e.svg',
      );
      expect(
        relative.iconUri('https://erp.example.com:8443/').toString(),
        'https://erp.example.com:8443/static/e.svg',
      );
      expect(
        relative.iconUri('https://erp.example.com').toString(),
        'https://erp.example.com/static/e.svg',
      );
      const absolute = LoginService(
        name: 'E',
        url: '/r/e',
        icon: 'https://cdn.example/e.png',
      );
      expect(
        absolute.iconUri('https://erp.example.com/').toString(),
        'https://cdn.example/e.png',
      );
      expect(const LoginService(name: 'E', url: '/r/e').iconUri('x'), isNull);
    });

    test('fetch: errors give no services', () async {
      // nothing listens on port 1 of the loopback address
      final result = await fetchLoginServices('http://127.0.0.1:1');
      expect(result.services, isEmpty);
    });
  });

  group('service URL', () {
    test('next is encoded, carries login_service and renew', () {
      final url = serviceLoginUrl(
        baseUrl: 'http://localhost:8000/',
        database: 'tryton',
        service: '/r/authentication/saml/keycloak/login',
        port: 8001,
      );
      expect(
        url.toString(),
        startsWith(
          'http://localhost:8000/tryton/r/authentication/saml/keycloak/login?next=http%3A%2F%2Flocalhost%3A8001%2F%3F',
        ),
      );
      final next = Uri.parse(url.queryParameters['next']!);
      expect(next.scheme, 'http');
      expect(next.host, 'localhost');
      expect(next.port, 8001);
      expect(next.path, '/');
      expect(next.queryParameters, {
        'login_service': '/r/authentication/saml/keycloak/login',
      });
      expect(url.queryParameters.containsKey('renew'), isFalse);
    });

    test('renewal: renew in next (SAO) and at the service URL (Python)', () {
      final url = serviceLoginUrl(
        baseUrl: 'https://erp.example.com',
        database: 'my db',
        service: '/r/s/login',
        port: 9000,
        renewUserId: 7,
      );
      expect(url.path, '/my%20db/r/s/login');
      expect(url.queryParameters['renew'], '7');
      final next = Uri.parse(url.queryParameters['next']!);
      expect(next.port, 9000);
      expect(next.queryParameters['renew'], '7');
    });

    test('redirect parameters: first value, missing ones rejected', () {
      final s = ServiceSession.fromQuery({
        for (final e in _params.entries) e.key: [e.value],
        'user_id': ['7', '8'],
      })!;
      expect(
        (s.database, s.login, s.userId, s.token, s.busUrlHost, s.renew),
        ('tryton', 'jan', 7, 'secret-token', 'http://localhost:8000/', null),
      );
      expect(s.toString(), isNot(contains('secret-token')));
      for (final key in ['database', 'login', 'user_id', 'session']) {
        expect(
          ServiceSession.fromQuery({
            for (final e in _params.entries)
              if (e.key != key) e.key: [e.value],
          }),
          isNull,
          reason: key,
        );
      }
      final noBus = ServiceSession.fromQuery({
        for (final e in _params.entries) e.key: [e.value],
        'bus_url_host': [''],
      })!;
      expect(noBus.busUrlHost, isNull);
    });
  });

  group('receiver', () {
    Future<LoginServiceReceiver> start({
      String database = 'tryton',
      int? userId,
      Duration timeout = const Duration(seconds: 20),
    }) => LoginServiceReceiver.start(
      port: 0,
      expectedDatabase: database,
      expectedUserId: userId,
      timeout: timeout,
    );

    test(
      'takes the first redirect, answers with window.close, closes',
      () async {
        final receiver = await start();
        final favicon = await redirect(receiver.port, '/favicon.ico');
        expect(favicon, startsWith('HTTP/1.1 404'));
        expect(receiver.isClosed, isFalse, reason: 'still waiting');

        final answer = await redirect(receiver.port, query(_params));
        expect(answer, startsWith('HTTP/1.1 200'));
        expect(answer, contains('window.close()'));
      expect(answer, contains('return to the app'),
          reason: 'Android: a Custom Tab cannot be closed by the page');
        final session = await receiver.result;
        expect(
          (session.login, session.userId, session.token),
          ('jan', 7, 'secret-token'),
        );
        expect(receiver.isClosed, isTrue);

        // later calls reach nothing: the server is closed
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await expectLater(
          redirect(receiver.port, query({..._params, 'session': 'other'})),
          throwsA(isA<SocketException>()),
        );
      },
    );

    test('timeout', () async {
      final receiver = await start(timeout: const Duration(milliseconds: 50));
      await expectLater(
        receiver.result,
        throwsA(
          isA<LoginServiceException>().having(
            (e) => e.failure,
            'failure',
            LoginServiceFailure.timeout,
          ),
        ),
      );
    });

    test('cancel', () async {
      final receiver = await start();
      receiver.cancel();
      await expectLater(
        receiver.result,
        throwsA(
          isA<LoginServiceException>().having(
            (e) => e.failure,
            'failure',
            LoginServiceFailure.cancelled,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await expectLater(
        redirect(receiver.port, query(_params)),
        throwsA(isA<SocketException>()),
      );
    });

    Future<void> rejected(
      LoginServiceReceiver receiver,
      Map<String, String> params,
    ) async {
      final answer = await redirect(receiver.port, query(params));
      expect(answer, isNot(contains('window.close()')));
      await expectLater(
        receiver.result,
        throwsA(
          isA<LoginServiceException>().having(
            (e) => e.failure,
            'failure',
            LoginServiceFailure.rejected,
          ),
        ),
      );
    }

    test('first login: other database rejected', () async {
      await rejected(await start(database: 'other'), _params);
    });

    test('first login: a renew answer is rejected', () async {
      await rejected(await start(), {..._params, 'renew': '7'});
    });

    test('renewal: same user and renew accepted', () async {
      final receiver = await start(userId: 7);
      await redirect(receiver.port, query({..._params, 'renew': '7'}));
      expect((await receiver.result).userId, 7);
    });

    test('renewal: other user rejected', () async {
      await rejected(await start(userId: 7), {
        ..._params,
        'user_id': '8',
        'renew': '7',
      });
    });

    test('renewal: wrong renew rejected', () async {
      await rejected(await start(userId: 7), {..._params, 'renew': '8'});
    });

    test('renewal: other database rejected', () async {
      await rejected(await start(userId: 7, database: 'other'), {
        ..._params,
        'renew': '7',
      });
    });

    test('port in use: a clear error, nothing listens', () async {
      final other = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(other.close);
      await expectLater(
        LoginServiceReceiver.start(
          port: other.port,
          expectedDatabase: 'tryton',
        ),
        throwsA(
          isA<LoginServiceException>()
              .having(
                (e) => e.failure,
                'failure',
                LoginServiceFailure.portInUse,
              )
              .having((e) => e.port, 'port', other.port),
        ),
      );
      final message = localizeLoginError(
        loginErrorCode(
          LoginServiceException(
            LoginServiceFailure.portInUse,
            port: other.port,
          ),
        ),
        AppLocalizationsEn(),
      );
      expect(message, contains('${other.port}'));
    });

    test('listens only on loopback addresses', () async {
      final receiver = await start();
      addTearDown(receiver.cancel);
      final addresses = (await NetworkInterface.list())
          .expand((i) => i.addresses)
          .where((a) => !a.isLoopback && a.type == InternetAddressType.IPv4);
      for (final address in addresses) {
        await expectLater(
          Socket.connect(address, receiver.port),
          throwsA(isA<SocketException>()),
          reason: '$address',
        );
      }
    });
  });

  group('session and profile', () {
    test('the stored session and the profile keep the service', () {
      const stored = StoredSession(
        baseUrl: 'http://localhost:8000/',
        database: 'tryton',
        login: 'jan',
        userId: 7,
        token: 't',
        loginService: '/r/s/login',
      );
      expect(
        StoredSession.fromJson(stored.toJson())!.loginService,
        '/r/s/login',
      );
      const password = StoredSession(
        baseUrl: 'http://localhost:8000/',
        database: 'tryton',
        login: 'jan',
        userId: 7,
        token: 't',
      );
      expect(password.toJson().containsKey('login_service'), isFalse);
      expect(StoredSession.fromJson(password.toJson())!.loginService, isNull);

      const profile = ConnectionProfile(name: 'p', service: '/r/s/login');
      final ini = IniFile.empty();
      writeProfile(ini, profile);
      expect(readProfile(ini, 'p'), profile);
      writeProfile(ini, const ConnectionProfile(name: 'p'));
      expect(ini.options('p'), isNot(contains('flutter_service')));
    });

    test(
      'applyServiceSession: token in the header, stored with service',
      () async {
        final auths = <String?>[];
        final store = _MemoryStore();
        final rpc = RpcClient(
          baseUrl: 'http://localhost:8000',
          dio: Dio()
            ..httpClientAdapter = _Adapter((method, auth) {
              auths.add(auth);
              return {'language': 'de'};
            }),
        );
        final session = TrytonSession(rpcClient: rpc, store: store);
        await session.applyServiceSession(
          ServiceSession.fromQuery({
            for (final e in _params.entries) e.key: [e.value],
          })!,
          service: '/r/authentication/saml/keycloak/login',
        );
        expect(session.isLoggedIn, isTrue);
        expect(session.busUrlHost, 'http://localhost:8000/');
        expect(session.context['language'], 'de');
        expect(
          auths.single,
          'Session ${base64.encode(utf8.encode('jan:7:secret-token'))}',
        );
        expect(
          store.value!.loginService,
          '/r/authentication/saml/keycloak/login',
        );
        expect(store.value!.token, 'secret-token');

        // a restored session knows its service (renewal through it)
        final restored = TrytonSession(rpcClient: rpc, store: store);
        expect(await restored.restore(store.value!.key), isTrue);
        expect(restored.loginService, '/r/authentication/saml/keycloak/login');
      },
    );
  });

  group('AuthNotifier', () {
    /// The current state (the listener gets it at once).
    AuthState stateOf(AuthNotifier notifier) {
      late AuthState state;
      notifier.addListener((s) => state = s)();
      return state;
    }

    AuthNotifier make() {
      final rpc = RpcClient(
        baseUrl: 'http://localhost:8000',
        dio: Dio()
          ..httpClientAdapter = _Adapter(
            (method, _) => switch (method) {
              'common.server.version' => '$kClientVersion.0',
              _ => {'language': 'en'},
            },
          ),
      );
      return AuthNotifier(
        TrytonSession(rpcClient: rpc, store: _MemoryStore()),
        rpc,
        servicesFetcher: (input) async => (
          baseUrl: '$input/',
          services: [LoginService(name: 'K', url: '/r/k/$input')],
        ),
      );
    }

    const service = LoginService(name: 'K', url: '/r/k/login');
    final session = ServiceSession.fromQuery({
      for (final e in _params.entries) e.key: [e.value],
    })!;

    test('login through a service: authenticated', () async {
      final auth = make();
      String? base;
      await auth.loginWithService('http://localhost:8000', 'tryton', service, (
        baseUrl,
      ) async {
        base = baseUrl;
        return session;
      });
      expect(base, 'http://localhost:8000');
      expect(stateOf(auth).status, AuthStatus.authenticated);
    });

    test('cancelled: back to the form without error', () async {
      final auth = make();
      await auth.loginWithService(
        'http://localhost:8000',
        'tryton',
        service,
        (_) async => null,
      );
      expect(stateOf(auth).status, AuthStatus.unauthenticated);
      expect(stateOf(auth).errorMessage, isNull);
    });

    test('port in use: error code with the port', () async {
      final auth = make();
      await auth.loginWithService(
        'http://localhost:8000',
        'tryton',
        service,
        (_) => throw const LoginServiceException(
          LoginServiceFailure.portInUse,
          port: 8001,
        ),
      );
      expect(stateOf(auth).status, AuthStatus.error);
      expect(
        localizeLoginError(stateOf(auth).errorMessage!, AppLocalizationsEn()),
        contains('8001'),
      );
    });

    test('services: loaded per address, the latest address wins', () async {
      final auth = make();
      await auth.loadServices('a');
      expect(stateOf(auth).services.single.url, '/r/k/a');
      expect(stateOf(auth).servicesBaseUrl, 'a/');
      final first = auth.loadServices('b');
      final second = auth.loadServices('c');
      await Future.wait([first, second]);
      expect(stateOf(auth).services.single.url, '/r/k/c');
      await auth.loadServices('');
      expect(stateOf(auth).services, isEmpty);
    });
  });
}
