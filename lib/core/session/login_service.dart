import 'dart:async';
import 'dart:io';

import '../config/tryton_config.dart';
import '../rpc/rpc_client.dart';
import '../rpc/server_address.dart';

// External login services (single sign-on, spec T9): the server lists
// them with `common.authentication.services`; the desktop client opens the
// service in the system browser and takes the session from the redirect to
// a local HTTP server (Python `common.get_credentials`,
// `rpc.set_service_session`). Session tokens, the redirect URL and its
// query are never logged.

/// A login service of the server (trytond 8.2: `{name, url, icon}`; `url`
/// is relative to `<server>/<database>`, `icon` may be empty).
class LoginService {
  final String name;
  final String url;
  final String? icon;

  const LoginService({required this.name, required this.url, this.icon});

  /// The icon's URL, a relative one resolved against [baseUrl] (the
  /// server address); null without icon.
  Uri? iconUri(String baseUrl) {
    final icon = this.icon;
    if (icon == null) return null;
    final ref = Uri.tryParse(icon);
    final base = Uri.tryParse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/');
    if (ref == null) return null;
    if (ref.hasScheme) return ref;
    return base?.resolveUri(ref);
  }

  @override
  bool operator ==(Object other) =>
      other is LoginService &&
      other.name == name &&
      other.url == url &&
      other.icon == icon;

  @override
  int get hashCode => Object.hash(name, url, icon);
}

/// The services of a `common.authentication.services` answer: objects of
/// trytond 8.2 (`{name, url, icon}`), tolerantly also the lists of 8.0
/// (`[name, url]`); entries without name or url are skipped, anything
/// else gives an empty list. (The Python client 8.2.2 reads the url as
/// `service[1]` in `DBLogin.run` – a bug, not copied.)
List<LoginService> parseLoginServices(dynamic raw) {
  if (raw is! List) return const [];
  final services = <LoginService>[];
  for (final entry in raw) {
    Object? name, url, icon;
    if (entry is Map) {
      name = entry['name'];
      url = entry['url'];
      icon = entry['icon'];
    } else if (entry is List && entry.length >= 2) {
      name = entry[0];
      url = entry[1];
      icon = entry.length > 2 ? entry[2] : null;
    }
    if (name is! String || name.isEmpty || url is! String || url.isEmpty) {
      continue;
    }
    services.add(
      LoginService(
        name: name,
        url: url,
        icon: icon is String && icon.isNotEmpty ? icon : null,
      ),
    );
  }
  return services;
}

// ─── Port of the redirect ───────────────────────────────────────────────────

/// Port of the redirect (Python `login.service.port`), global for all
/// profiles.
const defaultLoginServicePort = 8001;

/// [port] is a usable TCP port for the redirect.
bool validLoginServicePort(int? port) =>
    port != null && port > 0 && port <= 65535;

/// `login.service.port` of `tryton.conf`. The Python client loses this
/// setting whenever it writes the file (its `ConfigManager.save` only
/// keeps keys with one dot): `flutter.service_port` is the copy that
/// survives.
Future<int> loadLoginServicePort() async {
  final config = TrytonConfig.instance;
  final port = int.tryParse(config.get('login.service.port') ??
      config.get('flutter.service_port') ??
      '');
  return validLoginServicePort(port) ? port! : defaultLoginServicePort;
}

Future<void> saveLoginServicePort(int port) async {
  final value = port == defaultLoginServicePort ? null : port;
  TrytonConfig.instance
      .setAll({'login.service.port': value, 'flutter.service_port': value});
}

// ─── URL of the service ─────────────────────────────────────────────────────

/// The redirect target `http://localhost:<port>/` given as `next`. Like
/// SAO it carries `login_service` and, on a renewal, `renew`: the
/// SAML module of trytond 8.2 only returns what is in `next` (the
/// RelayState), not the parameters of the service URL.
Uri loginServiceNext(int port, String service, {int? renewUserId}) => Uri(
  scheme: 'http',
  host: 'localhost',
  port: port,
  path: '/',
  queryParameters: {
    'login_service': service,
    if (renewUserId != null) 'renew': '$renewUserId',
  },
);

/// `<server>/<database><service>?next=…[&renew=<user_id>]` (Python
/// `get_credentials`: `renew` also at the service URL – it does no harm).
Uri serviceLoginUrl({
  required String baseUrl,
  required String database,
  required String service,
  required int port,
  int? renewUserId,
}) {
  final base = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  final url = Uri.parse('$base/${Uri.encodeComponent(database)}$service');
  return url.replace(
    queryParameters: {
      ...url.queryParametersAll,
      'next': loginServiceNext(
        port,
        service,
        renewUserId: renewUserId,
      ).toString(),
      if (renewUserId != null) 'renew': '$renewUserId',
    },
  );
}

// ─── Parameters of the redirect ─────────────────────────────────────────────

