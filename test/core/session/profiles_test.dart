import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/config/ini_file.dart';
import 'package:tryton_flutter_client/core/config/tryton_config.dart';
import 'package:tryton_flutter_client/core/session/profiles.dart';
import 'package:tryton_flutter_client/core/session/session.dart'
    show kAppVersion, kClientVersion;
import 'package:tryton_flutter_client/core/session/session_store.dart';

/// Connection profiles (spec 3.1, 16; H6) and the stored sessions per
/// `login@host:port/db`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProfileStore', () {
    String file() => TrytonConfig.instance.storage.read('profiles.cfg')!;
    void write(List<ConnectionProfile> profiles) {
      final ini = IniFile.empty();
      for (final p in profiles) {
        writeProfile(ini, p);
      }
      TrytonConfig.instance.storage.write('profiles.cfg', ini.toString());
    }

    test('empty profile list (new installation): the demo profile of the '
        'series, no password, no localhost', () async {
      final store = ProfileStore();
      final profiles = await store.load();
      expect(profiles, [
        const ConnectionProfile(
            name: 'demo8.2.tryton.org',
            serverUrl: 'demo8.2.tryton.org',
            database: 'demo8.2',
            login: 'demo'),
      ]);
      expect(isDemoProfile(profiles.single), isTrue);
      final raw = file();
      expect(raw, isNot(contains('localhost')));
      expect(raw, isNot(contains('password')), reason: 'the password is not stored');
      // no profile used last: the demo profile is preselected
      expect(await store.last(), isNull);
      expect(ProfileStore.preselected(profiles, null), profiles.single);
    });

    test('a stored empty list (all deleted) gives the demo profile again',
        () async {
      write(const []);
      expect((await ProfileStore().load()).single.name, 'demo8.2.tryton.org');
    });

    test('existing profiles: no demo profile (also after deleting it)',
        () async {
      const firma = ConnectionProfile(
          name: 'Firma', serverUrl: 'erp.example.com', database: 'f', login: 'jan');
      write(const [firma]);
      expect(await ProfileStore().load(), [firma]);
      expect(ProfileStore.preselected([firma], null), firma);
    });

    test('old demo7.6.tryton.org is removed, demo8.2 added; others stay',
        () async {
      const firma = ConnectionProfile(
          name: 'Firma', serverUrl: 'erp.example.com', database: 'f', login: 'jan');
      const old = ConnectionProfile(
          name: 'demo7.6.tryton.org',
          serverUrl: 'demo7.6.tryton.org',
          database: 'demo7.6',
          login: 'demo');
      const oldHttps = ConnectionProfile(
          name: 'Alte Demo', serverUrl: 'https://demo6.0.tryton.org:443', database: 'demo6.0');
      write(const [old, firma, oldHttps]);
      await ProfileStore().setLast('demo7.6.tryton.org');
      final store = ProfileStore();
      final profiles = await store.load();
      expect(profiles.map((p) => p.name), ['Firma', 'demo8.2.tryton.org']);
      expect(profiles.last, demoProfile('8.2'));
      // saved: the next start reads the cleaned list
      final raw = file();
      expect(raw, isNot(contains('demo7.6')));
      // the profile used last is gone: the demo profile is preselected
      expect(ProfileStore.preselected(profiles, await store.last()), profiles.last);
    });

    test('nothing removed: the deleted demo profile is not added again',
        () {
      const firma = ConnectionProfile(name: 'Firma', serverUrl: 'erp.example.com');
      const other = ConnectionProfile(name: 'Test', serverUrl: 'demo.example.org');
      expect(ProfileStore.withDemo([firma, other], '8.0'), [firma, other]);
      // the current demo kept under another name: no second one
      const renamed = ConnectionProfile(
          name: 'Meine Demo', serverUrl: 'demo8.0.tryton.org', database: 'demo8.0');
      const old = ConnectionProfile(name: 'x', serverUrl: 'demo7.6.tryton.org');
      expect(ProfileStore.withDemo([renamed, old], '8.0'), [renamed]);
    });

    test('the series comes from the app version (TRYTON_SERIES / pubspec)',
        () async {
      expect(demoServer, 'demo$kClientVersion.tryton.org');
      expect(demoDatabase, 'demo$kClientVersion');
      expect(demoProfile(), demoProfile(kClientVersion));
      expect(kAppVersion, startsWith('$kClientVersion.'));
      // another series: demo8.2, and the 8.0 demo is an old one then
      write([demoProfile('8.0')]);
      final profiles = await ProfileStore(series: '8.2').load();
      expect(profiles, [
        const ConnectionProfile(
            name: 'demo8.2.tryton.org',
            serverUrl: 'demo8.2.tryton.org',
            database: 'demo8.2',
            login: 'demo'),
      ]);
    });

    test('create, rename, delete; no passwords stored', () async {
      final store = ProfileStore();
      var profiles = await store.load();
      profiles = ProfileStore.rename(profiles, demoProfile().name, 'Standard')!;
      profiles = ProfileStore.put(
          profiles,
          ConnectionProfile(
              name: ProfileStore.uniqueName(profiles, 'Standard'),
              serverUrl: 'http://other:8000',
              database: 'prod',
              login: 'jan'));
      expect(profiles.map((p) => p.name), ['Standard', 'Standard 2']);
      expect(ProfileStore.rename(profiles, 'Standard 2', 'Standard'), isNull,
          reason: 'name taken');
      expect(ProfileStore.rename(profiles, 'Standard 2', '  '), isNull);
      profiles = ProfileStore.rename(profiles, 'Standard 2', 'Prod')!;
      expect(profiles.map((p) => p.name), ['Standard', 'Prod']);
      profiles = [...profiles]..removeWhere((p) => p.name == 'Standard');
      await store.save(profiles);
      await store.setLast('Prod');

      final again = await ProfileStore().load();
      expect(again.single.name, 'Prod');
      expect(again.single.sessionKeyOrNull, 'jan@other:8000/prod');
      expect(await store.last(), 'Prod');
      final raw = file();
      expect(raw, isNot(contains('password')));
    });

    test('address with scheme or path: host as Python reads it, the address '
        'in an own option until Python changes the host', () async {
      final store = ProfileStore();
      const web = ConnectionProfile(
          name: 'Web',
          serverUrl: 'https://erp.example.com/tryton',
          database: 'db',
          login: 'jan',
          service: '/saml/x/login');
      await store.save([web]);
      final ini = IniFile.parse(file());
      expect(ini.get('Web', 'host'), 'erp.example.com:443');
      expect(await ProfileStore().load(), [web]);
      TrytonConfig.instance.updateIni('profiles.cfg',
          (ini) => ini.set('Web', 'host', 'new.example.com:8000'));
      expect((await ProfileStore().load()).single.serverUrl,
          'new.example.com:8000');
    });

    test('only the own changes are written: a profile Python added meanwhile '
        'stays; a renamed one keeps its unknown options', () async {
      const a = ConnectionProfile(
          name: 'A', serverUrl: 'a.example.com', database: 'a', login: 'u');
      const b = ConnectionProfile(
          name: 'B', serverUrl: 'b.example.com', database: 'b', login: 'u');
      write(const [a, b]);
      final store = ProfileStore();
      final loaded = await store.load();
      TrytonConfig.instance.updateIni('profiles.cfg', (ini) {
        ini.set('A', 'other', '1');
        ini.set('Python', 'host', 'p.example.com');
      });
      var edited = ProfileStore.rename(loaded, 'A', 'A2')!;
      edited = [...edited]..removeWhere((p) => p.name == 'B');
      await store.save(edited);
      final ini = IniFile.parse(file());
      expect(ini.sections, ['A2', 'Python']);
      expect(ini.get('A2', 'other'), '1');
      expect(ProfileStore.rename(loaded, 'A', 'DEFAULT'), isNull);
    });

    test('last login: like Python login.profile/host/db/login; without a '
        'profile the matching one', () async {
      write(const [
        ConnectionProfile(
            name: 'A', serverUrl: 'a.example.com', database: 'a', login: 'u')
      ]);
      final config = TrytonConfig.instance;
      await ProfileStore().setLast('A');
      expect(config.get('login.host'), 'a.example.com');
      expect(config.get('login.db'), 'a');
      expect(config.get('login.login'), 'u');
      config.setAll({'login.profile': ''});
      expect(await ProfileStore().last(), 'A');
      config.setAll({'login.db': 'other'});
      expect(await ProfileStore().last(), isNull);
    });

    test('serves host, port and database (deep links)', () {
      const p = ConnectionProfile(
          name: 'x', serverUrl: 'https://erp.example.com', database: 'db');
      expect(p.serves('erp.example.com', 443, 'db'), isTrue);
      expect(p.serves('erp.example.com', 8000, 'db'), isFalse);
      expect(p.serves('erp.example.com', 443, 'other'), isFalse);
    });
  });

  group('SecureSessionStore', () {
    StoredSession session(String login, String db) => StoredSession(
        baseUrl: 'http://srv:8000',
        database: db,
        login: login,
        userId: 1,
        token: 'tok-$login-$db');

    test('one session per login@host:port/db',
        () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = SecureSessionStore();
      await store.write(session('admin', 'a'));
      await store.write(session('jan', 'b'));
      expect((await store.read('admin@srv:8000/a'))?.token, 'tok-admin-a');
      expect((await store.read('jan@srv:8000/b'))?.token, 'tok-jan-b');
      expect(await store.read('admin@srv:8000/b'), isNull,
          reason: 'never the session of another user');
      await store.delete('admin@srv:8000/a');
      expect(await store.read('admin@srv:8000/a'), isNull);
      expect(await store.read('jan@srv:8000/b'), isNotNull,
          reason: 'the other profile keeps its session');
    });

    test('the single session of tryton_session_v1 moves to its key',
        () async {
      FlutterSecureStorage.setMockInitialValues({
        'tryton_session_v1': jsonEncode(session('admin', 'tryton').toJson()),
      });
      final store = SecureSessionStore();
      expect(await store.formerLogin(), 'admin');
      expect((await store.read('admin@srv:8000/tryton'))?.token,
          'tok-admin-tryton');
    });
  });
}
