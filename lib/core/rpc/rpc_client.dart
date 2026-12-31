import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpException, TlsException, gzip;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../serialization/tryton_serializer.dart';
import 'reauth_service.dart';
import 'rpc_activity.dart';
import 'rpc_cache.dart';
import 'rpc_exceptions.dart';
import 'tls.dart';

/// Credentials of a logged-in session: `common.db.login` returns
/// `[user_id, token, bus_url_host]` (spec 2.5.1).
class SessionAuth {
  final String login;
  final int userId;
  final String token;
  const SessionAuth(this.login, this.userId, this.token);

  /// `Authorization: Session base64(login:user_id:token)` (spec 2.5.2).
  String get header =>
      'Session ${base64.encode(utf8.encode('$login:$userId:$token'))}';
}

class RpcClient {
  final Dio _dio;
  String _baseUrl;
  int _requestId = 0;

  /// Session sent as `Authorization` header on every request; null = none.
  SessionAuth? auth;

  /// Results marked with `X-Tryton-Cache` (spec 2.7); cleared at logout.
  final RpcCache cache;

  /// Waits before a 503 retry; replaceable in tests.
  final Future<void> Function(Duration) _sleep;

  /// HTTP 503: at most this many attempts in total (like SAO).
  static const max503Attempts = 5;

  /// Time to set up the connection (Python `jsonrpc.CONNECT_TIMEOUT` is
  /// 5 s; a little more for mobile networks and TLS). There is no read
  /// timeout for RPC calls (Python `DEFAULT_TIMEOUT = None`): a module
  /// activation answers after minutes (spec T1).
  static const connectTimeout = Duration(seconds: 10);

  /// Read timeout of the database-independent calls (server version,
  /// database list): an address that accepts the connection but never
  /// answers must not hang the login screen.
  static const serverCallTimeout = Duration(seconds: 30);

  /// Request bodies larger than this are sent gzip-compressed when a
  /// session is set (Python `jsonrpc.Transport.encode_threshold`: 1400
  /// bytes, the common MTU; trytond decodes them only for a logged-in
  /// user). Responses: the HTTP client sends `Accept-Encoding: gzip` and
  /// unpacks them itself.
  static const encodeThreshold = 1400;

  /// Whether large request bodies are compressed: not on the web (the
  /// browser's request stays unchanged).
  @visibleForTesting
  static bool compressRequests = !kIsWeb;

  /// The requests being waited for (wait indicator, spec T1).
  final RpcActivityMonitor activity = RpcActivityMonitor();

  /// Calls that never show the wait indicator: counters, completion,
  /// global search and icons run beside the user's work (Python runs them
  /// with a callback, i.e. without blocking).
  static bool isBackgroundMethod(String method) =>
      method.endsWith('.search_count') ||
      method.endsWith('.autocomplete') ||
      method == 'model.res.notification.get_count' ||
      method == 'model.ir.model.global_search' ||
      method.startsWith('model.ir.ui.icon.');

  RpcClient({
    required String baseUrl,
    @visibleForTesting Dio? dio,
    @visibleForTesting Future<void> Function(Duration)? sleep,
    RpcCache? cache,
  })  : _baseUrl = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/',
        cache = cache ?? RpcCache(),
        _sleep = sleep ?? Future.delayed,
        _dio = dio ?? _createDio();

  static Dio _createDio() {
    final dio = Dio(defaultOptions());
    final adapter = fingerprintAdapter();
    if (adapter != null) dio.httpClientAdapter = adapter;
    return dio;
  }

  /// Options of the RPC [Dio]: [connectTimeout], no read timeout.
  @visibleForTesting
  static BaseOptions defaultOptions() => BaseOptions(
        connectTimeout: connectTimeout,
        headers: {'Content-Type': 'application/json'},
      );

  Options get _options => Options(
        responseType: ResponseType.plain,
        headers: {
          'Content-Type': 'application/json',
          if (auth != null) 'Authorization': auth!.header,
        },
      );

  String get baseUrl => _baseUrl;

  set baseUrl(String url) {
    _baseUrl = url.endsWith('/') ? url : '$url/';
  }

