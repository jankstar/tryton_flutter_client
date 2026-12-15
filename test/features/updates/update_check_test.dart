import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/features/updates/update_banner.dart';
import 'package:tryton_flutter_client/features/updates/update_check.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

/// Fake GitHub: answers the release list (or a status / a broken
/// connection) and counts the requests.
class _FakeGitHub implements HttpClientAdapter {
  _FakeGitHub(this.releases);

  List<Object?> releases;
  int status = 200;
  bool offline = false;
  int requests = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests++;
    expect(options.uri.toString(), startsWith(releasesUrl));
    if (offline) {
      throw DioException.connectionError(
          requestOptions: options, reason: 'offline');
    }
    return ResponseBody.fromString(
        status == 200 ? jsonEncode(releases) : '{"message": "rate limit"}',
        status,
        headers: {
          'content-type': ['application/json'],
        });
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _release(String tag,
        {bool draft = false, bool? prerelease, List<String>? assets}) =>
    {
      'tag_name': tag,
      'draft': draft,
      'prerelease': prerelease ?? tag.contains('-'),
      'html_url': 'https://github.com/x/releases/tag/$tag',
      'assets': [
        for (final a in assets ??
            [
              'macos.dmg',
              'windows-setup.exe',
              'android.apk',
              'linux-x64.AppImage',
              'linux-x64.tar.gz',
              'linux-arm64.AppImage',
            ])
          {
            'name': 'TrytonFlutterClient-$tag-$a',
            'browser_download_url': 'https://dl/$tag/$a',
          },
      ],
    };

AppVersion _v(String s) => AppVersion.tryParse(s)!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('version order', () {
    test('SemVer with beta suffixes', () {
      final ordered = [
        '8.0.0-beta.1',
        '8.0.0-beta.2',
        '8.0.0-beta.10',
        '8.0.0',
        '8.0.1-beta.1',
        '8.0.1-beta.2',
        '8.0.1',
        '8.0.2',
        '8.2.0',
      ].map(_v).toList();
      for (var i = 0; i < ordered.length; i++) {
        for (var j = 0; j < ordered.length; j++) {
          expect(ordered[i].compareTo(ordered[j]).sign, (i - j).sign,
              reason: '${ordered[i]} vs ${ordered[j]}');
        }
      }
      expect(_v('v8.0.1-beta.2').toString(), '8.0.1-beta.2');
      expect(_v('8.0.1-beta.2').isPrerelease, isTrue);
      expect(_v('8.0.1').isPrerelease, isFalse);
      expect(_v('8.0.1').series, '8.0');
      expect(_v('8.0.1-beta') > _v('8.0.1-alpha.9'), isTrue);
      expect(_v('8.0.1-beta.2') > _v('8.0.1-beta'), isTrue);
      expect(AppVersion.tryParse('latest'), isNull);
      expect(AppVersion.tryParse('8.0'), isNull);
    });
  });

