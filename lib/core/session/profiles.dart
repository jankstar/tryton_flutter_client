import '../config/ini_file.dart';
import '../config/tryton_config.dart';
import '../rpc/server_address.dart';
import 'session.dart' show kClientVersion;
import 'session_store.dart';

/// The public Tryton demo of the series (`demo<series>.tryton.org`, only
/// HTTPS; Python `dblogin.py` `current_demo`, `config.py` defaults): the
/// profile created when there is none. Server and database follow
/// [kClientVersion] (the series of the version check); the demo login is
/// lower case (`Demo` is refused by the server). Its password (`demo`) is
/// public but never stored or prefilled – the login screen only shows it
/// as a hint.
const demoServer = 'demo$kClientVersion.tryton.org';
const demoDatabase = 'demo$kClientVersion';
const demoLogin = 'demo';

/// Host names of the Tryton demos of every series (Python `DEMO_HOSTNAME`).
final demoHostname = RegExp(r'^demo\d+\.\d+\.tryton\.org$');

/// The demo profile of [series]: name and server `demo<series>.tryton.org`
/// (like Python without a port, i.e. 8000 with HTTPS), database
/// `demo<series>`, user `demo`.
ConnectionProfile demoProfile([String series = kClientVersion]) =>
    ConnectionProfile(
      name: 'demo$series.tryton.org',
      serverUrl: 'demo$series.tryton.org',
      database: 'demo$series',
      login: demoLogin,
    );

/// Host of the server URL of [profile] (null when malformed).
String? profileHost(ConnectionProfile profile) =>
    ServerAddress.parse(profile.serverUrl)?.host.toLowerCase();

/// [profile] is the Tryton demo of [series].
bool isDemoProfile(ConnectionProfile profile, [String series = kClientVersion]) =>
    profileHost(profile) == 'demo$series.tryton.org';

/// A connection profile (spec 3.1, 16; Python `profiles.cfg`): name,
/// server URL, database and user – never a password.
class ConnectionProfile {
  final String name;
  final String serverUrl;
  final String database;
  final String login;

  /// Path of the login service used last (spec T9, Python
  /// `login.service`); empty = password login.
  final String service;

  const ConnectionProfile({
    required this.name,
    this.serverUrl = '',
    this.database = '',
    this.login = '',
    this.service = '',
  });

  ConnectionProfile copyWith(
          {String? name,
          String? serverUrl,
          String? database,
          String? login,
          String? service}) =>
      ConnectionProfile(
        name: name ?? this.name,
        serverUrl: serverUrl ?? this.serverUrl,
        database: database ?? this.database,
        login: login ?? this.login,
        service: service ?? this.service,
      );

  /// Key of the stored session and the device cookie of this profile
  /// (`login@host:port/database`); null while incomplete.
  String? get sessionKeyOrNull =>
      serverUrl.isEmpty || database.isEmpty || login.isEmpty
          ? null
          : sessionKey(login, serverUrl, database);

  /// A profile of the former list in shared_preferences (migration).
  static ConnectionProfile? fromJson(dynamic j) {
    if (j is! Map || j['name'] is! String || (j['name'] as String).isEmpty) {
      return null;
    }
    return ConnectionProfile(
      name: j['name'] as String,
      serverUrl: '${j['server_url'] ?? ''}',
      database: '${j['database'] ?? ''}',
      login: '${j['login'] ?? ''}',
      service: '${j['service'] ?? ''}',
    );
  }

  /// The same server, database and user.
  bool sameTarget(ConnectionProfile other) {
    final a = ServerAddress.parse(serverUrl);
    final b = ServerAddress.parse(other.serverUrl);
    return a?.hostPort.toLowerCase() == b?.hostPort.toLowerCase() &&
        database == other.database &&
        login == other.login;
  }

  /// The profile serves [host]/[port] and [database] (deep links, E7).
  bool serves(String host, int port, String database) {
    final address = ServerAddress.parse(serverUrl);
    return address != null &&
        address.host == host &&
        address.port == port &&
        this.database == database;
  }

