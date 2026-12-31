import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../session/profiles.dart';
import 'config_storage.dart';
import 'tryton_config.dart';

// Entries of another place taken into the configuration files (spec T12):
// the former settings in shared_preferences, and the directory in the app
// container once the real one is usable. Existing entries always win.

/// Takes the entries of [from] missing in [into]. Returns whether all of
/// them are written (else [from] must be kept).
bool mergeConfig(TrytonConfig from, TrytonConfig into) {
  // read back: the source is deleted afterwards
  bool stored(String name, bool written) =>
      written && into.storage.read(name) != null;
  var ok = true;

  // profiles: the same server, database and user is the same profile;
  // another one of the same name gets a new name
  final names = <String, String>{};
  final source = from.readIni(TrytonConfig.profilesFile);
  if (source.sections.isNotEmpty) {
    final written = into.updateIni(TrytonConfig.profilesFile, (target) {
      final present = [
        for (final s in target.sections) readProfile(target, s)
      ];
      final empty = present.isEmpty;
      for (final section in source.sections) {
        final profile = readProfile(source, section);
        final same = present.where((p) => p.sameTarget(profile)).toList();
        if (same.isNotEmpty) {
          names[section] = same.any((p) => p.name == section)
              ? section
              : same.first.name;
          continue;
        }
        // the demo is created by itself, not an entry of the user
        if (!empty && isDemoProfile(profile)) continue;
        final name = ProfileStore.uniqueName(present, section);
        names[section] = name;
        target.addSection(name);
        for (final option in source.options(section)) {
          target.set(name, option, source.get(section, option)!);
        }
        present.add(profile.copyWith(name: name));
      }
    });
    ok = stored(TrytonConfig.profilesFile, written) && ok;
  }

  // tryton.conf: missing settings; the last login only as a whole
  const lastLogin = {'profile', 'host', 'db', 'login', 'service'};
  final conf = from.readIni(TrytonConfig.confFile);
  if (conf.sections.isNotEmpty) {
    final written = into.updateIni(TrytonConfig.confFile, (target) {
      final hasLogin = target.get('login', 'profile') != null ||
          target.get('login', 'host') != null;
      for (final section in conf.sections) {
        for (final option in conf.options(section)) {
          if (section == 'login' && lastLogin.contains(option)) {
            if (hasLogin) continue;
          } else if (target.get(section, option) != null) {
            continue;
          }
          var value = conf.get(section, option)!;
          if (section == 'login' && option == 'profile') {
            value = names[value] ?? '';
          }
          target.set(section, option, value);
        }
      }
    });
    ok = stored(TrytonConfig.confFile, written) && ok;
  }

  for (final MapEntry(:key, :value) in from.knownHosts().entries) {
    if (into.fingerprint(key) == null) {
      ok = into.setFingerprint(key, value) &&
          into.fingerprint(key) == value &&
          ok;
    }
  }
  for (final MapEntry(:key, :value) in from.deviceCookies().entries) {
    if (into.deviceCookie(key) == null) {
      ok = into.setDeviceCookie(key, value) &&
          into.deviceCookie(key) == value &&
          ok;
    }
  }

  String content(String pem) => pem.replaceAll(RegExp(r'\s'), '');
  final present = {for (final pem in into.caCerts()) content(pem)};
  final missing = [
    for (final pem in from.caCerts())
      if (!present.contains(content(pem))) pem
  ];
  if (missing.isNotEmpty) {
    final old = into.storage.read(TrytonConfig.caCertsFile) ?? '';
    final separator = old.isEmpty || old.endsWith('\n') ? '' : '\n';
    ok = into.storage.write(TrytonConfig.caCertsFile,
            '$old$separator${missing.join('\n')}\n') &&
        ok;
  }
  return ok;
}

/// The former keys in shared_preferences (until T12).
abstract final class LegacyKeys {
  static const profiles = 'tryton_profiles';
  static const lastProfile = 'tryton_profile_last';
  static const server = 'login_server_url';
  static const database = 'login_database';
  static const knownHosts = 'tryton_known_hosts';
  static const deviceCookies = 'tryton_device_cookies';
  static const servicePort = 'tryton_login_service_port';
  static const appLocale = 'app_locale';
  static const loginLanguage = 'tryton_login_language';
  static const scannerSound = 'tryton_code_scanner_sound';

  static const all = [
    profiles, lastProfile, server, database, knownHosts, deviceCookies, //
    servicePort, appLocale, loginLanguage, scannerSound,
  ];
}

/// Moves the former settings of shared_preferences into the files of
/// [config], once: the old keys are removed when everything is written,
/// else they are kept for the next start. [storedLogin]: the user of the
/// stored session (for the oldest format without profiles).
Future<bool> migratePreferences(SharedPreferences prefs, TrytonConfig config,
    {Future<String?> Function()? storedLogin}) async {
  final keys = [
    for (final key in LegacyKeys.all)
      if (prefs.containsKey(key)) key
  ];
  if (keys.isEmpty) return true;

  Object? json(String key) {
    final raw = prefs.get(key);
    if (raw is! String) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  T? value<T>(String key) {
    final raw = prefs.get(key);
    return raw is T ? raw : null;
  }

  final old = TrytonConfig(MemoryConfigStorage());
  var profiles = <ConnectionProfile>[
    if (json(LegacyKeys.profiles) case final List list)
      for (final p in list) ?ConnectionProfile.fromJson(p)
  ];
  var last = value<String>(LegacyKeys.lastProfile);
  final server = value<String>(LegacyKeys.server);
  if (!prefs.containsKey(LegacyKeys.profiles) && server != null) {
    profiles = [
      ConnectionProfile(
        name: ProfileStore.defaultName,
        serverUrl: server,
        database: value<String>(LegacyKeys.database) ?? '',
        login: await storedLogin?.call() ?? '',
      )
    ];
    last = ProfileStore.defaultName;
  }
  final store = ProfileStore(config: old);
  await store.save([
    for (final p in profiles)
      // the demo profile like Python's (port 8000)
      isDemoProfile(p) ? p.copyWith(serverUrl: demoServer) : p
  ]);
  if (last != null && profiles.any((p) => p.name == last)) {
    await store.setLast(last);
  }

  if (json(LegacyKeys.knownHosts) case final Map hosts) {
    for (final e in hosts.entries) {
      // HTTPS: the fingerprint follows with the next connection
      if (e.value == 'http') old.setFingerprint('${e.key}', '');
    }
  }
  if (json(LegacyKeys.deviceCookies) case final Map cookies) {
    for (final e in cookies.entries) {
      if (e.value is String) old.setDeviceCookie('${e.key}', e.value as String);
    }
  }
  final port = value<int>(LegacyKeys.servicePort);
  old.setAll({
    'client.lang': ?value<String>(LegacyKeys.appLocale) ??
        value<String>(LegacyKeys.loginLanguage),
    'client.code_scanner_sound': ?value<bool>(LegacyKeys.scannerSound),
    'login.service.port': ?port,
    'flutter.service_port': ?port,
  });

  if (!mergeConfig(old, config)) return false;
  for (final key in keys) {
    await prefs.remove(key);
  }
  return true;
}