  group('release choice', () {
    final list = [
      _release('v8.2.0'),
      _release('v8.2.1-beta.1'),
      _release('v8.0.3', draft: true),
      _release('v8.0.2-beta.1'),
      _release('v8.0.1'),
      _release('v8.0.1-beta.2'),
      _release('v8.0.0'),
      _release('nightly'),
    ];

    test('only the own series, no drafts, newer than installed', () {
      expect(
          newestRelease(list,
                  installed: _v('8.0.0'),
                  series: '8.0',
                  includePrereleases: false)!
              .version,
          _v('8.0.1'));
      expect(
          newestRelease(list,
                  installed: _v('8.0.0'),
                  series: '8.0',
                  includePrereleases: true)!
              .version,
          _v('8.0.2-beta.1'),
          reason: '8.2 tags and the 8.0.3 draft are ignored');
      expect(
          newestRelease(list,
              installed: _v('8.0.2-beta.1'),
              series: '8.0',
              includePrereleases: true),
          isNull);
      expect(
          newestRelease(list,
                  installed: _v('8.0.1-beta.1'),
                  series: '8.0',
                  includePrereleases: false)!
              .version,
          _v('8.0.1'));
    });

    test('the app of branch main (series 8.2) sees only 8.2 releases', () {
      // default series = kClientVersion of this branch
      expect(
          newestRelease(list,
                  installed: _v('8.2.0-beta.1'), includePrereleases: true)!
              .version,
          _v('8.2.1-beta.1'));
      expect(
          newestRelease(list,
                  installed: _v('8.2.0-beta.1'), includePrereleases: false)!
              .version,
          _v('8.2.0'));
      expect(
          newestRelease([_release('v8.0.9'), _release('v8.4.0')],
              installed: _v('8.2.0'), includePrereleases: true),
          isNull,
          reason: 'releases of 8.0 and 8.4 are never announced');
    });

    test('GitHub prerelease flag without a suffix counts as test version', () {
      final flagged = [_release('v8.0.4', prerelease: true)];
      expect(
          newestRelease(flagged,
              installed: _v('8.0.0'),
              series: '8.0',
              includePrereleases: false),
          isNull);
    });

    test('asset per platform, else the release page', () {
      final r = ReleaseInfo.fromJson(_release('v8.0.1'))!;
      expect(r.downloadUrl(TargetPlatform.macOS), 'https://dl/v8.0.1/macos.dmg');
      expect(r.downloadUrl(TargetPlatform.windows),
          'https://dl/v8.0.1/windows-setup.exe');
      expect(
          r.downloadUrl(TargetPlatform.android), 'https://dl/v8.0.1/android.apk');
      expect(r.downloadUrl(TargetPlatform.linux),
          'https://dl/v8.0.1/linux-x64.AppImage');
      expect(r.downloadUrl(TargetPlatform.linux, linuxArch: 'arm64'),
          'https://dl/v8.0.1/linux-arm64.AppImage');
      expect(r.downloadUrl(TargetPlatform.fuchsia),
          'https://github.com/x/releases/tag/v8.0.1');
      final noAssets =
          ReleaseInfo.fromJson(_release('v8.0.1', assets: ['macos.dmg']))!;
      expect(noAssets.downloadUrl(TargetPlatform.windows),
          'https://github.com/x/releases/tag/v8.0.1');
    });

    test('no check on iOS and the web', () {
      expect(updateCheckSupported(TargetPlatform.iOS, false), isFalse);
      expect(updateCheckSupported(TargetPlatform.macOS, true), isFalse);
      for (final p in [
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.android,
      ]) {
        expect(updateCheckSupported(p, false), isTrue, reason: '$p');
      }
    });
  });

  group('UpdateNotifier', () {
    // the notifier uses the series of this branch (kClientVersion = 8.2)
    late _FakeGitHub github;
    late DateTime now;

    UpdateNotifier notifier(String installed) {
      final n = UpdateNotifier(
        githubReleaseFetcher(Dio()..httpClientAdapter = github),
        installed: installed,
        platformOverride: TargetPlatform.macOS,
        now: () => now,
      );
      addTearDown(n.dispose);
      return n;
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      now = DateTime(2026, 12, 4, 9);
      github = _FakeGitHub([
        _release('v8.0.0'),
        _release('v8.2.1'),
        _release('v8.2.1-beta.2'),
      ]);
    });

    test('a newer version is announced with the download of the platform',
        () async {
      final n = notifier('8.2.0');
      await n.checkIfDue();
      expect(n.state.available!.version, _v('8.2.1'));
      expect(n.downloadUrl(n.state.available!), 'https://dl/v8.2.1/macos.dmg');
    });

    test('beta default: on for an installed test version, off otherwise',
        () async {
      final beta = notifier('8.2.1-beta.1');
      await beta.checkIfDue();
      expect(beta.state.includeBeta, isTrue);
      expect(beta.state.available!.version, _v('8.2.1'));

      SharedPreferences.setMockInitialValues({});
      github.releases = [_release('v8.2.1-beta.2')];
      final stable = notifier('8.2.0');
      await stable.checkIfDue();
      expect(stable.state.includeBeta, isFalse);
      expect(stable.state.available, isNull, reason: 'betas off');
    });

    test('a dismissed version is not announced again, a newer one is',
        () async {
      var n = notifier('8.2.0');
      await n.checkIfDue();
      await n.dismiss();
      expect(n.state.available, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(UpdateNotifier.dismissedKey), '8.2.1');

      // the next day, the same release: nothing
      now = now.add(const Duration(days: 2));
      n = notifier('8.2.0');
      await n.checkIfDue();
      expect(github.requests, 2);
      expect(n.state.available, isNull);

      // a newer release
      github.releases = [_release('v8.2.2'), ...github.releases];
      now = now.add(const Duration(days: 2));
      n = notifier('8.2.0');
      await n.checkIfDue();
      expect(n.state.available!.version, _v('8.2.2'));
    });

    test('at most one automatic check per day; a found version stays shown',
        () async {
      var n = notifier('8.2.0');
      await n.checkIfDue();
      expect(github.requests, 1);

      now = now.add(const Duration(hours: 20));
      n = notifier('8.2.0'); // next start the same day
      await n.checkIfDue();
      expect(github.requests, 1, reason: 'within the interval');
      expect(n.state.available!.version, _v('8.2.1'),
          reason: 'the release found before is still shown');

      now = now.add(const Duration(hours: 5));
      await n.checkIfDue();
      expect(github.requests, 2);
    });

    test('switched off: no automatic check, „Check now“ still works',
        () async {
      final n = notifier('8.2.0');
      await n.setEnabled(false);
      await n.checkIfDue();
      expect(github.requests, 0);
      expect(await n.checkNow(), UpdateCheckResult.available);
      expect(github.requests, 1);
    });

    test('offline and rate limit: silent; offline is tried again', () async {
      github.offline = true;
      final n = notifier('8.2.0');
      await n.checkIfDue();
      expect(n.state.available, isNull);
      expect(n.state.checking, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(UpdateNotifier.lastCheckKey), isNull,
          reason: 'no connection: checked again at the next start');
      await n.checkIfDue();
      expect(github.requests, 2);

      github
        ..offline = false
        ..status = 403;
      expect(await n.checkNow(), UpdateCheckResult.failed);
      expect(prefs.getInt(UpdateNotifier.lastCheckKey), isNotNull,
          reason: 'a refused answer waits for the interval');
      await n.checkIfDue();
      expect(github.requests, 3);

      github.status = 429;
      now = now.add(const Duration(days: 1));
      await n.checkIfDue();
      expect(n.state.available, isNull);
    });

    test('„Check now“ without update and after a dismiss', () async {
      github.releases = [_release('v8.2.0')];
      var n = notifier('8.2.0');
      expect(await n.checkNow(), UpdateCheckResult.none);
      expect(n.state.available, isNull);

      github.releases = [_release('v8.2.1')];
      n = notifier('8.2.0');
      await n.checkNow();
      await n.dismiss();
      expect(await n.checkNow(), UpdateCheckResult.available);
      expect(n.state.available!.version, _v('8.2.1'),
          reason: 'asked for explicitly');
    });

    test('settings are saved and loaded', () async {
      var n = notifier('8.2.0');
      await n.setEnabled(false);
      await n.setIncludeBeta(true);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(UpdateNotifier.enabledKey), isFalse);
      expect(prefs.getBool(UpdateNotifier.betaKey), isTrue);
      n = notifier('8.2.0');
      await n.checkNow(); // awaits the load
      expect(n.state.enabled, isFalse);
      expect(n.state.includeBeta, isTrue);
    });