/// The session of a service redirect (trytond `saml_acs`: `database`,
/// `login`, `user_id`, `session`, `bus_url_host`, `login_service`, and
/// `renew` when it was in `next`).
class ServiceSession {
  final String database;
  final String login;
  final int userId;
  final String token;
  final String? busUrlHost;
  final int? renew;

  const ServiceSession({
    required this.database,
    required this.login,
    required this.userId,
    required this.token,
    this.busUrlHost,
    this.renew,
  });

  /// Null when a parameter is missing or malformed. The first value of
  /// each parameter counts (Python `parse_qs(...)[0]`).
  static ServiceSession? fromQuery(Map<String, List<String>> query) {
    String? first(String key) {
      final values = query[key];
      return values == null || values.isEmpty ? null : values.first;
    }

    final database = first('database');
    final login = first('login');
    final userId = int.tryParse(first('user_id') ?? '');
    final token = first('session');
    if (database == null ||
        database.isEmpty ||
        login == null ||
        login.isEmpty ||
        userId == null ||
        userId <= 0 ||
        token == null ||
        token.isEmpty) {
      return null;
    }
    final renewText = first('renew');
    final bus = first('bus_url_host');
    return ServiceSession(
      database: database,
      login: login,
      userId: userId,
      token: token,
      busUrlHost: bus == null || bus.isEmpty ? null : bus,
      renew: renewText == null ? null : int.tryParse(renewText) ?? -1,
    );
  }

  /// Never shows the token.
  @override
  String toString() => 'ServiceSession($login@$database, $userId)';
}

// ─── Local receiver of the redirect ─────────────────────────────────────────

/// Why a service login ended without a session.
enum LoginServiceFailure {
  /// The port of the redirect is used by another program.
  portInUse,

  /// The local server could not be started (other reason).
  serverFailed,

  /// No redirect within [LoginServiceReceiver.timeout].
  timeout,

  /// The user cancelled.
  cancelled,

  /// The redirect did not fit: other database, other user on a renewal,
  /// wrong `renew`.
  rejected,

  /// The browser could not be opened.
  browserFailed,
}

class LoginServiceException implements Exception {
  final LoginServiceFailure failure;
  final int? port;
  const LoginServiceException(this.failure, {this.port});

  @override
  String toString() => 'LoginServiceException(${failure.name})';
}

/// Local HTTP server for the redirect of a login service (Python
/// `get_credentials`): listens only on the loopback addresses (127.0.0.1
/// and ::1 – one of them is enough, e.g. with IPv6 off; never on all
/// interfaces) at [port], answers the first `GET /` with session
/// parameters with a page closing the browser window and closes at once;
/// later requests reach nothing. Requests without session (favicon, …)
/// get 404 and the wait goes on.
///
/// Checks: `database` must be [expectedDatabase]; on a renewal
/// ([expectedUserId] set, Python `set_service_session`, SAO
/// `Session.renew`) `user_id` must be the user of the expired session
/// and a returned `renew` must be it too – else the session is rejected.
class LoginServiceReceiver {
  final String expectedDatabase;
  final int? expectedUserId;
  final List<HttpServer> _servers;
  final Completer<ServiceSession> _result = Completer();
  Timer? _timer;

  /// A redirect with a session was taken: later ones reach nothing.
  bool _taken = false;

  /// The time to wait for the redirect (Python: 5 minutes).
  static const defaultTimeout = Duration(minutes: 5);

  LoginServiceReceiver._(
    this._servers,
    this.expectedDatabase,
    this.expectedUserId,
  ) {
    // a cancel or timeout nobody awaits is no unhandled error
    _result.future.ignore();
  }

  /// The port listened on (also after closing).
  int get port => _port;
  int _port = 0;

  /// The session of the redirect; errors with [LoginServiceException].
  Future<ServiceSession> get result => _result.future;

  bool get isClosed => _result.isCompleted;

  /// Starts listening on [port] (0: any free port, for tests). Throws
  /// [LoginServiceException] with [LoginServiceFailure.portInUse] when
  /// another program uses the port on one of the loopback addresses.
  static Future<LoginServiceReceiver> start({
    required int port,
    required String expectedDatabase,
    int? expectedUserId,
    Duration timeout = defaultTimeout,
  }) async {
    final servers = <HttpServer>[];
    LoginServiceFailure? failure;
    Future<void> bind(InternetAddress address) async {
      try {
        // the second address takes the port of the first (port 0)
        final p = servers.isEmpty ? port : servers.first.port;
        servers.add(
          await HttpServer.bind(
            address,
            p,
            v6Only: address.type == InternetAddressType.IPv6,
          ),
        );
      } on SocketException catch (e) {
        // only a missing address (e.g. IPv6 off) is skipped
        if (!_addressUnavailable(e)) failure ??= _bindFailure(e);
      }
    }

    await bind(InternetAddress.loopbackIPv4);
    await bind(InternetAddress.loopbackIPv6);
    // a port used on one loopback address would send the browser to the
    // other program: never wait then
    if (failure != null || servers.isEmpty) {
      for (final s in servers) {
        await s.close(force: true);
      }
      throw LoginServiceException(
        failure ?? LoginServiceFailure.serverFailed,
        port: port,
      );
    }
    final receiver = LoginServiceReceiver._(
      servers,
      expectedDatabase,
      expectedUserId,
    ).._port = servers.first.port;
    for (final s in servers) {
      s.listen(receiver._handle, onError: (_) {});
    }
    receiver._timer = Timer(
      timeout,
      () => receiver._fail(
        const LoginServiceException(LoginServiceFailure.timeout),
      ),
    );
    return receiver;
  }

