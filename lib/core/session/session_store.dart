import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../rpc/server_address.dart';

/// Data needed to resume a session on app start (spec 2.5, task A8).
class StoredSession {
  final String baseUrl;
  final String database;
  final String login;
  final int userId;
  final String token;
  final String? busUrlHost;

  /// Path of the login service the session came from (spec T9, Python
  /// `login.service`): a renewal goes through that service; null =
  /// password login.
  final String? loginService;

  const StoredSession({
    required this.baseUrl,
    required this.database,
    required this.login,
    required this.userId,
    required this.token,
    this.busUrlHost,
    this.loginService,
  });

  /// `login@host:port/database` – one stored session per profile, like
  /// the device cookies (spec 2.5.3, H6).
  String get key => sessionKey(login, baseUrl, database);

  Map<String, dynamic> toJson() => {
        'base_url': baseUrl,
        'database': database,
        'login': login,
        'user_id': userId,
        'token': token,
        'bus_url_host': busUrlHost,
        if (loginService != null) 'login_service': loginService,
      };

  /// Returns null for incomplete or malformed data.
  static StoredSession? fromJson(Map<String, dynamic> j) {
    final baseUrl = j['base_url'], db = j['database'], login = j['login'];
    final uid = j['user_id'], token = j['token'];
    if (baseUrl is! String || db is! String || login is! String ||
        uid is! int || token is! String || token.isEmpty) {
      return null;
    }
    return StoredSession(
      baseUrl: baseUrl,
      database: db,
      login: login,
      userId: uid,
      token: token,
      busUrlHost: j['bus_url_host'] as String?,
      loginService: j['login_service'] is String &&
              (j['login_service'] as String).isNotEmpty
          ? j['login_service'] as String
          : null,
    );
  }
}

/// `login@host:port/database` (the key of sessions and device cookies).
String sessionKey(String login, String baseUrl, String database) {
  // also an address without scheme (`localhost:8000`, default port 8000)
  final address = ServerAddress.parse(baseUrl);
  if (address != null) return '$login@${address.hostPort}/$database';
  final uri = Uri.parse(baseUrl);
  return '$login@${uri.host}:${uri.port}/$database';
}

/// Persists the session tokens, one per [StoredSession.key]. Must be
/// secure storage – a token grants full access as the user until it
/// expires (`[session] max_age`).
abstract class SessionStore {
  /// The session of exactly this [key] – never another one: that would
  /// sign in as another user or on another server (T11 R1).
  Future<StoredSession?> read(String key);
  Future<void> write(StoredSession session);

  /// Removes the session of [key].
  Future<void> delete(String key);
}

/// [SessionStore] in the OS keychain/keystore via flutter_secure_storage:
/// `tryton_session_v2/<key>` per session. The single session of
/// `tryton_session_v1` is moved to its key on the first read.
class SecureSessionStore implements SessionStore {
  static const _legacyKey = 'tryton_session_v1';
  static const _prefix = 'tryton_session_v2/';

  /// Former entry (the key written last), only removed.
  static const _formerLastKey = 'tryton_session_last';

  /// Keychain service (`kSecAttrService`) of this series' app: the macOS
  /// legacy keychain is shared by all apps of the user, so the 8.0 and
  /// the 8.2 app would read and overwrite the same items under the
  /// default service. iOS keeps them per app anyway; Android, Windows
  /// (ProductName) and Linux (APPLICATION_ID) separate by the app identity.
  static const keychainService = 'de.jankstar.tryton-flutter-client-82';

  // macOS: legacy keychain → no `keychain-access-groups` entitlement and no
  // provisioning profile needed (see flutter_secure_storage README).
  final FlutterSecureStorage _storage;
  SecureSessionStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              mOptions: MacOsOptions(
                  usesDataProtectionKeychain: false,
                  accountName: keychainService),
              iOptions: IOSOptions(accountName: keychainService),
            );

  StoredSession? _decode(String? raw) {
    if (raw == null) return null;
    try {
      return StoredSession.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      // Unreadable/corrupt entry → treat as no session.
      return null;
    }
  }

  /// Moves the session of the former single entry to its key.
  Future<void> _migrate() async {
    final legacy = _decode(await _storage.read(key: _legacyKey));
    if (legacy != null) await write(legacy);
    await _storage.delete(key: _legacyKey);
    await _storage.delete(key: _formerLastKey);
  }

  /// The user of the session a former version wrote last; only to fill the
  /// profile made of its settings (`migratePreferences`, before the first
  /// [read]), never to resume a session.
  Future<String?> formerLogin() async {
    try {
      final legacy = _decode(await _storage.read(key: _legacyKey));
      if (legacy != null) return legacy.login;
      final key = await _storage.read(key: _formerLastKey);
      if (key == null) return null;
      return _decode(await _storage.read(key: '$_prefix$key'))?.login;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<StoredSession?> read(String key) async {
    try {
      await _migrate();
      return _decode(await _storage.read(key: '$_prefix$key'));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(StoredSession session) => _storage.write(
      key: '$_prefix${session.key}', value: jsonEncode(session.toJson()));

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: '$_prefix$key');
    } catch (_) {}
  }
}
