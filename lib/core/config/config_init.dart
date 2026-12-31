import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../rpc/tls.dart';
import '../session/session.dart' show kClientVersion;
import '../session/session_store.dart';
import 'config_migration.dart';
import 'config_paths.dart';
import 'config_storage.dart';
import 'posix_stub.dart' if (dart.library.io) 'posix.dart';
import 'tryton_config.dart';

/// Sets up [TrytonConfig.instance] and the trusted certificates before
/// the app starts (main). Never throws: without a usable directory the
/// settings are only kept in memory.
Future<void> initTrytonConfig() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (kIsWeb) {
      TrytonConfig.instance = TrytonConfig(PreferencesConfigStorage(prefs));
    } else {
      final config = await _openPlatformConfig();
      if (config != null) TrytonConfig.instance = config;
      HttpOverrides.global = TrytonHttpOverrides();
    }
    // nothing is moved into memory: the old settings stay
    if (TrytonConfig.instance.storage is! MemoryConfigStorage) {
      await migratePreferences(prefs, TrytonConfig.instance,
          storedLogin: () async => (await SecureSessionStore().read())?.login);
    }
  } catch (e) {
    debugPrint('config: set up failed (${e.runtimeType})');
  }
}

Future<TrytonConfig?> _openPlatformConfig() async {
  if (Platform.isIOS || Platform.isAndroid) {
    final support = await getApplicationSupportDirectory();
    return openConfig(root: '${support.path}/tryton', series: kClientVersion);
  }
  final environment = Platform.environment;
  final container = environment['HOME'];
  // App Sandbox: HOME is the container, the entitlement gives access to
  // ~/.config/tryton of the real home directory
  final sandboxed = Platform.isMacOS &&
      container != null &&
      container.contains('/Library/Containers/');
  return openConfig(
    root: configRoot(environment,
        windows: Platform.isWindows,
        home: sandboxed ? passwdHomeDirectory() : null),
    fallbackRoot: sandboxed ? '$container/.config/tryton' : null,
    series: kClientVersion,
  );
}

/// The configuration in `[root]/[series]`. macOS does not let a sandboxed
/// app create a missing `~/.config`: then the same files are kept below
/// [fallbackRoot] (app container) and move to [root] at the first start
/// that can use it.
@visibleForTesting
TrytonConfig? openConfig(
    {required String? root, String? fallbackRoot, required String series}) {
  final separator = Platform.pathSeparator;
  final storage = root == null
      ? null
      : DirectoryConfigStorage.open('$root$separator$series');
  final fallback = fallbackRoot == null
      ? null
      : Directory('$fallbackRoot$separator$series');
  if (storage == null) {
    final inContainer =
        fallback == null ? null : DirectoryConfigStorage.open(fallback.path);
    return inContainer == null ? null : TrytonConfig(inContainer);
  }
  copyPreviousConfiguration(root!, series, storage);
  final config = TrytonConfig(storage);
  if (fallback != null && fallback.existsSync()) {
    if (mergeConfig(
        TrytonConfig(DirectoryConfigStorage(fallback.path)), config)) {
      try {
        fallback.deleteSync(recursive: true);
      } on FileSystemException {
        // merged again at the next start: nothing changes then
      }
    }
  }
  return config;
}

/// Files missing in the directory of [series] are copied from the newest
/// older series (Python `copy_previous_configuration`; `known_hosts` and
/// `device_cookies` are not, like there).
@visibleForTesting
void copyPreviousConfiguration(
    String root, String series, DirectoryConfigStorage storage) {
  for (final name in const [
    TrytonConfig.confFile,
    TrytonConfig.caCertsFile,
    TrytonConfig.profilesFile,
  ]) {
    if (storage.file(name).existsSync()) continue;
    for (final previous in previousSeries(series)) {
      final old = DirectoryConfigStorage(
          '$root${Platform.pathSeparator}$previous');
      if (!old.file(name).existsSync()) continue;
      final text = old.read(name);
      if (text != null) storage.write(name, text);
      break;
    }
  }
}