  /// The loopback address does not exist here (EADDRNOTAVAIL,
  /// EAFNOSUPPORT on macOS, Linux, Windows): the other one is enough.
  static bool _addressUnavailable(SocketException e) {
    const codes = {49, 99, 10049, 47, 97, 10047};
    final code = e.osError?.errorCode;
    return code != null && codes.contains(code);
  }

  /// No permission for the port (EACCES, WSAEACCES) is no port in use;
  /// everything else (EADDRINUSE, a port taken in this process) is.
  static LoginServiceFailure _bindFailure(SocketException e) {
    const denied = {13, 10013};
    final code = e.osError?.errorCode;
    return code != null && denied.contains(code)
        ? LoginServiceFailure.serverFailed
        : LoginServiceFailure.portInUse;
  }

  /// Ends the wait (the user's Cancel).
  void cancel() =>
      _fail(const LoginServiceException(LoginServiceFailure.cancelled));

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    if (isClosed || request.method != 'GET' || request.uri.path != '/') {
      response.statusCode = HttpStatus.notFound;
      await _close(response);
      return;
    }
    final session = ServiceSession.fromQuery(request.uri.queryParametersAll);
    if (session == null || _taken) {
      response.statusCode = HttpStatus.notFound;
      await _close(response);
      return;
    }
    _taken = true;
    final ok = _fits(session);
    response.headers.contentType = ContentType.html;
    response.headers.set('Cache-Control', 'no-store');
    response.write(ok ? _completedPage : _failedPage);
    await _close(response);
    if (ok) {
      _finish(session);
    } else {
      _fail(const LoginServiceException(LoginServiceFailure.rejected));
    }
  }

  bool _fits(ServiceSession session) {
    if (session.database != expectedDatabase) return false;
    final expected = expectedUserId;
    if (expected != null) {
      if (session.userId != expected) return false;
      if (session.renew != null && session.renew != expected) return false;
    } else if (session.renew != null) {
      // a renewal answer at a first login (Python: `_USER != renew`)
      return false;
    }
    return true;
  }

  static Future<void> _close(HttpResponse response) async {
    try {
      await response.close();
    } catch (_) {}
  }

  void _finish(ServiceSession session) {
    if (isClosed) return;
    _result.complete(session);
    _shutdown();
  }

  void _fail(LoginServiceException error) {
    if (isClosed) return;
    _result.completeError(error);
    _shutdown();
  }

  void _shutdown() {
    _timer?.cancel();
    for (final s in _servers) {
      s.close(force: true).catchError((_) {});
    }
  }

  static const _completedPage = '''<!DOCTYPE html>
<html>
    <head>
        <title>Authentication Status</title>
        <script>
        window.onload = function() {
            window.close();
        }
        </script>
    </head>
    <body>
        <p>The authentication flow has completed.</p>
        <p>You can close this window and return to the app.</p>
    </body>
</html>''';

  static const _failedPage = '''<!DOCTYPE html>
<html>
    <head>
        <title>Authentication Status</title>
    </head>
    <body>
        <p>The authentication flow has failed.</p>
    </body>
</html>''';
}

// ─── Services of a server ───────────────────────────────────────────────────

/// The resolved server URL of an address and its login services.
typedef LoginServicesResult = ({String baseUrl, List<LoginService> services});

/// Loads the services of `common.authentication.services` for the
/// address [serverInput] (an address without scheme like at the login:
/// HTTPS, then HTTP) with an own [RpcClient], so the session's client
/// keeps its server. Every error gives no services (Python
/// `rpc.authentication_services`).
Future<LoginServicesResult> fetchLoginServices(String serverInput) async {
  final rpc = RpcClient(baseUrl: serverInput);
  try {
    final url = await ServerResolver().resolve(serverInput, (url) async {
      rpc.baseUrl = url;
      await rpc.serverVersion();
    });
    rpc.baseUrl = url;
    return (
      baseUrl: url,
      services: parseLoginServices(await rpc.authenticationServices()),
    );
  } catch (_) {
    return (baseUrl: serverInput, services: const <LoginService>[]);
  }
}
