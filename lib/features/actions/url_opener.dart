// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/tryton_config.dart';
import '../../core/l10n/locale_provider.dart';
import '../../core/screen/screen.dart';
import '../../core/screen/tryton_url.dart';
import '../../core/session/profiles.dart';
import '../../shared/dialogs/tryton_dialogs.dart';
import '../auth/auth_provider.dart';
import '../model/model_service.dart';
import '../shell/tab_manager.dart';
import '../tabs/user_chip.dart';
import '../../core/rpc/server_address.dart';
import 'action_service.dart';

/// `tryton://` URLs waiting to be opened, in the order they arrived.
class TrytonUrlQueue extends StateNotifier<List<String>> {
  TrytonUrlQueue() : super(const []);

  void add(String url) => state = [...state, url];

  List<String> takeAll() {
    final urls = state;
    if (urls.isNotEmpty) state = const [];
    return urls;
  }
}

/// Links of the operating system just arrived (spec 12.7): opened by the
/// AppShell, without a session moved to [urlsAfterLoginProvider] by the
/// login screen.
final incomingTrytonUrlsProvider =
    StateNotifierProvider<TrytonUrlQueue, List<String>>(
        (ref) => TrytonUrlQueue());

/// URLs to open after the next login. Apart from the incoming ones: the
/// shell still listens to those while the profile is switched for a URL
/// and would ask for the same URL again (T11 R2).
final urlsAfterLoginProvider =
    StateNotifierProvider<TrytonUrlQueue, List<String>>(
        (ref) => TrytonUrlQueue());

/// [url] points to the server [address] (`host[:port]` with or without
/// scheme) and [database]. Hosts compare without case. A URL without port
/// means 8000 like in the Python client, or the default port of HTTPS or
/// HTTP (URLs copied by former versions leave that one out).
bool _pointsTo(TrytonUrl url, String address, String? database) {
  final target = ServerAddress.parse(url.server);
  final server = ServerAddress.parse(address);
  return target != null &&
      server != null &&
      url.database == database &&
      target.host.toLowerCase() == server.host.toLowerCase() &&
      (url.port == null
          ? const {defaultServerPort, 443, 80}.contains(server.port)
          : url.port == server.port);
}

/// The URL belongs to the session open now: same server and database.
bool urlMatchesSession(TrytonUrl url, String baseUrl, String? database) =>
    _pointsTo(url, baseUrl, database);

/// [text] can be opened in the session open now (true also for a malformed
/// URL, which is ignored); false: the profile has to be switched.
bool opensInSession(WidgetRef ref, String text) {
  final url = TrytonUrl.parse(text);
  final session = ref.read(sessionProvider);
  return url == null ||
      urlMatchesSession(url, session.rpcClient.baseUrl, session.database);
}

/// The profile serving [url] (server and database); of several the one of
/// the user [login] (`login.login`), else the first. For a URL without
/// port a server on 8000 comes before one on 443/80.
ConnectionProfile? profileFor(TrytonUrl url, List<ConnectionProfile> profiles,
    {String? login}) {
  var matches = [
    for (final p in profiles)
      if (_pointsTo(url, p.serverUrl, p.database)) p
  ];
  if (url.port == null) {
    final usual = [
      for (final p in matches)
        if (ServerAddress.parse(p.serverUrl)?.port == defaultServerPort) p
    ];
    if (usual.isNotEmpty) matches = usual;
  }
  return matches.where((p) => p.login == login).firstOrNull ??
      matches.firstOrNull;
}

/// The user of the last login (`login.login` in `tryton.conf`, shared with
/// the Python client); null when there is none.
String? configuredLogin() {
  final login = TrytonConfig.instance.get('login.login') ?? '';
  return login.isEmpty ? null : login;
}

/// Opens a `tryton://` URL (spec 12.7, Python `Main._open_url`): `model`
/// as a tab (with an id the form first), `wizard`, `report`, `url`.
/// Malformed URLs and parameters are ignored silently. A URL of another
/// database or server proposes the matching profile, or without one the
/// login there: logout, the login screen filled in for the URL, the URL
/// opened once after the login; dropped when the user cancels or a tab
/// stays open. (The Python client starts per URL and
/// connects to its server, `client.py`; one app instance has to switch.)
/// Returns whether the URL was a tryton URL.
Future<bool> openTrytonUrl(BuildContext context, WidgetRef ref, String text,
    {ProfileStore? profileStore}) async {
  final url = TrytonUrl.parse(text);
  if (url == null) return false;
  final session = ref.read(sessionProvider);
  if (!urlMatchesSession(url, session.rpcClient.baseUrl, session.database)) {
    final store = profileStore ?? ProfileStore();
    final profile = profileFor(url, await store.load(), login: configuredLogin());
    if (!context.mounted) return true;
    final l = context.l10n;
    final question = profile == null
        ? l.urlNoProfile(url.target)
        : l.urlOtherProfile(url.target, profile.name);
    if (!await showSur(context, question)) return true;
    if (!context.mounted) return true;
    final afterLogin = ref.read(urlsAfterLoginProvider.notifier);
    if (await signOut(context, ref)) {
      afterLogin.add(text.trim());
      if (profile != null) await store.setLast(profile.name);
    }
    return true;
  }
  try {
    switch (url.type) {
      case 'model':
        final attributes = url.modelAttributes();
        if (attributes == null) return true;
        var title = url.name;
        if (title.isEmpty) {
          title = await ref
                  .read(modelServiceProvider)
                  .metadata
                  ?.name(attributes.model) ??
              attributes.model;
        }
        ref.read(tabsProvider.notifier).openTab(title: title, attributes: attributes);
      case 'wizard':
        if (url.path.isEmpty || !context.mounted) return true;
        final name = url.name;
        await ref.read(actionServiceProvider).execAction({
          'type': 'ir.action.wizard',
          'wiz_name': url.path,
          'name': name.isEmpty ? url.path : name,
          'window': url.value('window', false) == true,
        },
            data: Map<String, dynamic>.from(url.value('data', const {}) as Map),
            context: Map<String, dynamic>.from(url.value('context', const {}) as Map),
            ui: DialogActionUi(context));
      case 'report':
        if (url.path.isEmpty || !context.mounted) return true;
        await ref.read(actionServiceProvider).execAction({
          'type': 'ir.action.report',
          'report_name': url.path,
          'name': url.path,
          'direct_print': url.value('direct_print', false) == true,
        },
            data: Map<String, dynamic>.from(url.value('data', const {}) as Map),
            context: Map<String, dynamic>.from(url.value('context', const {}) as Map),
            ui: DialogActionUi(context));
      case 'url':
        final target = url.value('url', false);
        if (target is String && target.isNotEmpty) {
          final uri = Uri.tryParse(target);
          if (uri != null) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        }
    }
  } catch (_) {
    // malformed parameters or a failing action: ignored (Python
    // „Prevent crashing the client“)
  }
  return true;
}

/// „Copy URL“ (spec 10.3, Python `Form.url_copy`): the `tryton://` URL of
/// [screen] (8.9) with the tab name [name] in the clipboard.
Future<void> copyScreenUrl(BuildContext context, WidgetRef ref,
    TrytonScreen screen, String name) async {
  final session = ref.read(sessionProvider);
  final url = screenUrl(screen,
      baseUrl: session.rpcClient.baseUrl,
      database: session.database ?? '',
      name: name);
  await Clipboard.setData(ClipboardData(text: url));
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(context.l10n.urlCopied)));
}
