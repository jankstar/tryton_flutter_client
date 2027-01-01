import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/core/config/tryton_config.dart';
import 'package:tryton_flutter_client/core/session/profiles.dart';
import 'package:tryton_flutter_client/core/session/session.dart';
import 'package:tryton_flutter_client/core/session/session_store.dart';
import 'package:tryton_flutter_client/features/actions/url_opener.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/auth/login_screen.dart';
import 'package:tryton_flutter_client/features/shell/app_shell.dart';
import 'package:tryton_flutter_client/features/shell/tab_manager.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

import '../views/form_harness.dart';

const _a = 'tryton://a.example:8000/a/model/party.party;name=%22A%22';
const _b = 'tryton://b.example:8000/b/model/party.party;name=%22B%22';
const _b2 = 'tryton://b.example:8000/b/model/sale.sale;name=%22B2%22';

class _Server extends FakeFormRpc {
  _Server(super.handlers);
  @override
  Future<String> serverVersion() async => '$kClientVersion.0';
}

/// `tryton://` links of the operating system with the real shell and login
/// screen (T11 R2): the profile is switched with one question and the URL
/// opened exactly once after the login.
void main() {
  /// Logged in to profile A; B has a stored session too, if [sessionB].
  Future<ProviderContainer> start(WidgetTester tester,
      {bool sessionB = true, bool loggedIn = true}) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TrytonConfig.instance.storage.write(
        'profiles.cfg',
        '[A]\nhost = a.example:8000\ndatabase = a\nusername = anna\n'
            '[B]\nhost = b.example:8000\ndatabase = b\nusername = ben\n');
    await ProfileStore().setLast('A');
    for (final (login, x) in [
      if (loggedIn) ('anna', 'a'),
      if (sessionB) ('ben', 'b'),
    ]) {
      await SecureSessionStore().write(StoredSession(
          baseUrl: 'http://$x.example:8000/',
          database: x,
          login: login,
          userId: 1,
          token: 'token'));
    }
    Object? tree(List<dynamic> _) => {
          'type': 'tree',
          'view_id': 1,
          'arch': '<tree><field name="name"/></tree>',
          'fields': {
            'name': {'type': 'char', 'string': 'Name'},
          },
        };
    final rpc = _Server({
      'model.res.user.get_preferences': (_) => <String, dynamic>{},
      'common.db.login': (_) => [1, 'token', null],
      for (final m in ['party.party', 'sale.sale']) ...{
        'model.$m.fields_view_get': tree,
        'model.$m.search': (_) => <int>[],
        'model.$m.search_count': (_) => 0,
      },
    });
    final container = ProviderContainer(
        overrides: [rpcClientProvider.overrideWithValue(rpc)]);
    addTearDown(container.dispose);
    final router = GoRouter(initialLocation: '/login', routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/app', builder: (_, _) => const AppShell()),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    await pumpFrames(tester);
    expect(find.byType(AppShell), loggedIn ? findsOneWidget : findsNothing);
    return container;
  }

  /// A link of the operating system (`DeepLinks` in app.dart).
  void arrive(ProviderContainer container, String url) =>
      container.read(incomingTrytonUrlsProvider.notifier).add(url);

  List<String> tabs(ProviderContainer container) =>
      [for (final t in container.read(tabsProvider).tabs) t.title];

  final question = find.byKey(const ValueKey('dialog-ok'));

  Future<void> answer(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await pumpFrames(tester);
  }

  testWidgets('another profile, confirmed: one question, opened exactly once '
      'after the login', (tester) async {
    final container = await start(tester);
    arrive(container, _b);
    await pumpFrames(tester);
    expect(question, findsOneWidget);
    await answer(tester, 'dialog-ok');
    expect(question, findsNothing, reason: 'no second question');
    expect(container.read(sessionProvider).login, 'ben');
    expect(tabs(container), ['B']);

    // back to A with a link: nothing of B is opened once more
    arrive(container, _a);
    await pumpFrames(tester);
    await answer(tester, 'dialog-ok');
    expect(find.byType(LoginScreen), findsOneWidget,
        reason: 'the logout removed the session of A');
    unawaited(container
        .read(authProvider.notifier)
        .login('a.example:8000', 'a', 'anna', 'x'));
    await pumpFrames(tester);
    expect(find.byType(AppShell), findsOneWidget);
    expect(tabs(container), ['A']);
  });

  testWidgets('without a session of the other profile: its login form, the '
      'URL waits', (tester) async {
    final container = await start(tester, sessionB: false);
    arrive(container, _b);
    await pumpFrames(tester);
    await answer(tester, 'dialog-ok');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('b.example:8000'), findsOneWidget);
    expect(question, findsNothing);
    expect(container.read(urlsAfterLoginProvider), [_b]);
  });

  testWidgets('cancelled: nothing happens, the URL is dropped',
      (tester) async {
    final container = await start(tester);
    arrive(container, _b);
    await pumpFrames(tester);
    await answer(tester, 'dialog-cancel');
    expect(question, findsNothing);
    expect(container.read(sessionProvider).login, 'anna');
    expect(tabs(container), isEmpty);
    expect(container.read(incomingTrytonUrlsProvider), isEmpty);
    expect(container.read(urlsAfterLoginProvider), isEmpty);
  });

  testWidgets('a tab stays open (its save prompt cancelled): no switch, the '
      'URL is dropped', (tester) async {
    final container = await start(tester);
    arrive(container, _a);
    await pumpFrames(tester);
    final tab = container.read(tabsProvider).tabs.single;
    container
        .read(tabsProvider.notifier)
        .addCloseGuard(tab.id, () async => false);
    arrive(container, _b);
    await pumpFrames(tester);
    await answer(tester, 'dialog-ok');
    expect(container.read(sessionProvider).login, 'anna');
    expect(container.read(urlsAfterLoginProvider), isEmpty);
    expect(await ProfileStore().last(), 'A');
  });

  testWidgets('the current profile: opened at once without a question',
      (tester) async {
    final container = await start(tester);
    arrive(container, _a);
    await pumpFrames(tester);
    expect(question, findsNothing);
    expect(tabs(container), ['A']);
  });

  testWidgets('two links in a row for the other profile: one question, both '
      'opened once', (tester) async {
    final container = await start(tester);
    arrive(container, _b);
    arrive(container, _b2);
    await pumpFrames(tester);
    await answer(tester, 'dialog-ok');
    expect(question, findsNothing);
    expect(tabs(container), ['B', 'B2']);
  });

  testWidgets('two links, the other and the current profile: the current '
      'one opens, the question for the other', (tester) async {
    final container = await start(tester);
    arrive(container, _b);
    arrive(container, _a);
    await pumpFrames(tester);
    expect(question, findsOneWidget);
    await answer(tester, 'dialog-cancel');
    expect(question, findsNothing);
    expect(tabs(container), ['A']);
  });

  testWidgets('a link at the login screen: its profile and session, opened '
      'after the login', (tester) async {
    final container = await start(tester, loggedIn: false);
    arrive(container, _b);
    await pumpFrames(tester);
    expect(container.read(sessionProvider).login, 'ben');
    expect(question, findsNothing);
    expect(tabs(container), ['B']);
    expect(container.read(urlsAfterLoginProvider), isEmpty);
  });
}
