import '../config/tryton_config.dart';
import 'rpc_exceptions.dart';

// The server address of the login (Python client 8.0: `host[:port]`,
// common.get_hostname/get_port, jsonrpc.make_connection): without a
// scheme the port defaults to 8000 and HTTPS is tried before HTTP; the
// scheme that worked is remembered per host:port in `known_hosts`.
// With a scheme (`http://…`, `https://…`) the address is taken as given.

/// Port of an address without scheme and port (Python `get_port`).
const defaultServerPort = 8000;

/// A server address as entered: [scheme] null when none was given.
class ServerAddress {
  final String? scheme;
  final String host;
  final int port;

  /// Path below the host (reverse proxy), without trailing slash.
  final String path;

  const ServerAddress(this.scheme, this.host, this.port, [this.path = '']);

  /// Parses [input] (`localhost:8000`, `erp.example.com`,
  /// `[::1]:8000`, `https://erp.example.com/tryton`); null when empty or
  /// malformed.
  static ServerAddress? parse(String input) {
    var text = input.trim();
    if (text.isEmpty) return null;
    final hasScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(text);
    if (!hasScheme) text = 'http://$text';
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    if (hasScheme && uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }
    final path = uri.path.endsWith('/')
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    return ServerAddress(
      hasScheme ? uri.scheme : null,
      uri.host,
      hasScheme ? uri.port : (uri.hasPort ? uri.port : defaultServerPort),
      path,
    );
  }

  /// `host:port` (IPv6 in brackets): key of the remembered scheme and of
  /// the stored sessions.
  String get hostPort => host.contains(':') ? '[$host]:$port' : '$host:$port';

  /// The URL with [scheme].
  String url(String scheme) => '$scheme://$hostPort$path';

  /// URLs to try in this order: the given scheme, else HTTPS, then HTTP.
  List<String> get candidates =>
      scheme != null ? [url(scheme!)] : [url('https'), url('http')];
}

/// Finds the URL of an address: a given scheme as is; otherwise the first
/// URL [probe] reaches, like Python `jsonrpc.make_connection`: HTTPS
/// before HTTP, but a server known with HTTPS never falls back to HTTP.
/// A server known with HTTP is asked with HTTP first (Python: only).
class ServerResolver {
  /// The known scheme of a server (spec T12: `known_hosts`);
  /// replaceable in tests.
  final Future<String?> Function(String hostPort) load;
  final Future<void> Function(String hostPort, String scheme) save;

  ServerResolver({
    Future<String?> Function(String hostPort)? load,
    Future<void> Function(String hostPort, String scheme)? save,
  })  : load = load ?? _load,
        save = save ?? _save;

  /// The URL for [input]; [probe] throws when a URL can't be reached.
  /// The error of the last candidate is rethrown.
  Future<String> resolve(
      String input, Future<void> Function(String url) probe) async {
    final address = ServerAddress.parse(input);
    if (address == null) return input.trim();
    if (address.scheme != null) return address.url(address.scheme!);
    final remembered = await load(address.hostPort);
    final urls = [
      if (remembered != null) address.url(remembered),
      for (final url in address.candidates)
        if (remembered == null ||
            (remembered == 'http' && !url.startsWith('http://')))
          url,
    ];
    (Object, StackTrace)? tls;
    Object? error;
    StackTrace? trace;
    for (final url in urls) {
      try {
        await probe(url);
        final scheme = Uri.parse(url).scheme;
        if (scheme != remembered) {
          await save(address.hostPort, scheme);
        }
        return url;
      } catch (e, s) {
        error = e;
        trace = s;
        if (e is RpcTlsException) tls ??= (e, s);
      }
    }
    // the refused certificate says more than the failed attempt with HTTP
    if (tls != null && error is! RpcHttpException) {
      Error.throwWithStackTrace(tls.$1, tls.$2);
    }
    Error.throwWithStackTrace(error!, trace!);
  }

  static Future<String?> _load(String hostPort) async =>
      switch (TrytonConfig.instance.fingerprint(hostPort)) {
        null => null,
        '' => 'http',
        _ => 'https',
      };

  /// HTTPS: the connection itself remembers the fingerprint (`tls.dart`).
  static Future<void> _save(String hostPort, String scheme) async {
    if (scheme == 'http') TrytonConfig.instance.setFingerprint(hostPort, '');
  }
}
