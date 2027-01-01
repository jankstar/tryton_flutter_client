import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/core/config/tryton_config.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';
import 'package:tryton_flutter_client/core/session/profiles.dart';
import 'package:tryton_flutter_client/core/session/session_store.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/auth/login_screen.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

/// Every token is valid; [gates] holds back the answer per login.
class _Server extends RpcClient {
  _Server() : super(baseUrl: 'http://localhost:8000/');

  /// `login@url` of every session check.
  final checks = <String>[];
  final gates = <String, Completer<void>>{};

  @override
  Future<dynamic> call(String database, String method, List<dynamic> params,
      {bool reAuth = true}) async {
    if (method == 'model.res.user.get_preferences') {
      final login = auth!.login;
      checks.add('$login@$baseUrl$database');
      await gates[login]?.future;
      return <String, dynamic>{};
    }
    return null;
  }
}

/// Only the session of exactly the chosen profile (user, server, database)
/// is resumed, never the one written last (T11 R1).
void main() {
  StoredSession session(String login, String server, String db) =>
      StoredSession(
          baseUrl: 'http://$server:8000/',
          database: db,
          login: login,
          userId: 1,
          token: 'token-$login');

  /// Profiles A and B with a stored session (B written last), „No session“
  /// (complete, B's server, another user) and „New“ (only a server).
  Future<(_Server, ProviderContainer)> start(WidgetTester tester,
      {required String? last,
      Map<String, Completer<void>> gates = const {}}) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TrytonConfig.instance.storage.write(
        'profiles.cfg',
        '[No session]\nhost = b.example:8000\ndatabase = b\nusername = other\n'
            '[A]\nhost = a.example:8000\ndatabase = a\nusername = anna\n'
            '[B]\nhost = b.example:8000\ndatabase = b\nusername = ben\n'
            '[New]\nhost = b.example:8000\n');
    if (last != null) await ProfileStore().setLast(last);
    final store = SecureSessionStore();
    await store.write(session('anna', 'a.example', 'a'));
    await store.write(session('ben', 'b.example', 'b'));
    final server = _Server()..gates.addAll(gates);
    final container = ProviderContainer(
        overrides: [rpcClientProvider.overrideWithValue(server)]);
    addTearDown(container.dispose);
    final router = GoRouter(initialLocation: '/login', routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/app', builder: (_, _) => const Text('APP')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    // not pumpAndSettle: a running check shows an endless progress
    await _frames(tester);
    return (server, container);
  }

  Future<void> choose(WidgetTester tester, String from, String to) async {
    await tester.tap(find.text(from).last);
    await _frames(tester);
    await tester.tap(find.text(to).last);
    await _frames(tester);
  }

  void expectLoginForm(_Server server, ProviderContainer container) {
    expect(find.text('APP'), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(server.checks, isEmpty);
    expect(server.auth, isNull);
    expect(container.read(authProvider).status, AuthStatus.unauthenticated);
  }

  testWidgets('start: the session of the profile used last, not the one '
      'written last', (tester) async {
    final (server, container) = await start(tester, last: 'A');
    expect(find.text('APP'), findsOneWidget);
    expect(server.checks, ['anna@http://a.example:8000/a']);
    expect(container.read(sessionProvider).login, 'anna');
  });

  testWidgets('start without a (known) last profile: the first profile, no '
      'foreign session', (tester) async {
    for (final last in [null, 'Deleted']) {
      final (server, container) = await start(tester, last: last);
      expect(find.text('No session'), findsOneWidget);
      expectLoginForm(server, container);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('start with an incomplete profile: the login form',
      (tester) async {
    final (server, container) = await start(tester, last: 'New');
    expectLoginForm(server, container);
  });

  testWidgets('switching to an incomplete profile: the login form; the '
      'stored sessions stay', (tester) async {
    final (server, container) = await start(tester, last: 'No session');
    expectLoginForm(server, container);
    await choose(tester, 'No session', 'New');
    expectLoginForm(server, container);
    expect(await SecureSessionStore().read('ben@b.example:8000/b'), isNotNull);
  });

  testWidgets('switching to a complete profile: exactly its session',
      (tester) async {
    final (server, container) = await start(tester, last: 'No session');
    await choose(tester, 'No session', 'A');
    expect(find.text('APP'), findsOneWidget);
    expect(server.checks, ['anna@http://a.example:8000/a']);
    expect(container.read(sessionProvider).database, 'a');
  });

  testWidgets('switching while the session of the former profile is still '
      'checked: only the profile chosen last counts', (tester) async {
    final gate = Completer<void>();
    final (server, container) =
        await start(tester, last: 'A', gates: {'anna': gate});
    await choose(tester, 'A', 'B');
    gate.complete();
    await _frames(tester);
    expect(find.text('APP'), findsOneWidget);
    expect(container.read(sessionProvider).login, 'ben');
    expect(container.read(sessionProvider).database, 'b');
    expect(server.baseUrl, 'http://b.example:8000/');
    expect(server.auth!.login, 'ben');
  });

  testWidgets('… and to an incomplete profile: no login at all',
      (tester) async {
    final gate = Completer<void>();
    final (server, container) =
        await start(tester, last: 'A', gates: {'anna': gate});
    await choose(tester, 'A', 'New');
    gate.complete();
    await _frames(tester);
    expect(find.text('APP'), findsNothing);
    expect(server.auth, isNull);
    expect(container.read(sessionProvider).isLoggedIn, isFalse);
    expect(container.read(authProvider).status, AuthStatus.unauthenticated);
  });
}

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