  /// Sends a request to `{database}/rpc/` (JSON-RPC 1.0 style: `id`,
  /// `method`, `params` only).
  ///
  /// HTTP 503 is retried up to [max503Attempts] attempts in total, waiting
  /// [retryDelay]; HTTP 401 triggers one re-login and retry unless [reAuth]
  /// is false (login itself, session check on start, logout).
  Future<dynamic> call(
    String database,
    String method,
    List<dynamic> params, {
    bool reAuth = true,
  }) async {
    final id = ++_requestId;
    final url = '$_baseUrl${Uri.encodeComponent(database)}/rpc/';

    final encodedParams = TrytonSerializer.encodeList(params);
    final body = jsonEncode({
      'id': id,
      'method': method,
      'params': encodedParams,
    });
    // Cached result of a method marked with X-Tryton-Cache (spec 2.7).
    final cacheMethod = method;
    final cacheKey = '$database|${jsonEncode(encodedParams)}';
    if (cache.cached(cacheMethod)) {
      final hit = cache.get(cacheMethod, cacheKey);
      if (hit != null) return _decodeBody(hit, 200);
    }

    final compressed = _compress(method, body);
    var attempts503 = 0;
    var reAuthed = false;
    final background = isBackgroundMethod(method);
    while (true) {
      try {
        // only the HTTP request counts as waiting (not the re-login dialog
        // or the 503 pause)
        final cancel = CancelToken();
        final running = activity.start(method, cancel, background: background);
        final Response<String> response;
        try {
          response = await _dio.post<String>(
            url,
            // a stream sends the gzip bytes unchanged (a new one per
            // attempt: 503 and re-login send the request again)
            data: compressed == null
                ? body
                : Stream<List<int>>.value(compressed),
            options: compressed == null
                ? _options
                : _options.copyWith(headers: {
                    ..._options.headers!,
                    'Content-Encoding': 'gzip',
                    'Content-Length': compressed.length,
                  }),
            cancelToken: cancel,
          );
        } finally {
          activity.end(running);
        }
        final result = _handleResponse(response);
        final seconds =
            int.tryParse(response.headers.value('x-tryton-cache') ?? '');
        final data = response.data;
        if (seconds != null && seconds > 0 && data != null) {
          cache.set(cacheMethod, cacheKey, seconds, data);
        }
        return result;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == 503 && ++attempts503 < max503Attempts) {
          await _sleep(retryDelay(
              e.response?.headers.value('retry-after'), attempts503));
          continue;
        }
        if (status == 401 && reAuth && !reAuthed) {
          reAuthed = true;
          // Session expired – like SAO's Session.renew:
          // ask the UI to show the re-login dialog and wait.
          try {
            await ReAuthService.requestReAuth();
            // Re-auth successful → retry the request once
            continue;
          } catch (_) {
            throw const RpcHttpException(
                401, 'Authentication required (401) – please log in again.');
          }
        }
        throw _networkError(e);
      }
    }
  }

  /// The gzip bytes of [body] when it is to be compressed (Python
  /// `encode_threshold`): a session is set, the body is larger than
  /// [encodeThreshold] and the method needs no login-free endpoint
  /// (`common.*`: login, version, database list – the server decodes gzip
  /// only for a logged-in user); else null (sent as text).
  Uint8List? _compress(String method, String body) {
    if (!compressRequests || auth == null || method.startsWith('common.')) {
      return null;
    }
    final bytes = utf8.encode(body);
    if (bytes.length <= encodeThreshold) return null;
    return Uint8List.fromList(gzip.encode(bytes));
  }

  /// Wait time before retry number [retry] (1-based) after HTTP 503:
  /// `Retry-After` in seconds, otherwise [retry] seconds; at most 10 s.
  @visibleForTesting
  static Duration retryDelay(String? retryAfter, int retry) {
    final seconds = int.tryParse(retryAfter?.trim() ?? '') ?? retry;
    return Duration(seconds: seconds.clamp(0, 10));
  }

  /// Calls `common.server.version` at the server level (no database needed).
  /// Mirrors SAO's `Sao.Session.server_version()` which posts to `rpc/`.
  Future<String> serverVersion() async {
    final result = await _callServer('common.server.version');
    return result?.toString() ?? '';
  }

  /// Calls `common.db.list` at `/rpc/` – the method only exists there, not
  /// under `<db>/rpc/` (that answers 401). HTTP 403 means the list is
  /// disabled on the server (`[database] list = False`) → empty list, the
  /// login screen then shows a free-text field.
  Future<List<String>> listDatabases() async {
    try {
      final result = await _callServer('common.db.list');
      return result is List ? result.map((e) => e.toString()).toList() : [];
    } on RpcHttpException catch (e) {
      if (e.statusCode == 403) return [];
      rethrow;
    }
  }

  /// The external login services of the server
  /// (`common.authentication.services` at `/rpc/`, spec T9; trytond 8.2:
  /// `[{name, url, icon}]`). The raw answer, parsed by
  /// `parseLoginServices`.
  Future<dynamic> authenticationServices() =>
      _callServer('common.authentication.services');

  /// POST to the database-independent endpoint `/rpc/` (spec 2.1).
  Future<dynamic> _callServer(String method) async {
    final url = '${_baseUrl}rpc/';
    final body = jsonEncode({
      'id': ++_requestId,
      'method': method,
      'params': [],
    });
    try {
      final response = await _dio.post<String>(
        url,
        data: body,
        options: _options.copyWith(receiveTimeout: serverCallTimeout),
      );
      return _handleResponse(response);
    } on DioException catch (e) {
      // no answer from the address: as unreachable as a refused connection
      if (e.type == DioExceptionType.receiveTimeout) {
        throw RpcConnectException(_friendlyError(e));
      }
      throw _networkError(e);
    }
  }

  /// HTTP status → [RpcHttpException]; no connection set up →
  /// [RpcConnectException]; broken during the request →
  /// [RpcConnectionLostException]; stopped waiting →
  /// [RpcWaitAbandonedException] (spec T1). Dio reports a failed connect
  /// as `connectionTimeout` or `connectionError` with a `SocketException`,
  /// but a connection the server closes after the request was sent also
  /// as `connectionError` – with an `HttpException` („Connection closed
  /// before full header was received“); a TLS handshake failure comes as
  /// `unknown` with a `HandshakeException` → [RpcTlsException].
  @visibleForTesting
  static RpcNetworkException networkError(DioException e) {
    final status = e.response?.statusCode;
    if (status != null) return RpcHttpException(status, _friendlyError(e));
    final message = _friendlyError(e);
    return switch (e.type) {
      DioExceptionType.cancel => const RpcWaitAbandonedException(),
      _ when e.error is HttpException => RpcConnectionLostException(message),
      DioExceptionType.badCertificate => RpcTlsException(message),
      _ when e.error is TlsException => RpcTlsException(message),
      DioExceptionType.connectionTimeout ||
      DioExceptionType.connectionError =>
        RpcConnectException(message),
      _ => RpcConnectionLostException(message),
    };
  }

  static RpcNetworkException _networkError(DioException e) =>
      networkError(e);

  /// Converts a DioException to a short, user-readable message.
  static String _friendlyError(DioException e) {
    final status = e.response?.statusCode;
    if (status != null) {
      switch (status) {
        case 401: return 'Authentication required (401) – please log in again.';
        case 403: return 'Access denied (403).';
        case 404: return 'Server endpoint not found (404) – check the URL.';
        case 500: return 'Server error (500).';
        case 503: return 'Server unavailable (503) – please try again later.';
        case 504: return 'Server timeout (504) – the request took too long.';
        default:  return 'HTTP error $status.';
      }
    }
    // Connection-level errors (timeout, no route, etc.)
    return switch (e.type) {
      DioExceptionType.connectionTimeout =>
        'Connection timed out – check the server URL.',
      DioExceptionType.connectionError ||
      DioExceptionType.badCertificate =>
        'Cannot connect to server – check the URL and network.',
      DioExceptionType.receiveTimeout => 'The server did not answer.',
      DioExceptionType.cancel => 'Stopped waiting for the server.',
      _ => 'Connection interrupted during the request'
          '${e.error != null ? ': ${e.error}' : ''}.',
    };
  }

  dynamic _handleResponse(Response<String> response) =>
      _decodeBody(response.data, response.statusCode ?? 0);

  dynamic _decodeBody(String? body, int statusCode) {
    // Some endpoints (e.g. logout) return null or an empty body.
    if (body == null || body.isEmpty) return null;

    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      // Not JSON, e.g. an HTML error page. Never return null silently.
      final status = statusCode;
      if (status != 200) {
        throw RpcHttpException(status, 'HTTP error $status.');
      }
      throw const RpcProtocolException('Invalid response: not JSON.');
    }
    // Tryton wraps results in {id, result, error}.
    // Some endpoints return bare null / true / false.
    if (decoded is! Map<String, dynamic>) return decoded;

    final data = decoded;
    final error = data['error'];
    if (error != null) {
      _throwRpcError(error);
    }
    return TrytonSerializer.decode(data['result']);
  }

  Never _throwRpcError(dynamic error) => throw exceptionFromError(error);

  /// Maps the `error` member of a response to a [TrytonException].
  @visibleForTesting
  static TrytonException exceptionFromError(dynamic error) {
    // error is a list: [type, payload]
    if (error is! List || error.isEmpty) {
      return RpcServerException('unknown', error.toString());
    }
    final type = error[0] as String;
    final payload = error.length > 1 ? error[1] : null;

    switch (type) {
      case 'UserError':
        final parts = payload is List ? payload : [payload, '', null];
        // domain is `[domain, fields]` or null.
        final domainInfo = parts.length > 2 ? parts[2] : null;
        final hasDomain = domainInfo is List && domainInfo.isNotEmpty;
        return UserError(
          parts[0]?.toString() ?? '',
          description: parts.length > 1 ? parts[1]?.toString() ?? '' : '',
          domain: hasDomain && domainInfo[0] is List
              ? List<dynamic>.from(domainInfo[0] as List)
              : null,
          domainFields: hasDomain &&
                  domainInfo.length > 1 &&
                  domainInfo[1] is Map
              ? Map<String, dynamic>.from(domainInfo[1] as Map)
              : null,
        );
      case 'UserWarning':
        final parts = payload is List ? payload : [payload, payload, ''];
        return UserWarning(
          parts[0]?.toString() ?? '',
          parts[1]?.toString() ?? '',
          description: parts.length > 2 ? parts[2]?.toString() ?? '' : '',
        );
      case 'ConcurrencyException':
        return payload is String && payload.isNotEmpty
            ? ConcurrencyException(payload)
            : const ConcurrencyException();
      case 'LoginException':
        final parts = payload is List ? payload : [payload, payload, 'char'];
        return LoginException(
          parts[0]?.toString() ?? '',
          parts[1]?.toString() ?? '',
          fieldType: parts.length > 2 ? parts[2]?.toString() ?? 'char' : 'char',
        );
      default:
        return RpcServerException(type, payload?.toString() ?? '');
    }
  }

}
