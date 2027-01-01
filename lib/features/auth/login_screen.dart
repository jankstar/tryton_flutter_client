// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/tryton_config.dart';
import '../../core/rpc/server_address.dart';
import '../shell/about_dialog.dart'
    show PrereleaseBadge, appName, isPrerelease;
import '../../shared/dialogs/tryton_dialogs.dart' show showMessage;
import 'auth_provider.dart';
import 'login_errors.dart';
import 'profile_editor.dart';
import 'service_login.dart';
import '../../../core/session/login_service.dart';
import '../../../core/session/profiles.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/screen/tryton_url.dart';
import '../actions/url_opener.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}


class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  // the Tryton demo until the saved profile is applied; the password is
  // never prefilled (the demo's is shown as a hint)
  final _serverCtrl = TextEditingController(text: demoProfile().serverUrl);
  final _dbCtrl = TextEditingController(text: demoDatabase);
  final _userCtrl = TextEditingController(text: demoLogin);
  final _passCtrl = TextEditingController();
  final _mfaCtrl = TextEditingController();

  bool _passwordObscured = true;

  // Locale only for this screen; at the start the language used last
  // (`client.lang` like the Python client: also set by the login).
  Locale _loginLocale = const Locale('en');

  /// Connection profiles (spec 3.1, H6) and the one selected.
  final ProfileStore _profileStore = ProfileStore();
  List<ConnectionProfile> _profiles = const [];
  String? _profileName;

  /// The form was filled in for a tryton:// link without a profile: the
  /// login changes no saved profile.
  bool _fromUrl = false;

  /// The profiles are read: links can look for theirs.
  bool _profilesLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadSavedValues().then((_) {
      if (mounted) _restore(_profile);
    });
  }

  /// The profiles and the one used last; then the session of that profile is resumed.
  Future<void> _loadSavedValues() async {
    _loginLocale = configuredLocale() ?? _loginLocale;
    final profiles = await _profileStore.load();
    final last = await _profileStore.last();
    if (!mounted) return;
    _keepUrlsForLogin();
    setState(() => _profiles = profiles);
    _profilesLoaded = true;
    if (_applyPendingUrl()) return;
    final profile = ProfileStore.preselected(profiles, last);
    if (profile != null) _apply(profile);
  }

  /// The language of the login screen, kept for the next start.
  Future<void> _setLoginLocale(Locale locale) async {
    setState(() => _loginLocale = locale);
    TrytonConfig.instance.setAll({'client.lang': locale.languageCode});
  }

  /// tryton:// links that arrived without a session wait for the login
  /// (malformed ones are ignored).
  void _keepUrlsForLogin() {
    // logged in (this screen is still leaving): the AppShell opens them
    if (ref.read(authProvider).status == AuthStatus.authenticated) return;
    final urls = ref.read(incomingTrytonUrlsProvider.notifier).takeAll();
    final waiting = ref.read(urlsAfterLoginProvider.notifier);
    for (final url in urls) {
      if (TrytonUrl.parse(url) != null) waiting.add(url);
    }
  }

  /// Fills in the form for the latest tryton:// link waiting for the
  /// login (E7, Python `client.py`): its profile, else no profile but the
  /// server and database of the URL and the user of the last login. Only
  /// these are taken from the URL. False without a link.
  bool _applyPendingUrl() {
    final pending = ref.read(urlsAfterLoginProvider).lastOrNull;
    final url = pending == null ? null : TrytonUrl.parse(pending);
    if (url == null) return false;
    final login = configuredLogin();
    final profile = profileFor(url, _profiles, login: login);
    if (profile != null) {
      _apply(profile);
    } else {
      setState(() {
        _profileName = null;
        _fromUrl = true;
      });
      _fill(url.server, url.database, login ?? '');
    }
    return true;
  }

  /// [profile]'s server, database and user in the form.
  void _apply(ConnectionProfile profile) {
    setState(() {
      _profileName = profile.name;
      _fromUrl = false;
    });
    _fill(profile.serverUrl, profile.database, profile.login);
  }

  void _fill(String server, String database, String login) {
    // a database list belongs to its server: its dropdown would show a
    // database of the former one
    if (ServerAddress.parse(server)?.hostPort !=
        ServerAddress.parse(_serverCtrl.text)?.hostPort) {
      ref.read(authProvider.notifier).forgetDatabases();
    }
    _serverCtrl.text = server;
    _dbCtrl.text = database;
    _userCtrl.text = login;
    _passCtrl.text = '';
    _loadServices(server);
  }

  /// The login services of the server [serverInput] (spec T9, Python
  /// `update_services`: for the profile and when the server field is
  /// left); only on the desktop.
  void _loadServices(String serverInput) {
    if (!loginServicesSupported) return;
    Future.microtask(() {
      if (mounted) {
        ref.read(authProvider.notifier).loadServices(serverInput);
      }
    });
  }

  /// The selected profile is the Tryton demo of the series (hint with its
  /// password below the password field).
  bool get _demoSelected {
    final profile = _profile;
    return profile != null && isDemoProfile(profile);
  }

  /// The session of exactly [profile] (`login@host:port/db`, A8) is
  /// resumed; an incomplete profile has none.
  Future<void> _restore(ConnectionProfile? profile) =>
      ref.read(authProvider.notifier).tryRestore(profile?.sessionKeyOrNull);

  ConnectionProfile? get _profile =>
      _profiles.where((p) => p.name == _profileName).firstOrNull;

  /// After a login: the profile keeps the server, database and user
  /// used, and is the one preselected at the next start. After a login
  /// service the user is the one of the redirect and the profile
  /// remembers the service (Python `login.login`, `login.service`).
  Future<void> _saveValues() async {
    if (_fromUrl) return;
    final current = _profile ??
        ConnectionProfile(
            name: ProfileStore.uniqueName(_profiles, ProfileStore.defaultName));
    final session = ref.read(sessionProvider);
    final service = session.loginService;
    final profile = current.copyWith(
      serverUrl: _serverCtrl.text.trim(),
      database: _dbCtrl.text.trim(),
      login: service != null
          ? session.login ?? _userCtrl.text.trim()
          : _userCtrl.text.trim(),
      service: service ?? '',
    );
    _profiles = ProfileStore.put(_profiles, profile);
    await _profileStore.save(_profiles);
    await _profileStore.setLast(profile.name);
  }

  Future<void> _editProfiles() async {
    final certificates = TrytonConfig.instance.caCerts().length;
    final result = await showProfileEditor(context,
        profiles: _profiles, selected: _profileName);
    if (!mounted) return;
    // certificates imported (iOS/Android), also when cancelled
    if (TrytonConfig.instance.caCerts().length != certificates) {
      ref.read(authProvider.notifier).forgetServices();
      _loadServices(_serverCtrl.text);
    }
    if (result == null) return;
    await _profileStore.save(result.profiles);
    if (!mounted) return;
    setState(() => _profiles = result.profiles);
    final selected =
        result.profiles.where((p) => p.name == result.selected).firstOrNull;
    if (selected != null) {
      _apply(selected);
      // a session check still running belongs to the former profile
      if (ref.read(authProvider).status == AuthStatus.loading) {
        _restore(selected);
      }
      await _profileStore.setLast(selected.name);
    }
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    _dbCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _mfaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    // a tryton:// link arriving at the login screen: its server
    ref.listen<List<String>>(incomingTrytonUrlsProvider, (_, urls) {
      if (urls.isNotEmpty) _keepUrlsForLogin();
    });
    ref.listen<List<String>>(urlsAfterLoginProvider, (previous, urls) {
      if (!_profilesLoaded || urls.length <= (previous?.length ?? 0)) return;
      if (_applyPendingUrl()) _restore(_profile);
    });

    ref.listen(authProvider, (_, next) {
      if (next.status == AuthStatus.authenticated) {
        _saveValues();
        context.go('/app');
      }
    });

    // Localizations.override scopes the login locale to this screen only.
    // The app-wide localeProvider is not read or written here.
    return Localizations.override(
      context: context,
      locale: _loginLocale,
      delegates: const [
        AppLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalCupertinoLocalizations.delegate,
      ],
      child: Builder(
        builder: (localizedCtx) => Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _TrytonLogo(),
                      const SizedBox(height: 32),
                      _LanguageSelector(
                        current: _loginLocale,
                        onChanged: (locale) =>
                            _setLoginLocale(locale),
                      ),
                      const SizedBox(height: 12),
                      _ProfileField(
                        profiles: _profiles,
                        selected: _profileName,
                        onChanged: (profile) {
                          _apply(profile);
                          _profileStore.setLast(profile.name);
                          _restore(profile);
                        },
                        onEdit: _editProfiles,
                      ),
                      const SizedBox(height: 12),
                      _ServerField(ctrl: _serverCtrl, auth: auth),
                      const SizedBox(height: 12),
                      _DatabaseField(
                          ctrl: _dbCtrl,
                          auth: auth,
                          serverCtrl: _serverCtrl),
                      const SizedBox(height: 12),
                      if (!auth.needsMfa) ...[
                        TextFormField(
                          controller: _userCtrl,
                          decoration: InputDecoration(
                            labelText: localizedCtx.l10n.username,
                            prefixIcon: const Icon(Icons.person_outline),
                          ),
                          validator: (v) =>
                              v!.isEmpty ? localizedCtx.l10n.required : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passCtrl,
                          obscureText: _passwordObscured,
                          decoration: InputDecoration(
                            labelText: localizedCtx.l10n.password,
                            helperText: _demoSelected
                                ? localizedCtx.l10n.demoPasswordHint
                                : null,
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_passwordObscured
                                  ? Icons.visibility_off
                                  : Icons.visibility),
                              onPressed: () => setState(
                                  () => _passwordObscured = !_passwordObscured),
                            ),
                          ),
                          validator: (v) =>
                              v!.isEmpty ? localizedCtx.l10n.required : null,
                          onFieldSubmitted: (_) => _submit(auth),
                        ),
                        _ResetPasswordButton(
                            onPressed: () => _resetPassword(localizedCtx)),
                      ] else ...[
                        Text(
                          auth.pendingMfaMessage ??
                              localizedCtx.l10n.additionalInputRequired,
                          style: Theme.of(localizedCtx).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _mfaCtrl,
                          obscureText: auth.pendingMfaType == 'password',
                          decoration: InputDecoration(
                            labelText: auth.pendingMfaField ?? 'Code',
                            prefixIcon: const Icon(Icons.security),
                          ),
                          onFieldSubmitted: (_) => _submitMfa(auth),
                        ),
                        if (auth.pendingMfaType == 'password')
                          _ResetPasswordButton(
                              onPressed: () => _resetPassword(localizedCtx)),
                      ],
                      if (auth.errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _localizeError(auth.errorMessage!, localizedCtx),
                          style: TextStyle(
                              color: Theme.of(localizedCtx).colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: auth.status == AuthStatus.loading
                            ? null
                            : () => auth.needsMfa
                                ? _submitMfa(auth)
                                : _submit(auth),
                        child: auth.status == AuthStatus.loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2))
                            : Text(localizedCtx.l10n.signIn),
                      ),
                      if (loginServicesSupported && !auth.needsMfa)
                        for (final (i, service) in auth.services.indexed) ...[
                          const SizedBox(height: 12),
                          _LoginServiceButton(
                            key: ValueKey('login-service-$i'),
                            service: service,
                            baseUrl: auth.servicesBaseUrl,
                            label: localizedCtx.l10n.loginWith(service.name),
                            onPressed: auth.status == AuthStatus.loading
                                ? null
                                : () =>
                                    _loginWithService(localizedCtx, service),
                          ),
                        ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Translates structured error codes into localised messages.
  String _localizeError(String msg, BuildContext ctx) =>
      localizeLoginError(msg, ctx.l10n);

  /// „Reset forgotten password“ (Python `AskPasswordDialog`): the server
  /// sends the user an email with a temporary password.
  Future<void> _resetPassword(BuildContext ctx) async {
    final l = ctx.l10n;
    final server = _serverCtrl.text.trim();
    final db = _dbCtrl.text.trim();
    final user = _userCtrl.text.trim();
    if (server.isEmpty || db.isEmpty || user.isEmpty) {
      await showMessage(ctx, l.resetPasswordNeedsUser);
      return;
    }
    String text;
    try {
      await ref.read(authProvider.notifier).resetPassword(server, db, user,
          language: _loginLocale.languageCode);
      text = l.resetPasswordSent;
    } catch (e) {
      text = localizeLoginError(loginErrorCode(e), l);
    }
    if (ctx.mounted) await showMessage(ctx, text);
  }

  void _submit(AuthState auth) {
    if (!_formKey.currentState!.validate()) return;
    ref.read(authProvider.notifier).login(
          _serverCtrl.text.trim(),
          _dbCtrl.text.trim(),
          _userCtrl.text.trim(),
          _passCtrl.text,
          language: _loginLocale.languageCode,
        );
  }

  /// Login through [service] (spec T9): needs server and database like
  /// SAO; the session comes from the redirect in the browser.
  void _loginWithService(BuildContext ctx, LoginService service) {
    final server = _serverCtrl.text.trim();
    final db = _dbCtrl.text.trim();
    if (server.isEmpty || db.isEmpty) {
      _formKey.currentState!.validate();
      return;
    }
    ref.read(authProvider.notifier).loginWithService(
          server,
          db,
          service,
          (baseUrl) => obtainServiceSession(ctx, ref,
              baseUrl: baseUrl, database: db, service: service.url),
        );
  }

  void _submitMfa(AuthState auth) {
    ref
        .read(authProvider.notifier)
        .submitMfaResponse(auth.pendingMfaField!, _mfaCtrl.text);
  }
}

