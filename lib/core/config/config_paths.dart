/// The directories of the configuration files (Python `config.py`
/// `get_config_root`): `$XDG_CONFIG_HOME/tryton`, else
/// `~/.config/tryton`; on Windows `%APPDATA%\.config\tryton`. [home] is
/// the user's home directory. Null without the variables needed.
String? configRoot(Map<String, String> environment,
    {required bool windows, String? home}) {
  if (windows) {
    final appData = environment['APPDATA'];
    return appData == null || appData.isEmpty
        ? null
        : '$appData\\.config\\tryton';
  }
  home ??= environment['HOME'];
  var base = environment['XDG_CONFIG_HOME'] ?? '';
  if (base.isEmpty) base = '~/.config';
  if (base == '~' || base.startsWith('~/')) {
    if (home == null || home.isEmpty) return null;
    base = '$home${base.substring(1)}';
  }
  return '$base/tryton';
}

/// The series before [series], newest first (Python
/// `_reverse_series_iterator` without the starting one).
Iterable<String> previousSeries(String series) sync* {
  var [major, minor] = [for (final p in series.split('.')) int.parse(p)];
  while (true) {
    if (minor == 0) {
      major -= 1;
      minor = 8;
    } else {
      minor -= minor.isEven ? 2 : 1;
    }
    if (major < 0) return;
    yield '$major.$minor';
  }
}
