import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;

import 'config_storage.dart';
import 'ini_file.dart';

/// The configuration files of the Python client (spec T12), the only
/// source of these settings: `profiles.cfg`, `tryton.conf`, `known_hosts`,
/// `device_cookies` and `ca_certs`. Every access reads the file again and
/// every change is made on its current content, as the Python client may
/// run at the same time. Contents are never logged.
///
/// [instance] is kept in memory until `initTrytonConfig` (main) sets the
/// directory of the platform; tests stay in memory and never touch the
/// user's files.
class TrytonConfig {
  static TrytonConfig instance = TrytonConfig(MemoryConfigStorage());

  static const profilesFile = 'profiles.cfg';
  static const confFile = 'tryton.conf';
  static const knownHostsFile = 'known_hosts';
  static const cookiesFile = 'device_cookies';
  static const caCertsFile = 'ca_certs';

  final ConfigStorage storage;
  TrytonConfig(this.storage);

  // ─── INI files ────────────────────────────────────────────────────────────

  /// The parsed INI file [name] (empty when missing or unparsable).
  IniFile readIni(String name) => _parse(name) ?? IniFile.empty();

  IniFile? _parse(String name) {
    try {
      return IniFile.parse(storage.read(name) ?? '');
    } on FormatException catch (e) {
      debugPrint('config: failed to parse $name (${e.message})');
      return null;
    }
  }

  /// Changes the current content of the INI file [name] with [edit]; an
  /// unparsable file is backed up before it is replaced. Returns whether
  /// the file has the result.
  bool updateIni(String name, void Function(IniFile ini) edit) {
    var ini = _parse(name);
    if (ini == null) {
      storage.backup(name);
      ini = IniFile.empty();
    }
    final before = ini.toString();
    edit(ini);
    final after = ini.toString();
    return after == before || storage.write(name, after);
  }

  // ─── tryton.conf ──────────────────────────────────────────────────────────

  /// The section is the part before the first dot (Python
  /// `ConfigManager.load`): `login.service.port` is `service.port` in
  /// `[login]`.
  static (String, String) _split(String key) {
    final dot = key.indexOf('.');
    return (key.substring(0, dot), key.substring(dot + 1));
  }

  /// The setting [key] (`client.lang`); null when not set.
  String? get(String key) {
    final (section, option) = _split(key);
    return readIni(confFile).get(section, option);
  }

  bool? getBool(String key) => switch (get(key)?.toLowerCase()) {
        'true' => true,
        'false' => false,
        _ => null,
      };

  /// Sets the settings [values] (null removes one) in one write; booleans
  /// like Python (`True`/`False`).
  bool setAll(Map<String, Object?> values) => updateIni(confFile, (ini) {
        for (final MapEntry(:key, :value) in values.entries) {
          final (section, option) = _split(key);
          if (value == null) {
            ini.removeOption(section, option);
          } else {
            ini.set(section, option,
                value is bool ? (value ? 'True' : 'False') : '$value');
          }
        }
      });

  // ─── known_hosts ──────────────────────────────────────────────────────────

  /// `{host:port: SHA-1 fingerprint}`, empty = HTTP (Python
  /// `fingerprints._load`).
  Map<String, String> knownHosts() {
    final hosts = <String, String>{};
    for (final line in const LineSplitter()
        .convert(storage.read(knownHostsFile) ?? '')) {
      final text = line.trim();
      if (text.isEmpty) continue;
      final parts = text.split(' ');
      parts.length == 2 ? hosts[parts[0]] = parts[1] : hosts[text] = '';
    }
    return hosts;
  }

  /// Python has IPv6 addresses without brackets: `[::1]:8000` →
  /// `::1:8000`.
  static String pythonHostPort(String hostPort) =>
      hostPort.replaceAll(RegExp(r'[\[\]]'), '');

  static String? _keyOf(Map<String, Object?> map, String key,
      String Function(String key) normalize) {
    if (map.containsKey(key)) return key;
    final wanted = normalize(key);
    return map.keys.where((k) => normalize(k) == wanted).firstOrNull;
  }

  /// The fingerprint of [hostPort]: null = unknown host, empty = HTTP.
  String? fingerprint(String hostPort) {
    final hosts = knownHosts();
    return hosts[_keyOf(
        hosts, pythonHostPort(hostPort), (k) => k.toLowerCase())];
  }

