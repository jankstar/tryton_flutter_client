/// Platforms without `dart:ffi` (web): nothing to call.
String? passwdHomeDirectory() => null;

bool chmodPath(String path, int mode) => false;