/// The link „Reset forgotten password“ below the password field.
class _ResetPasswordButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _ResetPasswordButton({required this.onPressed});

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Tooltip(
          message: context.l10n.resetPasswordTooltip,
          child: TextButton(
            key: const ValueKey('login-reset-password'),
            onPressed: onPressed,
            child: Text(context.l10n.resetPassword),
          ),
        ),
      );
}

// ─── Logo ─────────────────────────────────────────────────────────────────────

class _TrytonLogo extends StatelessWidget {
  const _TrytonLogo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(Icons.dns_outlined,
            size: 64, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 8),
        Text(
          appName,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        // a test version (tag with suffix) says so before the login
        if (isPrerelease()) ...[
          const SizedBox(height: 6),
          const PrereleaseBadge(),
        ],
      ],
    );
  }
}

// ─── Language selector ────────────────────────────────────────────────────────

class _LanguageSelector extends StatelessWidget {
  final Locale current;
  final ValueChanged<Locale> onChanged;

  const _LanguageSelector({required this.current, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: current.languageCode,
      decoration: const InputDecoration(
        labelText: 'Language / Sprache',
        prefixIcon: Icon(Icons.language),
      ),
      items: localeNames.entries
          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
          .toList(),
      onChanged: (code) {
        if (code != null) onChanged(Locale(code));
      },
    );
  }
}

