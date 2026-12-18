import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/app.dart';
import 'package:tryton_flutter_client/core/rpc/reauth_service.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';
import 'package:tryton_flutter_client/core/session/login_service.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/auth/relogin_dialog.dart';
import 'package:tryton_flutter_client/features/auth/service_login.dart';

/// Login services in the login screen and the renewal of a service
/// session on HTTP 401 (spec T9).
void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    // the deep link plugin: its missing implementation surfaces once real
    // I/O runs (runAsync)
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'com.llfbandit.app_links/messages',
      'com.llfbandit.app_links/events',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(MethodChannel(name), null),
      );
    }
  });

  const keycloak = LoginService(
    name: 'Keycloak',
    url: '/r/authentication/saml/keycloak/login',
  );

  Widget app({List<Override> overrides = const []}) => ProviderScope(
    overrides: [
      loginServicesFetcherProvider.overrideWithValue(
        (input) async =>
            (baseUrl: 'http://localhost:8000/', services: [keycloak]),
      ),
      ...overrides,
    ],
    child: const TrytonFlutterClientApp(),
  );

  testWidgets(
    'desktop and iOS: a button per service',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Sign in with Keycloak'), findsOneWidget);
      expect(find.byKey(const ValueKey('login-service-0')), findsOneWidget);
    },
    variant: TargetPlatformVariant({
      ...TargetPlatformVariant.desktop().values,
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('other platforms: no service buttons', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Keycloak'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.fuchsia));

  testWidgets('no services: no buttons', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          loginServicesFetcherProvider.overrideWithValue(
            (input) async => (baseUrl: input, services: const <LoginService>[]),
          ),
        ],
        child: const TrytonFlutterClientApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('login-service-0')), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  /// Runs real I/O (the local receiver) until [done] or 30 s.
  Future<void> waitUntil(
    WidgetTester tester,
    bool Function() done,
    String what,
  ) async {
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('Timeout: $what');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The browser of the test: the redirect of the service to the local
  /// receiver (a raw socket – the HTTP client of widget tests is fake).
  Future<bool> Function(Uri) browser(
    Map<String, String> Function(Uri next) params,
    List<Uri> opened,
  ) {
    return (url) async {
      opened.add(url);
      final next = Uri.parse(url.queryParameters['next']!);
      unawaited(() async {
        final socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          next.port,
        );
        final query = Uri(
          queryParameters: {...next.queryParameters, ...params(next)},
        ).query;
        socket.write(
          'GET /?$query HTTP/1.1\r\n'
          'Host: localhost:${next.port}\r\nConnection: close\r\n\r\n',
        );
        await socket.flush();
        await utf8.decoder.bind(socket).join();
        socket.destroy();
      }());
      return true;
    };
  }

  Future<ProviderContainer> serviceSession(
    WidgetTester tester,
    List<Override> overrides,
  ) async {
    await tester.pumpWidget(
      app(
        overrides: [
          loginServicePortProvider.overrideWithValue(() async => 0),
          ...overrides,
        ],
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TrytonFlutterClientApp)),
    );
    final session = container.read(sessionProvider)
      ..database = 'tryton'
      ..login = 'jan'
      ..userId = 7
      ..loginService = keycloak.url;
    session.rpcClient.auth = const SessionAuth('jan', 7, 'old-token');
    return container;
  }

  testWidgets(
    '401 of a service session: renewed through the service',
    (tester) async {
      final opened = <Uri>[];
      var closed = 0;
      final container = await serviceSession(tester, [
        browserCloserProvider.overrideWithValue(() async => closed++),
        browserOpenerProvider.overrideWithValue(
          browser(
            (next) => {
              'database': 'tryton',
              'login': 'jan',
              'user_id': '7',
              'session': 'new-token',
            },
            opened,
          ),
        ),
      ]);

      Object? error;
      var done = false;
      ReAuthService.requestReAuth().then(
        (_) {
          done = true;
        },
        onError: (Object e) {
          error = e;
          done = true;
        },
      );
      await waitUntil(tester, () => done, 'renewal');
      await tester.pumpAndSettle();

      expect(error, isNull);
      expect(
        find.byType(ReLoginDialog),
        findsNothing,
        reason: 'no password dialog for a service session',
      );
      expect(find.byKey(const ValueKey('login-service-wait')), findsNothing);
      final url = opened.single;
      expect(url.path, '/tryton${keycloak.url}');
      expect(url.queryParameters['renew'], '7');
      expect(
        Uri.parse(url.queryParameters['next']!).queryParameters['renew'],
        '7',
      );
      final rpc = container.read(rpcClientProvider);
      expect(rpc.auth!.token, 'new-token');
      expect(container.read(sessionProvider).loginService, keycloak.url);
      expect(closed, 1, reason: 'the login page is closed (iOS: in the app)');
    },
    variant: TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('401 of a service session: another user is refused', (
    tester,
  ) async {
    final container = await serviceSession(tester, [
      browserOpenerProvider.overrideWithValue(
        browser(
          (next) => {
            'database': 'tryton',
            'login': 'eve',
            'user_id': '8',
            'session': 'eve-token',
          },
          [],
        ),
      ),
    ]);

    Object? error;
    var done = false;
    ReAuthService.requestReAuth().then(
      (_) {
        done = true;
      },
      onError: (Object e) {
        error = e;
        done = true;
      },
    );
    await waitUntil(
      tester,
      () => find.text('OK').evaluate().isNotEmpty,
      'error message',
    );
    expect(find.text('Could not get a session.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await waitUntil(tester, () => done, 'renewal failed');
    expect(error, isNotNull, reason: 'the request fails');
    expect(container.read(rpcClientProvider).auth!.token, 'old-token');
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    '401 of a service session: Cancel in the wait dialog',
    (tester) async {
      var closed = 0;
      await serviceSession(tester, [
        browserOpenerProvider.overrideWithValue((_) async => true),
        browserCloserProvider.overrideWithValue(() async => closed++),
      ]);
      Object? error;
      var done = false;
      ReAuthService.requestReAuth().then(
        (_) {
          done = true;
        },
        onError: (Object e) {
          error = e;
          done = true;
        },
      );
      await waitUntil(
        tester,
        () => find
            .byKey(const ValueKey('login-service-wait'))
            .evaluate()
            .isNotEmpty,
        'wait dialog',
      );
      await tester.tap(find.byKey(const ValueKey('login-service-cancel')));
      await waitUntil(tester, () => done, 'cancelled');
      await tester.pumpAndSettle();
      expect(error, isNotNull);
      expect(find.byKey(const ValueKey('login-service-wait')), findsNothing);
      expect(closed, 1, reason: 'the login page closes on Cancel too');
    },
    variant: TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );
}