  @override
  bool operator ==(Object other) =>
      other is ConnectionProfile &&
      other.name == name &&
      other.serverUrl == serverUrl &&
      other.database == database &&
      other.login == login &&
      other.service == service;

  @override
  int get hashCode => Object.hash(name, serverUrl, database, login, service);
}

/// Options of a profile only this client knows; the Python client keeps
/// them. `flutter_url`: the address as entered when it has a scheme or a
/// path (Python's `host` has neither); `flutter_service`: the login
/// service used last.
const _urlOption = 'flutter_url';
const _serviceOption = 'flutter_service';

/// The profile of [section] in `profiles.cfg`.
ConnectionProfile readProfile(IniFile ini, String section) {
  final host = ini.get(section, 'host') ?? '';
  final url = ini.get(section, _urlOption) ?? '';
  // only while it still is the address of `host` (changed by Python)
  final valid = url.isNotEmpty &&
      ServerAddress.parse(url)?.hostPort.toLowerCase() ==
          ServerAddress.parse(host)?.hostPort.toLowerCase();
  return ConnectionProfile(
    name: section,
    serverUrl: valid ? url : host,
    database: ini.get(section, 'database') ?? '',
    login: ini.get(section, 'username') ?? '',
    service: ini.get(section, _serviceOption) ?? '',
  );
}

/// Writes [profile] into its section; its other options stay.
void writeProfile(IniFile ini, ConnectionProfile profile) {
  final section = profile.name;
  final address = ServerAddress.parse(profile.serverUrl);
  final plain = address == null ||
      (address.scheme == null && address.path.isEmpty);
  ini.addSection(section);
  ini.set(section, 'host', plain ? profile.serverUrl : address.hostPort);
  ini.set(section, 'database', profile.database);
  ini.set(section, 'username', profile.login);
  void own(String option, String value) => value.isEmpty
      ? ini.removeOption(section, option)
      : ini.set(section, option, value);
  own(_urlOption, plain ? '' : profile.serverUrl);
  own(_serviceOption, profile.service);
}

/// The profiles in `profiles.cfg` and the one used last in `tryton.conf`
/// (`login.profile`), shared with the Python client (spec T12). Whenever
/// the list is empty the demo profile of the series is created; demo
/// profiles of other series are removed (Python `DBLogin.__init__`).
class ProfileStore {
  static const defaultName = 'Standard';

  final TrytonConfig? _config;
  TrytonConfig get _files => _config ?? TrytonConfig.instance;

  /// The series of the demo profile (default: the one of this client).
  final String series;

  /// The profiles as last loaded or saved here: only the differences to
  /// them are written, so changes of the Python client in between stay.
  List<ConnectionProfile> _known = const [];

  ProfileStore({this._config, this.series = kClientVersion});

  List<ConnectionProfile> _read() {
    final ini = _files.readIni(TrytonConfig.profilesFile);
    return [for (final s in ini.sections) readProfile(ini, s)];
  }

  /// The profiles in the order of the file (the demo profile created and
  /// old demos removed, see [withDemo]).
  Future<List<ConnectionProfile>> load() async {
    final stored = _known = _read();
    final profiles = withDemo(stored, series);
    if (!_sameProfiles(profiles, stored)) await save(profiles);
    return profiles;
  }