  /// Remembers [fingerprint] (`AA:BB:…`, 59 characters; empty = HTTP).
  bool setFingerprint(String hostPort, String fingerprint) {
    assert(fingerprint.isEmpty || fingerprint.length == 59);
    final hosts = knownHosts();
    final host = pythonHostPort(hostPort);
    final key = _keyOf(hosts, host, (k) => k.toLowerCase()) ?? host;
    if (hosts[key] == fingerprint) return true;
    hosts[key] = fingerprint;
    return storage.write(knownHostsFile,
        [for (final e in hosts.entries) '${e.key} ${e.value}\n'].join());
  }

  // ─── device_cookies ───────────────────────────────────────────────────────

  Map<String, Object?> _cookies() {
    try {
      final decoded = jsonDecode(storage.read(cookiesFile) ?? '{}');
      return decoded is Map ? {for (final e in decoded.entries) '${e.key}': e.value} : {};
    } on FormatException {
      debugPrint('config: unable to load $cookiesFile');
      return {};
    }
  }

  /// `{user@host:port/database: cookie}`.
  Map<String, String> deviceCookies() => {
        for (final MapEntry(:key, :value) in _cookies().entries)
          if (value is String) key: value,
      };

  /// Host names compare without case (the user may contain an `@`).
  static String _normalizeCookieKey(String key) {
    final slash = key.lastIndexOf('/');
    final at = key.lastIndexOf('@', slash < 0 ? key.length : slash);
    return at < 0 || slash < 0
        ? key
        : key.replaceRange(at, slash, key.substring(at, slash).toLowerCase());
  }

  static String _cookieKey(String sessionKey) {
    final slash = sessionKey.lastIndexOf('/');
    final at = sessionKey.lastIndexOf('@', slash < 0 ? sessionKey.length : slash);
    return at < 0 || slash < 0
        ? sessionKey
        : sessionKey.replaceRange(
            at, slash, pythonHostPort(sessionKey.substring(at, slash)));
  }

  /// The cookie of [sessionKey] (`login@host:port/database`).
  String? deviceCookie(String sessionKey) {
    final cookies = deviceCookies();
    return cookies[
        _keyOf(cookies, _cookieKey(sessionKey), _normalizeCookieKey)];
  }

  bool setDeviceCookie(String sessionKey, String cookie) {
    final cookies = _cookies();
    final wanted = _cookieKey(sessionKey);
    final key = _keyOf(cookies, wanted, _normalizeCookieKey) ?? wanted;
    if (cookies[key] == cookie) return true;
    cookies[key] = cookie;
    // ASCII like json.dump
    final text = jsonEncode(cookies).replaceAllMapped(
        RegExp('[^\x00-\x7F]'),
        (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}');
    return storage.write(cookiesFile, text);
  }

  // ─── ca_certs ─────────────────────────────────────────────────────────────

  static final _pem = RegExp(
      '-----BEGIN (?:TRUSTED )?CERTIFICATE-----.*?-----END (?:TRUSTED )?CERTIFICATE-----',
      dotAll: true);

  /// The PEM blocks of [text].
  static List<String> pemBlocks(String text) =>
      [for (final m in _pem.allMatches(text)) m[0]!];

  /// The additional trusted certificates (PEM blocks).
  List<String> caCerts() => pemBlocks(storage.read(caCertsFile) ?? '');

  /// The certificates of [pems] missing in `ca_certs` (compared without
  /// line breaks).
  List<String> missingCaCerts(List<String> pems) {
    String content(String pem) => pem.replaceAll(RegExp(r'\s'), '');
    final present = {for (final pem in caCerts()) content(pem)};
    return [
      for (final pem in pems)
        if (present.add(content(pem))) pem
    ];
  }

  /// Appends the certificates of [pems] missing in `ca_certs`.
  bool addCaCerts(List<String> pems) {
    final missing = missingCaCerts(pems);
    if (missing.isEmpty) return true;
    final old = storage.read(caCertsFile) ?? '';
    final separator = old.isEmpty || old.endsWith('\n') ? '' : '\n';
    return storage.write(
        caCertsFile, '$old$separator${missing.join('\n')}\n');
  }
}
