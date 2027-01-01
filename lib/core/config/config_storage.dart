import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';

import 'posix_stub.dart' if (dart.library.io) 'posix.dart';

/// Where the configuration files are kept. The access is synchronous: a
/// read-change-write is never interrupted by another one of this app.
/// Errors are never thrown (Python: „Unable to write config file“) and
/// logged without the content of the file.
abstract class ConfigStorage {
  /// The text of the file [name]; null when missing or unreadable.
  String? read(String name);

  /// Replaces the file [name]; false when it could not be written.
  bool write(String name, String text);

  /// Keeps a copy of the unparsable file [name] beside it (Python
  /// `tryton_….conf`, `profiles_….cfg`).
  void backup(String name);
}

/// UTF-8, else Latin-1 (Python on Windows writes the ANSI code page).
String decodeConfigText(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// Files kept in memory: until [ConfigStorage] is set up at the start,
/// in tests, and as the last resort without a usable directory.
class MemoryConfigStorage implements ConfigStorage {
  final Map<String, String> files;
  MemoryConfigStorage([Map<String, String>? files]) : files = {...?files};

  @override
  String? read(String name) => files[name];

  @override
  bool write(String name, String text) {
    files[name] = text;
    return true;
  }

  @override
  void backup(String name) => files['$name.bak'] = files[name] ?? '';
}

/// The web has no files: the same texts in the browser's storage.
class PreferencesConfigStorage implements ConfigStorage {
  static const prefix = 'tryton_config/';
  final SharedPreferences _prefs;
  PreferencesConfigStorage(this._prefs);

  @override
  String? read(String name) => _prefs.getString('$prefix$name');

  @override
  bool write(String name, String text) {
    _prefs.setString('$prefix$name', text);
    return true;
  }

  @override
  void backup(String name) => write('$name.bak', read(name) ?? '');
}

/// The files of a directory, e.g. `~/.config/tryton/8.2`, shared with the
/// Python client.
class DirectoryConfigStorage implements ConfigStorage {
  final String path;

  /// Windows: the Python client reads and writes `profiles.cfg` and
  /// `tryton.conf` in the ANSI code page, with CRLF.
  @visibleForTesting
  final bool windows;

  DirectoryConfigStorage(this.path, {bool? windows})
      : windows = windows ?? Platform.isWindows;

  /// [path] when it can be used: created with 0700 if missing, and a file
  /// can be written there; else null.
  static DirectoryConfigStorage? open(String path) {
    try {
      final directory = Directory(path);
      if (!directory.existsSync()) {
        directory.createSync(recursive: true);
        chmodPath(path, 0x1C0); // 0700
      }
      final storage = DirectoryConfigStorage(path);
      File(storage._temporary('probe'))
        ..writeAsBytesSync(const [])
        ..deleteSync();
      return storage;
    } on FileSystemException {
      return null;
    }
  }

  File file(String name) => File('$path${Platform.pathSeparator}$name');

  static final _random = Random();

  String _temporary(String name, [String? directory]) =>
      '${directory ?? path}${Platform.pathSeparator}'
      '.$name.${_random.nextInt(1 << 32).toRadixString(16)}.tmp';

  @override
  String? read(String name) {
    try {
      final source = file(name);
      return source.existsSync() ? decodeConfigText(source.readAsBytesSync()) : null;
    } on FileSystemException catch (e) {
      _log('read', name, e);
      return null;
    }
  }

  List<int> _encode(String text) {
    if (!windows) return utf8.encode(text);
    // a text read from such a file already has CRLF
    final lines = text.replaceAll(RegExp(r'\r*\n'), '\r\n');
    final ansi = lines.runes
        .every((r) => r < 0x80 || (r >= 0xA0 && r <= 0xFF));
    return ansi ? latin1.encode(lines) : utf8.encode(lines);
  }

  /// Atomic: a temporary file (0600) beside the target, then renamed. A
  /// symbolic link stays one, its target is replaced.
  @override
  bool write(String name, String text) {
    File? temporary;
    try {
      var target = file(name);
      if (FileSystemEntity.isLinkSync(target.path)) {
        target = File(target.resolveSymbolicLinksSync());
      }
      temporary = File(_temporary(name, target.parent.path))..createSync();
      chmodPath(temporary.path, 0x180); // 0600
      temporary.writeAsBytesSync(_encode(text), flush: true);
      temporary.renameSync(target.path);
      return true;
    } on FileSystemException catch (e) {
      _log('write', name, e);
      try {
        temporary?.deleteSync();
      } on FileSystemException {
        // not created
      }
      return false;
    }
  }

  @override
  void backup(String name) {
    final dot = name.lastIndexOf('.');
    final copy = '${dot < 0 ? name : name.substring(0, dot)}_'
        '${_random.nextInt(1 << 32).toRadixString(16)}'
        '${dot < 0 ? '' : name.substring(dot)}';
    try {
      file(name).copySync(file(copy).path);
      chmodPath(file(copy).path, 0x180);
    } on FileSystemException catch (e) {
      _log('back up', name, e);
    }
  }

  static void _log(String what, String name, FileSystemException e) =>
      debugPrint('config: unable to $what $name '
          '(${e.osError?.message ?? e.message})');
}