  static bool _sameProfiles(List<ConnectionProfile> a, List<ConnectionProfile> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((e) => e);

  /// [profiles] like Python `DBLogin.__init__`: empty → the demo profile
  /// of [series]; profiles of a demo server of another series removed,
  /// and when one was removed and the demo of [series] is missing, it is
  /// added. Other profiles stay as they are (also a deleted demo profile
  /// is not added again while other profiles exist).
  static List<ConnectionProfile> withDemo(List<ConnectionProfile> profiles,
      [String series = kClientVersion]) {
    if (profiles.isEmpty) return [demoProfile(series)];
    final current = 'demo$series.tryton.org';
    final kept = [
      for (final p in profiles)
        if (!(demoHostname.hasMatch(profileHost(p) ?? '') &&
            profileHost(p) != current))
          p
    ];
    if (kept.length < profiles.length &&
        !kept.any((p) => p.name == current || isDemoProfile(p, series))) {
      kept.add(demoProfile(series));
    }
    return kept;
  }

  /// The profile preselected in the login screen: the one used last, else
  /// the demo profile, else the first one.
  static ConnectionProfile? preselected(
          List<ConnectionProfile> profiles, String? last,
          [String series = kClientVersion]) =>
      profiles.where((p) => p.name == last).firstOrNull ??
      profiles.where((p) => isDemoProfile(p, series)).firstOrNull ??
      profiles.firstOrNull;

  /// Writes the changes of [profiles] against the ones last loaded.
  Future<void> save(List<ConnectionProfile> profiles) async {
    final before = {for (final p in _known) p.name: p};
    final after = {for (final p in profiles) p.name: p};
    _files.updateIni(TrytonConfig.profilesFile, (ini) {
      final removed = [
        for (final p in _known)
          if (!after.containsKey(p.name)) p
      ];
      for (final p in profiles) {
        if (before[p.name] == p) continue;
        if (!before.containsKey(p.name) && !ini.hasSection(p.name)) {
          // renamed: the section keeps its place and other options
          final old = removed
              .where((r) => r.sameTarget(p) && ini.hasSection(r.name))
              .firstOrNull;
          if (old != null) {
            ini.renameSection(old.name, p.name);
            removed.remove(old);
          }
        }
        writeProfile(ini, p);
      }
      for (final p in removed) {
        ini.removeSection(p.name);
      }
    });
    _known = [...profiles];
  }

  /// Name of the profile used last: `login.profile`, else the profile of
  /// the last login (Python `DBLogin.run`).
  Future<String?> last() async {
    final conf = _files.readIni(TrytonConfig.confFile);
    final name = conf.get('login', 'profile') ?? '';
    if (name.isNotEmpty) return name;
    final host = conf.get('login', 'host') ?? '';
    if (host.isEmpty) return null;
    final login = ConnectionProfile(
        name: '',
        serverUrl: host,
        database: conf.get('login', 'db') ?? '',
        login: conf.get('login', 'login') ?? '');
    return _read().where((p) => p.sameTarget(login)).firstOrNull?.name;
  }

  /// Remembers [name] with its server, database and user (Python takes
  /// the profile only when they are the same).
  Future<void> setLast(String name) async {
    final profiles = _files.readIni(TrytonConfig.profilesFile);
    final profile =
        profiles.hasSection(name) ? readProfile(profiles, name) : null;
    _files.setAll({
      'login.profile': name,
      if (profile != null) ...{
        'login.host': profiles.get(name, 'host') ?? '',
        'login.db': profile.database,
        'login.login': profile.login,
        'login.service': '',
      },
    });
  }

  /// [profiles] with [profile] replacing the one of the same name (or
  /// appended).
  static List<ConnectionProfile> put(
      List<ConnectionProfile> profiles, ConnectionProfile profile) {
    final i = profiles.indexWhere((p) => p.name == profile.name);
    return i < 0
        ? [...profiles, profile]
        : [...profiles.sublist(0, i), profile, ...profiles.sublist(i + 1)];
  }

  /// [profiles] with [from] renamed to [to] (null when [to] is empty or
  /// taken by another profile).
  static List<ConnectionProfile>? rename(
      List<ConnectionProfile> profiles, String from, String to) {
    to = to.trim();
    if (to.isEmpty ||
        to == IniFile.defaultSection ||
        (to != from && profiles.any((p) => p.name == to))) {
      return null;
    }
    return [
      for (final p in profiles) p.name == from ? p.copyWith(name: to) : p
    ];
  }

  /// A new name `base`, `base 2`, … not used by [profiles].
  static String uniqueName(List<ConnectionProfile> profiles, String base) {
    if (!profiles.any((p) => p.name == base)) return base;
    for (var i = 2;; i++) {
      final name = '$base $i';
      if (!profiles.any((p) => p.name == name)) return name;
    }
  }
}
