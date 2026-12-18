import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/l10n/locale_provider.dart';
import 'core/rpc/reauth_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/theme/tryton_sizes.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/session_bootstrap.dart';
import 'features/notifications/notifications.dart' show rootMessengerKey;
import 'shared/widgets/rpc_wait_overlay.dart';
import 'features/model/metadata_service.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/relogin_dialog.dart';
import 'features/auth/service_login.dart';
import 'features/shell/about_dialog.dart';
import 'features/shell/app_shell.dart';
import 'l10n/app_localizations.dart';
import 'features/actions/deep_links.dart';
import 'features/actions/url_opener.dart';

/// Navigator of the router: dialogs of the app root (re-login) open on
/// it – the context of [TrytonFlutterClientApp] is above the router and
/// has no Navigator.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Calls of the native app menu (macOS: "About …").
const appMenuChannel = MethodChannel('tryton/app_menu');

final _router = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/login',
  routes: [
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(path: '/app',   builder: (context, state) => const AppShell()),
  ],
);



class TrytonFlutterClientApp extends ConsumerStatefulWidget {
  const TrytonFlutterClientApp({super.key});

  @override
  ConsumerState<TrytonFlutterClientApp> createState() => _TrytonFlutterClientAppState();
}

class _TrytonFlutterClientAppState extends ConsumerState<TrytonFlutterClientApp> {
  StreamSubscription<Completer<void>>? _reAuthSub;

  /// tryton:// links of the operating system (E7): kept as pending URL,
  /// opened by the AppShell (after the login when needed).
  final _deepLinks = DeepLinks();

  @override
  void initState() {
    super.initState();
    _deepLinks.start(
        (url) => ref.read(pendingTrytonUrlProvider.notifier).state = url);
    // HTTP 401 (session expired, or `fresh_session` methods like
    // set_preferences after the session timeout): ask for the password
    // on the router's navigator; without one the request fails at once
    // instead of waiting forever.
    // macOS app menu "About …" (MainMenu.xib → AppDelegate.showAboutPanel)
    appMenuChannel.setMethodCallHandler((call) async {
      final navigatorContext = rootNavigatorKey.currentContext;
      if (call.method == 'about' &&
          navigatorContext != null &&
          navigatorContext.mounted) {
        await showAboutTryton(navigatorContext);
      }
    });
    _reAuthSub = ReAuthService.reAuthRequests.listen((completer) {
      final navigatorContext = rootNavigatorKey.currentContext;
      if (navigatorContext == null || !navigatorContext.mounted) {
        ReAuthService.fail();
        return;
      }
      // a session of a login service is renewed through that service
      // (spec T9, Python `get_credentials(rpc._USER)`), not with a password
      if (ref.read(sessionProvider).loginService != null &&
          loginServicesSupported) {
        renewServiceSession(navigatorContext, ref).then(
            (ok) => ok ? ReAuthService.complete() : ReAuthService.fail(),
            onError: (Object _) => ReAuthService.fail());
        return;
      }
      showReLoginDialog(navigatorContext).catchError((Object _) {
        ReAuthService.fail();
      });
    });
  }

  /// Start sequence after login (spec 3.2): see [SessionBootstrap].
  Future<void> _startSession() async {
    // The metadata service is attached to the ModelService on first read.
    ref.read(metadataServiceProvider);
    try {
      await ref.read(sessionBootstrapProvider).run();
    } catch (_) {
      // The app stays usable; menu/user chip show their error state.
    }
  }

  @override
  void dispose() {
    _reAuthSub?.cancel();
    _deepLinks.dispose();
    appMenuChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final currentTheme = ref.watch(themeProvider);

    // When login completes, load the server language and persist it.
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.status == AuthStatus.authenticated && prev?.status != AuthStatus.authenticated) {
        _startSession();
      } else if (next.status == AuthStatus.unauthenticated &&
          prev?.status == AuthStatus.authenticated) {
        // Logout: preferences (menu, user chip) and metadata are cleared.
        ref.read(sessionBootstrapProvider).clear();
      }
    });

    return MaterialApp.router(
      title: appName,
      // in-app messages of the bus (notifications, spec 14.1)
      scaffoldMessengerKey: rootMessengerKey,
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalCupertinoLocalizations.delegate,
        // flutter_quill (richtext widget)
        FlutterQuillLocalizations.delegate,
      ],
      // the size of the controls (forms, lists, toolbars) as TrytonSizes
      theme: withTrytonSizes(
          currentTheme.buildThemeData(), ref.watch(controlsScaleProvider)),
      themeMode: ThemeMode.light,
      routerConfig: _router,
      // Writing direction of the user's language; the wait indicator of
      // long server calls above tabs and dialogs (spec T1).
      builder: (context, child) => Directionality(
        textDirection: ref.watch(textDirectionProvider),
        child: RpcWaitOverlay(
          monitor: ref.watch(rpcClientProvider).activity,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
