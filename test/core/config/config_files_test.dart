import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/core/config/config_init.dart';
import 'package:tryton_flutter_client/core/config/config_migration.dart';
import 'package:tryton_flutter_client/core/config/config_paths.dart';
import 'package:tryton_flutter_client/core/config/config_storage.dart';
import 'package:tryton_flutter_client/core/config/ini_file.dart';
import 'package:tryton_flutter_client/core/config/tryton_config.dart';
import 'package:tryton_flutter_client/core/session/login_service.dart';
import 'package:tryton_flutter_client/core/session/profiles.dart';

/// The configuration files shared with the Python client, only
/// in temporary directories and with invented data. The files of
/// `test/fixtures/python_config` were written by Python (configparser,
/// json).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('tryton_config_'));
  tearDown(() => temp.deleteSync(recursive: true));

  /// The text of a file in the encoding of the platform: on Windows the
  /// app writes ANSI and CRLF like Python, and git may check out the
  /// fixtures with CRLF.
  String textOf(String path) => decodeConfigText(File(path).readAsBytesSync())
      .replaceAll('\r\n', '\n');

  String fixture(String name) => textOf('test/fixtures/python_config/$name');

  /// The directory of a series as the app joins it.
  String seriesPath(String root) => '$root${Platform.pathSeparator}8.2';

  TrytonConfig pythonFiles(String path) {
    Directory(path).createSync(recursive: true);
    for (final f in Directory('test/fixtures/python_config').listSync()) {
      (f as File).copySync('$path/${f.uri.pathSegments.last}');
    }
    return TrytonConfig(DirectoryConfigStorage(path));
  }

  int mode(String path) => FileStat.statSync(path).mode & 0x1FF;

  group('paths', () {
    test('macOS, Linux: XDG_CONFIG_HOME, else ~/.config', () {
      String? root(Map<String, String> env, {String? home}) =>
          configRoot(env, windows: false, home: home);
      expect(root({'HOME': '/home/u'}), '/home/u/.config/tryton');
      expect(root({'HOME': '/home/u', 'XDG_CONFIG_HOME': '/cfg'}), '/cfg/tryton');
      expect(root({'HOME': '/home/u', 'XDG_CONFIG_HOME': '~/cfg'}),
          '/home/u/cfg/tryton');
      expect(root({'HOME': '/home/u', 'XDG_CONFIG_HOME': ''}),
          '/home/u/.config/tryton');
      expect(root({'HOME': '/container'}, home: '/Users/u'),
          '/Users/u/.config/tryton');
      expect(root({}), isNull);
    });

    test('Windows: APPDATA', () {
      expect(configRoot({'APPDATA': r'C:\Users\u\AppData\Roaming'}, windows: true),
          r'C:\Users\u\AppData\Roaming\.config\tryton');
      expect(configRoot({}, windows: true), isNull);
    });

    test('older series like Python _reverse_series_iterator', () {
      expect(previousSeries('8.2').take(4), ['8.0', '7.8', '7.6', '7.4']);
      expect(previousSeries('8.0').first, '7.8');
      expect(previousSeries('0.2'), ['0.0']);
    });
  });

  group('INI like configparser', () {
    test('comments, DEFAULT, continuation, %, option case', () {
      const text = '# top\n[DEFAULT]\nport: 1\n\n[a b]\nHost: h  ; no\n'
          'k = v\n  more\n; c\nempty=\np = 50%% %(port)s %(none)s\n';
      final ini = IniFile.parse(text);
      expect(ini.sections, ['a b']);
      expect(ini.get('a b', 'HOST'), 'h  ; no');
      expect(ini.get('a b', 'k'), 'v\nmore');
      expect(ini.get('a b', 'empty'), '');
      expect(ini.get('a b', 'port'), '1');
      expect(ini.get('a b', 'p'), '50% 1 %(none)s');
      expect(ini.get('x', 'port'), isNull);
      expect(ini.toString(), text, reason: 'unchanged');
    });

    test('an edit changes only its lines', () {
      final ini = IniFile.parse(
          '# top\n[a]\n# about x\nx = 1\n  2\ny = 3\n\n[b]\nz = 4\n');
      ini.set('a', 'X', '100%');
      ini.set('a', 'new', 'n');
      ini.set('c', 'q', '5');
      expect(
          ini.toString(),
          '# top\n[a]\n# about x\nx = 100%%\ny = 3\nnew = n\n\n[b]\nz = 4\n'
          '\n[c]\nq = 5\n');
      ini.renameSection('a', 'A');
      ini.removeSection('b');
      ini.removeOption('A', 'y');
      expect(ini.toString(),
          '# top\n[A]\n# about x\nx = 100%%\nnew = n\n\n[c]\nq = 5\n');
    });

    test('errors where Python raises, without the content', () {
      for (final text in [
        '[a]\nx=1\n[a]\ny=2\n',
        '[a]\nx=1\nX=2\n',
        'secret=1\n',
        '[a]\nsecret\n',
      ]) {
        expect(
            () => IniFile.parse(text),
            throwsA(isA<FormatException>().having(
                (e) => e.toString(), 'text', isNot(contains('secret')))));
      }
    });

    test('Python reads what is written here', () {
      final ini = IniFile.parse(fixture('profiles.cfg'));
      writeProfile(
          ini,
          const ConnectionProfile(
              name: 'Neu [1]',
              serverUrl: 'https://a.example.com/x%20y',
              database: 'd',
              login: 'ü'));
      final path = '${temp.path}/profiles.cfg';
      File(path).writeAsStringSync(ini.toString());
      final ProcessResult result;
      try {
        result = Process.runSync(
            'python3',
            [
              '-I',
              '-c',
              'import configparser, json, sys\n'
                  'p = configparser.ConfigParser()\n'
                  'p.read(sys.argv[1], encoding="utf-8")\n'
                  'print(json.dumps({s: dict(p.items(s)) for s in p.sections()}))',
              path
            ],
            stdoutEncoding: utf8);
      } on ProcessException {
        return markTestSkipped('no python3');
      }
      final read = jsonDecode(result.stdout as String) as Map;
      expect(read.keys, ini.sections);
      for (final section in ini.sections) {
        expect(read[section],
            {for (final o in ini.options(section)) o: ini.get(section, o)});
      }
      expect((read['Neu [1]'] as Map)['host'], 'a.example.com:443');
    });
  });

  group('files of the Python client', () {
    test('read', () async {
      final config = pythonFiles(temp.path);
      final store = ProfileStore(config: config);
      final profiles = await store.load();
      expect(profiles.map((p) => p.name),
          ['Müller GmbH', 'Test 100%%', 'Unvollständig']);
      expect(profiles.first.sessionKeyOrNull,
          'erika@erp.example.com:8000/mueller');
      expect(await store.last(), 'Müller GmbH');
      expect(config.get('client.lang'), 'de');
      expect(config.getBool('client.code_scanner_sound'), isFalse);
      expect(config.fingerprint('ERP.example.com:8000'), hasLength(59));
      expect(config.fingerprint('local.example.com:8000'), '');
      expect(config.fingerprint('other:8000'), isNull);
      expect(config.deviceCookie('erika@ERP.example.com:8000/mueller'),
          'invented-cookie-1');
      expect(config.deviceCookie('jörg@erp.example.com:8000/mueller'),
          'invented-cookie-2');
    });

    test('changes keep everything unknown; 0600, no temporary files left; '
        'files of the GTK client untouched', () {
      final config = pythonFiles(temp.path);
      File('${temp.path}/accel.map').writeAsStringSync('gtk');
      expect(config.setAll({'client.lang': 'fr', 'login.service.port': 9000}),
          isTrue);
      expect(
          textOf('${temp.path}/tryton.conf'),
          fixture('tryton.conf')
              .replaceFirst('lang = de', 'lang = fr')
              .replaceFirst('service = \n', 'service = \nservice.port = 9000\n'));
      config.setFingerprint('[::1]:8000', '');
      expect(textOf('${temp.path}/known_hosts'),
          '${fixture('known_hosts')}::1:8000 \n');
      config.setDeviceCookie('erika@erp.example.com:8000/mueller', 'new');
      final cookies = textOf('${temp.path}/device_cookies');
      expect(cookies, contains(r'j\u00f6rg@'));
      expect(jsonDecode(cookies), hasLength(2));
      if (!Platform.isWindows) {
        for (final f in ['tryton.conf', 'known_hosts', 'device_cookies']) {
          expect(mode('${temp.path}/$f'), 0x180, reason: f);
        }
      }
      expect(File('${temp.path}/accel.map').readAsStringSync(), 'gtk');
      expect(temp.listSync().length, 5, reason: 'nothing left behind');
    });

    test('an unchanged setting does not write the file', () {
      final config = pythonFiles(temp.path);
      final file = File('${temp.path}/tryton.conf')
        ..setLastModifiedSync(DateTime(2020));
      config.setAll({'client.lang': 'de'});
      expect(file.lastModifiedSync(), DateTime(2020));
    });

    test('a file changed in between is read again', () {
      final config = pythonFiles(temp.path);
      config.get('client.lang');
      File('${temp.path}/tryton.conf').writeAsStringSync('[menu]\npane = 9\n');
      config.setAll({'client.lang': 'fr'});
      expect(config.get('menu.pane'), '9');
    });

    test('an unparsable file is backed up before it is replaced', () {
      final config = TrytonConfig(DirectoryConfigStorage(temp.path));
      File('${temp.path}/tryton.conf').writeAsStringSync('broken');
      expect(config.get('client.lang'), isNull);
      expect(temp.listSync(), hasLength(1), reason: 'reading: no backup');
      config.setAll({'client.lang': 'de'});
      final backup = temp.listSync().whereType<File>().singleWhere(
          (f) => f.uri.pathSegments.last.startsWith('tryton_'));
      expect(backup.readAsStringSync(), 'broken');
      expect(config.get('client.lang'), 'de');
    });

    test('a write that fails leaves the old file and does not throw', () {
      final config = TrytonConfig(DirectoryConfigStorage('${temp.path}/none'));
      expect(config.setAll({'client.lang': 'de'}), isFalse);
    });

    test('a symbolic link stays one', () {
      Directory('${temp.path}/a').createSync();
      File('${temp.path}/real.conf').writeAsStringSync('[client]\nlang = de\n');
      Link('${temp.path}/a/tryton.conf').createSync('${temp.path}/real.conf');
      TrytonConfig(DirectoryConfigStorage('${temp.path}/a'))
          .setAll({'client.lang': 'fr'});
      expect(FileSystemEntity.isLinkSync('${temp.path}/a/tryton.conf'), isTrue);
      expect(File('${temp.path}/real.conf').readAsStringSync(),
          contains('lang = fr'));
    }, skip: Platform.isWindows);

    test('Windows: ANSI and CRLF like Python writes them', () {
      final storage = DirectoryConfigStorage(temp.path, windows: true);
      storage.write('profiles.cfg', '[Müller]\nhost = h\n');
      expect(File('${temp.path}/profiles.cfg').readAsBytesSync(),
          latin1.encode('[Müller]\r\nhost = h\r\n'));
      expect(TrytonConfig(storage).readIni('profiles.cfg').sections, ['Müller']);
      // a text taken over as it was read: CRLF is not doubled
      storage.write('ca_certs', 'a\r\nb\n');
      storage.write('ca_certs', '${storage.read('ca_certs')}c\n');
      expect(File('${temp.path}/ca_certs').readAsStringSync(),
          'a\r\nb\r\nc\r\n');
      // Python's known_hosts: os.linesep in text mode
      File('${temp.path}/known_hosts').writeAsStringSync('h:1 \r\r\n');
      expect(TrytonConfig(storage).knownHosts(), {'h:1': ''});
    });

    test('port of the login service: survives the Python client dropping '
        'login.service.port', () async {
      final config =
          TrytonConfig.instance = TrytonConfig(DirectoryConfigStorage(temp.path));
      expect(await loadLoginServicePort(), 8001);
      await saveLoginServicePort(9000);
      expect(config.get('login.service.port'), '9000');
      config.setAll({'login.service.port': null});
      expect(await loadLoginServicePort(), 9000);
      await saveLoginServicePort(8001);
      expect(await loadLoginServicePort(), 8001);
    });
  });

  group('directory at the start', () {
    test('created with 0700; files copied from the newest older series', () {
      File file(String name) =>
          File('${temp.path}/$name')..parent.createSync(recursive: true);
      file('7.8/tryton.conf').writeAsStringSync('[client]\nlang = fr\n');
      file('8.0/ca_certs').writeAsStringSync('pem');
      file('7.8/ca_certs').writeAsStringSync('old');
      file('8.0/device_cookies').writeAsStringSync('{}');
      final config = openConfig(root: temp.path, series: '8.2')!;
      if (!Platform.isWindows) expect(mode('${temp.path}/8.2'), 0x1C0);
      expect(config.get('client.lang'), 'fr');
      expect(config.storage.read('ca_certs'), 'pem');
      expect(config.storage.read('device_cookies'), isNull,
          reason: 'not copied by Python either');
      // existing files are never replaced
      config.setAll({'client.lang': 'de'});
      expect(openConfig(root: temp.path, series: '8.2')!.get('client.lang'), 'de');
    });

    test('macOS without ~/.config: the container, moved once it is usable',
        () async {
      // a file where the directory should be: cannot be created
      final blocker = File('${temp.path}/real')..writeAsStringSync('');
      final fallback = '${temp.path}/container';
      TrytonConfig open() => openConfig(
          root: '${temp.path}/real', fallbackRoot: fallback, series: '8.2')!;
      var config = open();
      expect((config.storage as DirectoryConfigStorage).path,
          seriesPath(fallback));
      final store = ProfileStore(config: config);
      await store.load(); // demo
      await store.save([
        const ConnectionProfile(
            name: 'A', serverUrl: 'a.example.com', database: 'a', login: 'u')
      ]);
      await store.setLast('A');
      config.setDeviceCookie('u@a.example.com:8000/a', 'invented');

      blocker.deleteSync();
      pythonFiles('${temp.path}/real/8.2');
      config = open();
      expect((config.storage as DirectoryConfigStorage).path,
          seriesPath('${temp.path}/real'));
      expect((await ProfileStore(config: config).load()).map((p) => p.name),
          containsAll(['Müller GmbH', 'A']));
      expect(config.get('login.profile'), 'Müller GmbH', reason: 'Python wins');
      expect(config.deviceCookie('u@a.example.com:8000/a'), 'invented');
      expect(Directory('$fallback/8.2').existsSync(), isFalse);
    });
  });

  group('migration of shared_preferences', () {
    Map<String, Object> old() => {
          'tryton_profiles': jsonEncode([
            {
              'name': 'demo8.2.tryton.org',
              'server_url': 'https://demo8.2.tryton.org',
              'database': 'demo8.2',
              'login': 'demo'
            },
            // the same as Python's „Müller GmbH“
            {
              'name': 'Firma',
              'server_url': 'erp.example.com',
              'database': 'mueller',
              'login': 'erika'
            },
            // the same name, another server
            {
              'name': 'Unvollständig',
              'server_url': 'https://own.example.com',
              'database': 'own',
              'login': 'u'
            },
          ]),
          'tryton_profile_last': 'Unvollständig',
          'tryton_known_hosts': jsonEncode(
              {'own.example.com:8000': 'http', 'erp.example.com:8000': 'http'}),
          'tryton_device_cookies': jsonEncode({
            'erika@erp.example.com:8000/mueller': 'mine',
            'u@own.example.com:443/own': 'own',
            'tryton': {'admin': 'oldest format'},
          }),
          'tryton_login_service_port': 9001,
          'app_locale': 'fr',
          'tryton_login_language': 'es',
          'tryton_app_theme': 'stays',
        };

    test('into Python files: existing entries win, old keys removed', () async {
      SharedPreferences.setMockInitialValues(old());
      final prefs = await SharedPreferences.getInstance();
      final config = pythonFiles(temp.path);
      expect(await migratePreferences(prefs, config), isTrue);
      final profiles = await ProfileStore(config: config).load();
      expect(profiles.map((p) => p.name), [
        'Müller GmbH',
        'Test 100%%',
        'Unvollständig',
        'Unvollständig 2',
      ]);
      expect(profiles.last.serverUrl, 'https://own.example.com');
      expect(config.get('login.profile'), 'Müller GmbH');
      expect(config.get('client.lang'), 'de');
      expect(config.get('login.service.port'), '9001');
      expect(config.fingerprint('erp.example.com:8000'), hasLength(59));
      expect(config.fingerprint('own.example.com:8000'), '');
      expect(config.deviceCookie('erika@erp.example.com:8000/mueller'),
          'invented-cookie-1');
      expect(config.deviceCookie('u@own.example.com:443/own'), 'own');
      expect(config.deviceCookies(), hasLength(3));
      expect(prefs.getKeys(), {'tryton_app_theme'});
    });

    test('into an empty directory: everything, the demo like Python', () async {
      SharedPreferences.setMockInitialValues(old());
      final prefs = await SharedPreferences.getInstance();
      final config = TrytonConfig(DirectoryConfigStorage(temp.path));
      await migratePreferences(prefs, config);
      final store = ProfileStore(config: config);
      expect((await store.load()).map((p) => p.name),
          ['demo8.2.tryton.org', 'Firma', 'Unvollständig']);
      expect((await store.load()).first, demoProfile('8.2'));
      expect(await store.last(), 'Unvollständig');
      expect(config.get('client.lang'), 'fr');
    });

    test('not writable: the old settings stay for the next start', () async {
      SharedPreferences.setMockInitialValues(old());
      final prefs = await SharedPreferences.getInstance();
      final config = TrytonConfig(DirectoryConfigStorage('${temp.path}/none'));
      expect(await migratePreferences(prefs, config), isFalse);
      expect(prefs.getKeys(), old().keys.toSet());
    });

    test('the oldest format: single server and database', () async {
      SharedPreferences.setMockInitialValues({
        'login_server_url': 'http://srv:8000',
        'login_database': 'tryton',
      });
      final config = TrytonConfig(DirectoryConfigStorage(temp.path));
      await migratePreferences(await SharedPreferences.getInstance(), config,
          storedLogin: () async => 'admin');
      final store = ProfileStore(config: config);
      expect((await store.load()).single.sessionKeyOrNull,
          'admin@srv:8000/tryton');
      expect(await store.last(), 'Standard');
    });
  });
}