// ─── Profile field ────────────────────────────────────────────────────────────

/// Profile selection (spec 3.1, H6) with „Edit profiles…“.
class _ProfileField extends StatelessWidget {
  final List<ConnectionProfile> profiles;
  final String? selected;
  final ValueChanged<ConnectionProfile> onChanged;
  final VoidCallback onEdit;

  const _ProfileField({
    required this.profiles,
    required this.selected,
    required this.onChanged,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Row(children: [
      Expanded(
        child: DropdownButtonFormField<String>(
          key: ValueKey('login-profile-$selected-${profiles.length}'),
          isExpanded: true,
          initialValue:
              profiles.any((p) => p.name == selected) ? selected : null,
          decoration: InputDecoration(
            labelText: l.profile,
            prefixIcon: const Icon(Icons.bookmarks_outlined),
          ),
          items: [
            for (final p in profiles)
              DropdownMenuItem(value: p.name, child: Text(p.name)),
          ],
          onChanged: (name) {
            final p = profiles.where((p) => p.name == name).firstOrNull;
            if (p != null) onChanged(p);
          },
        ),
      ),
      IconButton(
        key: const ValueKey('login-edit-profiles'),
        icon: const Icon(Icons.edit_note),
        tooltip: l.editProfiles,
        onPressed: onEdit,
      ),
    ]);
  }
}

// ─── Login services ───────────────────────────────────────────────────────────

/// „Sign in with `name`“ with the service's icon (spec T9); an icon that
/// does not load is replaced by a generic one.
class _LoginServiceButton extends StatelessWidget {
  final LoginService service;
  final String? baseUrl;
  final String label;
  final VoidCallback? onPressed;
  const _LoginServiceButton({
    super.key,
    required this.service,
    required this.baseUrl,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final icon = baseUrl == null ? null : service.iconUri(baseUrl!);
    const fallback = Icon(Icons.login, size: 18);
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon == null
          ? fallback
          : Image.network(
              icon.toString(),
              width: 18,
              height: 18,
              errorBuilder: (_, _, _) => fallback,
            ),
      label: Text(label),
    );
  }
}

// ─── Server field ─────────────────────────────────────────────────────────────

class _ServerField extends ConsumerWidget {
  final TextEditingController ctrl;
  final AuthState auth;
  const _ServerField({required this.ctrl, required this.auth});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refresh = IconButton(
      icon: const Icon(Icons.refresh),
      tooltip: context.l10n.loadDatabases,
      onPressed: () =>
          ref.read(authProvider.notifier).loadDatabases(ctrl.text.trim()),
    );
    final field = TextFormField(
      controller: ctrl,
      decoration: InputDecoration(
        labelText: context.l10n.serverUrl,
        hintText: demoServer,
        prefixIcon: const Icon(Icons.dns_outlined),
        // the server reached for this address: HTTPS or plain HTTP
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: ctrl,
          builder: (context, value, _) {
            final reached = auth.serverUrl;
            final same = reached != null &&
                ServerAddress.parse(value.text)?.hostPort ==
                    ServerAddress.parse(reached)?.hostPort;
            if (!same) return refresh;
            final secure = reached.startsWith('https://');
            final cs = Theme.of(context).colorScheme;
            return Row(mainAxisSize: MainAxisSize.min, children: [
              Tooltip(
                message: secure
                    ? context.l10n.connectionSecure
                    : context.l10n.connectionInsecure,
                child: Icon(
                  secure ? Icons.lock_outline : Icons.lock_open_outlined,
                  key: ValueKey(secure ? 'server-https' : 'server-http'),
                  size: 18,
                  color: secure ? cs.primary : cs.error,
                ),
              ),
              refresh,
            ]);
          },
        ),
      ),
      validator: (v) => v!.isEmpty ? context.l10n.required : null,
    );
    // leaving the field asks the server for its login services (T9)
    return Focus(
      onFocusChange: (focused) {
        if (!focused && loginServicesSupported) {
          ref.read(authProvider.notifier).loadServices(ctrl.text);
        }
      },
      child: field,
    );
  }
}

