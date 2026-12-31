import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/core/config/tryton_config.dart';
import 'package:tryton_flutter_client/core/session/login_service.dart';
import 'package:tryton_flutter_client/core/session/profiles.dart';
import 'package:tryton_flutter_client/features/auth/config_transfer.dart';
import 'package:tryton_flutter_client/features/auth/profile_editor.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';
import 'package:tryton_flutter_client/shared/utils/file_actions.dart';

/// Profile editor (spec 3.1, Python `DBListEditor`).
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const standard = ConnectionProfile(
      name: 'Standard',
      serverUrl: 'http://srv:8000',
      database: 'tryton',
      login: 'admin');

  /// Opens the editor; [result] receives its answer.
  Future<void> open(WidgetTester tester,
      void Function(({List<ConnectionProfile> profiles, String? selected})?) result,
      {ServerProbe? probe, Size size = const Size(1000, 800)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result(await showProfileEditor(context,
              profiles: const [standard],
              selected: 'Standard',
              probe: probe ??
                  (url) async => (version: '8.2.3', databases: ['tryton', 'test']))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('create, rename (taken name refused), fields, delete',
      (tester) async {
    ({List<ConnectionProfile> profiles, String? selected})? answer;
    await open(tester, (r) => answer = r);
    expect(find.byKey(const ValueKey('profile-Standard')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('profile-new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-New profile')), findsOneWidget);
    // a new profile takes the server of the one selected before
    expect(
        tester.widget<TextField>(find.byKey(const ValueKey('profile-server'))).controller!.text,
        'http://srv:8000');

    await tester.enterText(find.byKey(const ValueKey('profile-name')), 'Standard');
    await tester.tap(find.byKey(const ValueKey('profile-rename')));
    await tester.pumpAndSettle();
    expect(find.text('This profile name is already used.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('profile-name')), 'Prod');
    await tester.tap(find.byKey(const ValueKey('profile-rename')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-Prod')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('profile-database')), 'prod');
    await tester.enterText(find.byKey(const ValueKey('profile-login')), 'jan');

    // delete Standard
    await tester.tap(find.byKey(const ValueKey('profile-Standard')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-ok')));
    await tester.pumpAndSettle();

    expect(answer!.profiles, [
      const ConnectionProfile(
          name: 'Prod', serverUrl: 'http://srv:8000', database: 'prod', login: 'jan'),
    ]);
    expect(answer!.selected, 'Prod');
  });

  testWidgets('server check: database list, incompatible version, no '
      'connection', (tester) async {
    ({String? version, List<String>? databases}) probe =
        (version: '8.2.3', databases: <String>['tryton', 'test']);
    await open(tester, (_) {}, probe: (url) async => probe);
    await tester.tap(find.byKey(const ValueKey('profile-check')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-database-list')), findsOneWidget);
    expect(find.text('Tryton 8.2.3'), findsOneWidget);

    probe = (version: '7.6.1', databases: <String>['tryton']);
    await tester.tap(find.byKey(const ValueKey('profile-check')));
    await tester.pumpAndSettle();
    expect(find.text('Incompatible version of the server.'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-database')), findsOneWidget,
        reason: 'free text');

    probe = (version: null, databases: null);
    await tester.tap(find.byKey(const ValueKey('profile-check')));
    await tester.pumpAndSettle();
    expect(find.text('Could not connect to the server.'), findsOneWidget);
  });

  testWidgets('global port of the login service redirect (T9)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    ({List<ConnectionProfile> profiles, String? selected})? answer;
    await open(tester, (r) => answer = r);
    final port = find.byKey(const ValueKey('profile-service-port'));
    expect(tester.widget<TextField>(port).controller!.text, '8001');

    await tester.enterText(port, '70000');
    await tester.tap(find.byKey(const ValueKey('profile-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a port between 1 and 65535.'), findsOneWidget);
    expect(answer, isNull, reason: 'the editor stays open');

    await tester.enterText(port, '8123');
    await tester.tap(find.byKey(const ValueKey('profile-ok')));
    await tester.pumpAndSettle();
    expect(answer, isNotNull);
    expect(await loadLoginServicePort(), 8123);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('no login services on the platform: no port field',
      (tester) async {
    await open(tester, (_) {});
    expect(find.byKey(const ValueKey('profile-service-port')), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.fuchsia));

  group('import and export (iOS/Android, T12)', () {
    late _FakeFiles files;
    setUp(() => FileActions.instance = files = _FakeFiles());
    tearDown(() => FileActions.instance = FileActions());

    Future<void> import(WidgetTester tester, String name, String text) async {
      files.next = (name: name, bytes: utf8.encode(text));
      await tester.tap(find.byKey(const ValueKey('config-import')));
      await tester.pumpAndSettle();
    }

    Future<void> close(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('profiles.cfg: new ones added, saved with OK; exported in '
        'the same format', (tester) async {
      ({List<ConnectionProfile> profiles, String? selected})? answer;
      await open(tester, (r) => answer = r);
      await import(
          tester,
          'profiles.cfg',
          '[Same]\nhost = srv:8000\ndatabase = tryton\nusername = admin\n'
              '[Standard]\nhost = b.example.com\ndatabase = b\nusername = u\n');
      expect(find.text('Profiles added: 1. They are saved with OK.'),
          findsOneWidget);
      await close(tester, 'dialog-ok');
      expect(TrytonConfig.instance.storage.read('profiles.cfg'), isNull);

      await tester.tap(find.byKey(const ValueKey('config-export')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('profiles.cfg'));
      await tester.pumpAndSettle();
      expect(profilesOf(files.saved['profiles.cfg']!).map((p) => p.name),
          ['Standard', 'Standard 2']);

      await close(tester, 'profile-ok');
      expect(answer!.selected, 'Standard 2');
      expect(answer!.profiles.last.serverUrl, 'b.example.com');
    });

    testWidgets('unusable files: a message, nothing changes', (tester) async {
      await open(tester, (_) {});
      for (final text in [
        'just text',
        '[login]\nprofile = x\n',
        '-----BEGIN CERTIFICATE-----\nAAAA\n-----END CERTIFICATE-----\n',
      ]) {
        await import(tester, 'file', text);
        expect(
            find.text('The file contains neither certificates nor connection '
                'profiles.'),
            findsOneWidget);
        await close(tester, 'dialog-ok');
      }
      expect(TrytonConfig.instance.caCerts(), isEmpty);
    });

    testWidgets('certificates: only after the question, then ca_certs can be '
        'exported', (tester) async {
      final pem = _certificate();
      if (pem == null) return markTestSkipped('no openssl');
      await open(tester, (_) {});
      await import(tester, 'my.pem', pem);
      expect(find.textContaining('Trust the certificates in “my.pem” (1 new)?'),
          findsOneWidget);
      await close(tester, 'dialog-cancel');
      expect(TrytonConfig.instance.caCerts(), isEmpty);
      await import(tester, 'my.pem', pem);
      await close(tester, 'dialog-ok');
      expect(find.text('Certificates added: 1'), findsOneWidget);
      await close(tester, 'dialog-ok');
      expect(TrytonConfig.instance.caCerts(), hasLength(1));
      await tester.tap(find.byKey(const ValueKey('config-export')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ca_certs'));
      await tester.pumpAndSettle();
      expect(certificatesOf(files.saved['ca_certs']!), hasLength(1));
    });

    testWidgets('fits a phone; not on the desktop', (tester) async {
      await open(tester, (_) {}, size: const Size(390, 844));
      expect(find.byKey(const ValueKey('config-import')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester, 'profile-cancel');
      FileActions.instance = _FakeFiles(onPhone: false);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('config-import')), findsNothing);
      expect(find.byKey(const ValueKey('config-export')), findsNothing);
    });
  });
}

class _FakeFiles extends FileActions {
  _FakeFiles({this.onPhone = true});
  final bool onPhone;
  PickedFile? next;
  final Map<String, Uint8List> saved = {};

  @override
  bool get mobile => onPhone;

  @override
  Future<List<PickedFile>> pick(
          {bool multiple = false, bool images = false, String? filters}) async =>
      [?next];

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    saved[name] = bytes;
    return true;
  }
}

/// A self-signed certificate made for the test; null without openssl.
String? _certificate() {
  final temp = Directory.systemTemp.createTempSync('tryton_cert_');
  try {
    final result = Process.runSync('openssl', [
      ...['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '30'],
      ...['-subj', '/CN=test', '-keyout', '${temp.path}/key.pem'],
      ...['-out', '${temp.path}/cert.pem'],
    ]);
    return result.exitCode == 0
        ? File('${temp.path}/cert.pem').readAsStringSync()
        : null;
  } on ProcessException {
    return null;
  } finally {
    temp.deleteSync(recursive: true);
  }
}
