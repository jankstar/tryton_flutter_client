import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

// The two libc calls dart:io does not offer (no package needed).

final DynamicLibrary _libc = DynamicLibrary.process();

Pointer<Uint8> _malloc(int size) => _libc
    .lookupFunction<Pointer<Uint8> Function(Size), Pointer<Uint8> Function(int)>(
        'malloc')(size);

void _free(Pointer<Uint8> pointer) => _libc.lookupFunction<
    Void Function(Pointer<Uint8>), void Function(Pointer<Uint8>)>('free')(pointer);

/// `pw_dir` of the user (macOS): the real home directory also in the App
/// Sandbox, where `HOME` is the container of the app.
String? passwdHomeDirectory() {
  if (!Platform.isMacOS) return null;
  try {
    final uid = _libc.lookupFunction<Uint32 Function(), int Function()>('getuid')();
    final entry = _libc.lookupFunction<Pointer<Uint8> Function(Uint32),
        Pointer<Uint8> Function(int)>('getpwuid')(uid);
    if (entry == nullptr) return null;
    // struct passwd of macOS (64 bit): name, passwd, uid, gid, change,
    // class, gecos, dir
    final dir = (entry + 48).cast<Pointer<Uint8>>().value;
    if (dir == nullptr) return null;
    var length = 0;
    while (dir[length] != 0) {
      length++;
    }
    final path = utf8.decode(dir.asTypedList(length));
    return path.isEmpty ? null : path;
  } catch (_) {
    return null;
  }
}

/// `chmod(path, mode)`; false when it failed (on Windows the rights of
/// the user's profile apply).
bool chmodPath(String path, int mode) {
  if (Platform.isWindows) return false;
  try {
    final bytes = utf8.encode(path);
    final pointer = _malloc(bytes.length + 1);
    try {
      pointer.asTypedList(bytes.length + 1)
        ..setAll(0, bytes)
        ..[bytes.length] = 0;
      return _libc.lookupFunction<Int32 Function(Pointer<Uint8>, Uint32),
              int Function(Pointer<Uint8>, int)>('chmod')(pointer, mode) ==
          0;
    } finally {
      _free(pointer);
    }
  } catch (_) {
    return false;
  }
}