// ─── Database field ───────────────────────────────────────────────────────────

class _DatabaseField extends ConsumerWidget {
  final TextEditingController ctrl;
  final TextEditingController serverCtrl;
  final AuthState auth;
  const _DatabaseField(
      {required this.ctrl, required this.auth, required this.serverCtrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (auth.databases.isEmpty) {
      return TextFormField(
        controller: ctrl,
        decoration: InputDecoration(
          labelText: context.l10n.database,
          prefixIcon: const Icon(Icons.storage_outlined),
        ),
        validator: (v) => v!.isEmpty ? context.l10n.required : null,
      );
    }
    if (ctrl.text.isEmpty && auth.databases.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ctrl.text.isEmpty) ctrl.text = auth.databases.first;
      });
    }
    final currentDb = auth.databases.contains(ctrl.text)
        ? ctrl.text
        : auth.databases.first;
    return DropdownButtonFormField<String>(
      initialValue: currentDb,
      decoration: InputDecoration(
        labelText: context.l10n.database,
        prefixIcon: const Icon(Icons.storage_outlined),
      ),
      items: auth.databases
          .map((db) => DropdownMenuItem(value: db, child: Text(db)))
          .toList(),
      onChanged: (v) => ctrl.text = v ?? ctrl.text,
    );
  }
}