    test('switching betas off hides a found test version', () async {
      github.releases = [_release('v8.2.1-beta.3')];
      final n = notifier('8.2.1-beta.2');
      await n.checkIfDue();
      expect(n.state.available!.version, _v('8.2.1-beta.3'));
      await n.setIncludeBeta(false);
      expect(n.state.available, isNull);
      await n.setIncludeBeta(true);
      expect(n.state.available!.version, _v('8.2.1-beta.3'));
    });
  });

  group('widgets', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    late _FakeGitHub github;

    Widget app(Widget child) => ProviderScope(
          overrides: [
            updateProvider.overrideWith((ref) => UpdateNotifier(
                  githubReleaseFetcher(Dio()..httpClientAdapter = github),
                  installed: '8.2.0',
                  platformOverride: TargetPlatform.macOS,
                )),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(children: [
                const UpdateBanner(),
                Expanded(child: SingleChildScrollView(child: child)),
              ]),
            ),
          ),
        );

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      github = _FakeGitHub([_release('v8.2.0')]);
    });

    testWidgets('„Check now“ without and with update; the bar and closing it',
        (tester) async {
      await tester.pumpWidget(app(const UpdateSettingsSection()));
      await tester.pump();
      expect(find.byKey(const ValueKey('update-banner')), findsNothing);
      expect(find.text('Check for updates'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('update-check-now')));
      await settle(tester);
      expect(find.text('No update available'), findsOneWidget);
      expect(find.byKey(const ValueKey('update-banner')), findsNothing);

      github.releases = [_release('v8.2.1'), _release('v8.2.0')];
      await tester.tap(find.byKey(const ValueKey('update-check-now')));
      await settle(tester);
      expect(find.text('New version 8.2.1 available'), findsNWidgets(2),
          reason: 'result in the dialog and the bar');
      expect(find.byKey(const ValueKey('update-download')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('update-close')));
      await settle(tester);
      expect(find.byKey(const ValueKey('update-banner')), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(UpdateNotifier.dismissedKey), '8.2.1');
    });

    testWidgets('the switches save the settings', (tester) async {
      await tester.pumpWidget(app(const UpdateSettingsSection()));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('update-check-enabled')));
      await tester.tap(find.byKey(const ValueKey('update-include-beta')));
      await tester.pump();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(UpdateNotifier.enabledKey), isFalse);
      expect(prefs.getBool(UpdateNotifier.betaKey), isTrue);
    });
  });
}
