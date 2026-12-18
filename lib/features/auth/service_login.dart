import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/locale_provider.dart';
import '../../core/session/login_service.dart';
import '../../shared/dialogs/tryton_dialogs.dart' show showMessage;
import '../notifications/notifications.dart' show busServiceProvider;
import 'auth_provider.dart';
import 'login_errors.dart';

// Login through an external login service (spec T9, Python
// `common.get_credentials`): the service opens in a browser, a local
// receiver takes the redirect, a dialog waits with Cancel. Desktop: the
// system browser. iOS/iPadOS: Safari inside the app (SFSafariViewController)
// – the app stays in the foreground, so its receiver on localhost keeps
// running (Safari as its own app would suspend it); the view is closed
// after the redirect. Android: a Custom Tab over the app – Android keeps
// the app and its receiver running; the app cannot close the tab, the
// user returns with its close button or Back (already logged in). The
// web has no service login yet.

/// Login services are offered on macOS, Windows, Linux, iOS/iPadOS and
/// Android.
bool get loginServicesSupported =>
    !kIsWeb &&
    const {
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.iOS,
      TargetPlatform.android,
    }.contains(defaultTargetPlatform);

/// The service opens inside the app (iOS: SFSafariViewController,
/// Android: Custom Tab), not in the system browser.
bool get _inAppBrowser =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;

/// Opens a URL in the browser (desktop: the system browser, iOS and
/// Android: inside the app); replaced in tests.
final browserOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (ref) => (uri) => launchUrl(uri,
      mode: _inAppBrowser
          ? LaunchMode.inAppBrowserView
          : LaunchMode.externalApplication),
);

/// Closes the browser inside the app after the login (iOS; nothing on
/// the desktop – the page of the redirect closes itself – and on Android,
/// where a Custom Tab cannot be closed by the app); replaced in tests.
final browserCloserProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await closeInAppWebView();
    }
  },
);

/// The time to wait for the redirect; replaced in tests.
final loginServiceTimeoutProvider = Provider<Duration>(
  (ref) => LoginServiceReceiver.defaultTimeout,
);

/// The port of the redirect (`tryton_login_service_port`); replaced in
/// tests.
final loginServicePortProvider = Provider<Future<int> Function()>(
  (ref) => loadLoginServicePort,
);

/// Runs the service [service] of [database] at [baseUrl]: starts the
/// local receiver, opens the browser and shows the wait dialog on
/// [context]. Returns the checked session, null when the user cancelled;
/// other failures throw [LoginServiceException]. [renewUserId] makes it
/// a renewal of that user's session.
Future<ServiceSession?> obtainServiceSession(
  BuildContext context,
  WidgetRef ref, {
  required String baseUrl,
  required String database,
  required String service,
  int? renewUserId,
}) async {
  final port = await ref.read(loginServicePortProvider)();
  final receiver = await LoginServiceReceiver.start(
    port: port,
    expectedDatabase: database,
    expectedUserId: renewUserId,
    timeout: ref.read(loginServiceTimeoutProvider),
  );
  final url = serviceLoginUrl(
    baseUrl: baseUrl,
    database: database,
    service: service,
    port: receiver.port,
    renewUserId: renewUserId,
  );
  bool opened;
  try {
    opened = await ref.read(browserOpenerProvider)(url);
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    receiver.cancel();
    throw const LoginServiceException(LoginServiceFailure.browserFailed);
  }
  if (!context.mounted) {
    receiver.cancel();
    return null;
  }
  final navigator = Navigator.of(context, rootNavigator: true);
  var dialogOpen = true;
  final dialog = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _LoginServiceWaitDialog(onCancel: receiver.cancel),
  ).whenComplete(() => dialogOpen = false);
  try {
    return await receiver.result;
  } on LoginServiceException catch (e) {
    if (e.failure == LoginServiceFailure.cancelled) return null;
    rethrow;
  } finally {
    // also after a cancel or timeout: the login page must not stay open
    try {
      await ref.read(browserCloserProvider)();
    } catch (_) {}
    if (dialogOpen) navigator.pop();
    await dialog;
  }
}

/// Renews the expired session through its login service (HTTP 401,
/// Python `get_credentials(rpc._USER)`, SAO `Session.renew`): `renew` =
/// the session's user; the redirect must give the same user and
/// database. Returns true when the session was renewed; errors are
/// shown.
Future<bool> renewServiceSession(BuildContext context, WidgetRef ref) async {
  final session = ref.read(sessionProvider);
  final service = session.loginService;
  final database = session.database;
  final userId = session.userId;
  if (service == null || database == null || userId == null) return false;
  try {
    final renewed = await obtainServiceSession(
      context,
      ref,
      baseUrl: ref.read(rpcClientProvider).baseUrl,
      database: database,
      service: service,
      renewUserId: userId,
    );
    if (renewed == null) return false;
    await session.applyServiceSession(renewed, service: service);
    // the bus (notifications, chat) polls with the new token
    final auth = ref.read(rpcClientProvider).auth;
    if (auth != null) ref.read(busServiceProvider).updateAuth(auth);
    return true;
  } catch (e) {
    if (context.mounted) {
      await showMessage(
        context,
        localizeLoginError(loginErrorCode(e), context.l10n),
      );
    }
    return false;
  }
}

/// „Waiting for the login in the browser…“ with Cancel.
class _LoginServiceWaitDialog extends StatelessWidget {
  final VoidCallback onCancel;
  const _LoginServiceWaitDialog({required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      key: const ValueKey('login-service-wait'),
      content: Row(
        children: [
          const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 16),
          Flexible(child: Text(l.loginServiceWaiting)),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('login-service-cancel'),
          onPressed: onCancel,
          child: Text(l.cancel),
        ),
      ],
    );
  }
}
