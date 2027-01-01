# Tryton Flutter Client

A native cross-platform client for the [Tryton ERP system](https://www.tryton.org/), written in Flutter. It talks to a Tryton server (**trytond 8.2**) with the same protocol as the official clients and ports their client logic to Dart. The **Tryton desktop client 8.2 (Python/GTK)** is the primary reference for behaviour and features; the **SAO web client** is used as a supplementary reference for asynchronous flows and the mobile/responsive layout.

> **Status:** feature-complete against the internal specification; manual acceptance testing on macOS, iOS and Android is in progress. Not yet released.
>
> **Supported Tryton version:** this branch (`main`) supports only **Tryton 8.2** (trytond 8.2.x). For **Tryton 8.0** use the branch [`8.0`](https://github.com/jankstar/tryton_flutter_client/tree/8.0) and its `v8.0.N` releases. Servers of other series are refused at login – see [Tryton compatibility](#tryton-compatibility).

## Features

**Connection & session**
- Server URL, database list (`common.db.list`), version check
- Multi-step login (password, MFA/other `LoginException` steps), device cookie as brute-force protection
- Single sign-on through the server's login services on the desktop, iPad/iPhone and Android (see [Single sign-on](#single-sign-on-login-services))
- Session token (`Authorization: Session …`) stored in the OS keychain/keystore (`flutter_secure_storage`) – reconnect after restart without logging in; the password is never stored
- Automatic re-login on 401 with transparent retry; logout invalidates the session on the server
- Connection profiles (server, database, user)
- User preferences dialog; language, company and employee switching with context reload

**Main window**
- Menu tree from the server (module icons via `ir.ui.icon`), menu search / global search, favourites
- Tabs on desktop, navigation stack on mobile; warning on unsaved changes
- Record menu (title dropdown) with all toolbar functions and keyboard shortcuts as in the Python client
- Update notice (desktop, Android): a newer release of the same series on GitHub is announced in a bar with a download link, at most once a day after the login; nothing is installed automatically (settings under *Appearance… → Updates*)
- About dialog with licenses (version, server, credits, GPL-3.0, COPYRIGHT, third-party licenses); Help menu with documentation and keyboard shortcuts

**Data layer** (port of the Python client `model/*`)
- Model / Group / Record / Field with lazy loading, `on_change` / `on_change_with`, validation, `_timestamp` concurrency check (conflict dialog), x2many write commands
- PYSON evaluator/encoder, domain inversion, domain parser (Tryton search syntax)
- Client-side metadata and RPC caches (`X-Tryton-Cache`)

**Views**
- Form: XML grid layout (`col`, `colspan`, `expand`, groups, notebooks, expanders, paned), floating labels, `states`, buttons, links with counters, images, translation dialog
- All field widgets: char, text, integer, float, numeric, date, datetime, time, timedelta, boolean, selection, multiselection, many2one, reference, one2many, many2many, binary/image/document preview, rich text, URL/e-mail/phone, progress bar, colour, password
- One2many/many2many: embedded list = full tree view, toolbar as in the Python client, popup forms, `add_remove`, `size`, `sequence`, `product`, `pre_validate`; „Enlarge“ shows the list in a large dialog (an extension, handy on tablets)
- Tree/list: paging, sorting, tree expand/collapse, editable rows, sums, column widths and optional columns, context menu, copy/paste, drag & drop on `sequence`, `visual`
- list-form (mobile cards), graph (bar/line/pie with `graph_open`), calendar (month/week/day, drag & drop), board

**Actions, wizards, reports**
- `act_window`, wizards, reports (open, share, print), URLs, keywords (`tree_open`, `form_relate`, `graph_open`), client actions
- Deep links `tryton://…` (macOS, iOS, Android)

**Additional windows**
- Attachments (incl. preview side panel), notes, logs, revisions
- CSV export (predefined exports, export URL) and CSV import
- E-mail with templates, reports and attachments
- Code scanner (`scan_code`): camera on mobile/macOS, keyboard/hand scanner input on desktop

**Notifications**
- Bus long polling (`client:` / `notification:` channels), notifications with badge, chat on records

**Internationalisation**
- 11 UI languages: English, German, French, Spanish, Portuguese, Polish, Danish, Dutch, Swedish, Finnish, Russian
- Server translations via the language in the context; date, number and duration formats from the user's language

## Platforms

| Platform | Status | App of the series 8.2 |
|---|---|---|
| macOS (≥ 12) | primary development platform | „Tryton Flutter Client 8.2“, bundle ID `de.jankstar.tryton-flutter-client-82` |
| iOS (≥ 15) | supported, acceptance tests in progress | bundle ID `de.jankstar.tryton-flutter-client-82` |
| Android | supported, acceptance tests in progress | application ID `de.jankstar.tryton_flutter_client_82` |
| Windows | builds available (installer), not tested | own installer ID, folder and Start menu entry „Tryton Flutter Client 8.2“ |
| Linux | builds available (tarball, AppImage), not tested | executable `tryton_flutter_client_82`, application ID `de.jankstar.tryton-flutter-client-82` |
| Web | configured, not tested | – |

The apps of the series 8.0 and 8.2 have their own name and app ID and can be installed side by side; profiles, saved logins and settings are kept apart.

## Getting started

Prerequisites: Flutter ≥ 3.50 (it brings Dart ≥ 3.14, required by `pubspec.yaml` and `pubspec.lock`), a Tryton 8.2 server.

```bash
flutter pub get
flutter gen-l10n          # after changing lib/l10n/app_*.arb
flutter run -d macos      # or: -d ios, -d android
```

On first start a profile for the public Tryton demo server of the series is preselected (`demo8.2.tryton.org`, user and password `demo`); for your own server add a profile with its URL (e.g. `http://localhost:8000`), choose the database and log in.

Build:

```bash
flutter build macos
flutter build ios
flutter build apk
```

### Flutter version and `material_ui`

The client is built and released with Flutter 3.50.1 (`FLUTTER_VERSION` in `.github/workflows/release.yml`).

Since Flutter 3.47, `package:flutter/material.dart` and the Material/Cupertino localization delegates of `flutter_localizations` are deprecated in favour of the separate packages [`material_ui`](https://pub.dev/packages/material_ui) and [`cupertino_ui`](https://pub.dev/packages/cupertino_ui). These packages are copies of the libraries with their own classes (`ThemeData`, `MaterialApp`, `MaterialLocalizations`, …), so an app and the packages it uses have to switch together. `flutter_quill` (rich text fields) does not support `material_ui` yet, and the `go_router` and `flutter_riverpod` versions in use do not either.

Until `flutter_quill` supports it, the client therefore keeps using `package:flutter/material.dart`:

- every Material import, and every use of the deprecated delegates, carries `// ignore: deprecated_member_use` on the line above, so other deprecations are still reported;
- the generated localization files get `// ignore_for_file: deprecated_member_use` through the `header` option in `l10n.yaml`.

New files that import `package:flutter/material.dart` need the same comment above the import. The migration (upgrade `go_router` to ≥ 18 and `flutter_riverpod` to 3, add `material_ui`/`cupertino_ui`, replace the imports) is planned for when `flutter_quill` supports `material_ui`.

## Tests

```bash
flutter analyze
flutter test                                   # unit and widget tests

# integration tests against a test server
# (http://localhost:8000, database "tryton", user "admin")
TRYTON_PASSWORD=… flutter test --run-skipped -t integration
```

Integration tests only read data, or create records with the prefix `CLAUDE-TEST` and delete them again.

## Architecture

Riverpod for state, Dio for HTTP, GoRouter for top-level routes.

```
lib/
├── core/
│   ├── domain/         # domain parser, domain inversion, date text
│   ├── icons/          # Tryton icons (bundled tryton-* and ir.ui.icon)
│   ├── l10n/           # locale provider
│   ├── model/          # Model, Group, Record, Field (data layer)
│   ├── pyson/          # PYSON evaluator, encoder, environment
│   ├── rpc/            # RPC client, cache, errors, re-login, bus
│   ├── screen/         # Screen, graph and calendar logic, Tryton URLs
│   ├── serialization/  # Tryton JSON types (datetime, Decimal, bytes, …)
│   ├── session/        # session, secure session store, profiles
│   ├── theme/          # themes (AppTheme, incl. „Blue Ocean“ in the style of SAO) and TrytonColors
│   ├── wizard/         # wizard runtime
│   └── xml/            # view XML parsing
├── features/
│   ├── actions/        # action service, deep links, URL opener
│   ├── auth/           # login, re-login, preferences, start sequence
│   ├── model/          # model services, metadata, concurrency
│   ├── notifications/  # notifications
│   ├── shell/          # app shell, tabs
│   ├── tabs/           # menu sidebar, user chip
│   └── views/          # form, tree, list-form, graph, calendar, board,
│                       # widgets, dialogs (search, CSV, e-mail, scanner, …)
├── l10n/               # ARB files (11 languages)
└── shared/             # dialogs, error handling, utils, widgets
```

## Protocol

JSON-RPC in Tryton's 1.0 style – the body contains exactly `id`, `method` and `params` (no `jsonrpc` field); the context is always the last parameter:

```
POST /{database}/rpc/
Authorization: Session base64(login:user_id:token)

{"id": 1, "method": "model.party.party.search_read", "params": [[], 0, 10, null, ["name"], {…context}]}
```

Like the Python client, answers are accepted gzip-compressed (`Accept-Encoding: gzip`) and request bodies above 1400 bytes are sent gzip-compressed once logged in (`Content-Encoding: gzip`; not for login, version and database list, not in the web build).

Tryton types are encoded with `__class__` (`datetime` in UTC, `date`, `time`, `timedelta`, `Decimal`, `bytes`). Handled errors: `UserError`, `UserWarning`, `ConcurrencyException`, `LoginException`, 401 (re-login), 503 (retry).

### Long server calls

Like the Tryton desktop client, RPC calls have a short connect timeout (10 s) but **no read timeout**: activating many modules or a large report can take minutes. After 3 s a wait indicator blocks the input and shows the elapsed time; „Stop waiting“ only stops waiting in the client – the server keeps working and the result is unknown. Calls are never sent again automatically after a timeout or a broken connection (only HTTP 503 is retried, honouring `Retry-After`).

**Reverse proxy:** a proxy in front of trytond needs a read timeout long enough for these calls, otherwise it answers with *504 Gateway Timeout* while the server is still working, e.g.

```nginx
location / {
    proxy_pass http://127.0.0.1:8000;
    proxy_read_timeout 3600s;
    proxy_send_timeout 3600s;
}
```

Apache: `ProxyTimeout 3600` (or `timeout=3600` on the `ProxyPass` line).

### Single sign-on (login services)

On macOS, Windows, Linux, iOS/iPadOS and Android the login screen shows a button „Sign in with …“ for every external login service of the server (`common.authentication.services`, e.g. the module `authentication_saml` with Keycloak or Microsoft Entra), like the Tryton desktop client 8.2:

1. Choose server and database, then the service: the system browser (iOS/iPadOS: Safari inside the app, so the app keeps running; Android: a Chrome Custom Tab over the app) opens `<server>/<database><service>?next=http://localhost:8001/`.
2. After the login the server redirects the browser to `http://localhost:8001/` with the session; the client listens there only on the loopback addresses (127.0.0.1 and ::1), takes the first redirect, closes the browser page (iOS/iPadOS: the Safari view; Android: the app is already logged in – close the tab with ✕ or Back) and stops listening. It waits at most 5 minutes; „Cancel“ stops waiting.
3. The session is stored in the keychain like after a password login; when it expires, the client renews it through the same service (`renew=<user id>`; another user or database is refused).

The port (default 8001) is a global setting in „Edit profiles…“; if another program uses it, the login says so – choose another port. The web build does not offer login services yet.

**Server setup:** the server address used in the client must have the same host name as trytond's `[web] hostname` (e.g. both `localhost:8000`, not `localhost` here and `127.0.0.1` there) – otherwise the login service or the bus (CORS) refuses the session. The server returns the session to the client only for a `next` starting with `http://localhost:`.

On a phone or tablet `localhost` is the device itself: trytond (`[web] hostname`) and the identity provider (e.g. the Keycloak URLs of the SAML client and its metadata) must use a name the device reaches, e.g. `my-mac.local`, and the client the same server address.

### Configuration directory

On the desktop the client keeps its connection settings in the same files as the Tryton desktop client (Python/GTK) of the series, so both show the same profiles, know the same servers and use the same device cookies:

| System | Directory |
|---|---|
| macOS, Linux | `$XDG_CONFIG_HOME/tryton/8.2`, else `~/.config/tryton/8.2` |
| Windows | `%APPDATA%\.config\tryton\8.2` |
| iOS, Android | the same files in the app's own directory; exchange them by import/export (below) |

| File | Content |
|---|---|
| `profiles.cfg` | connection profiles (never a password). `flutter_url` and `flutter_service` are additions of this client: the address with its scheme or path, and the login service used last |
| `tryton.conf` | profile and server of the last login (`login.*`), language (`client.lang`), sound of the code scanner, port of the login service redirect; all other settings of the desktop client stay as they are |
| `known_hosts` | per `host:port` the SHA-1 fingerprint of the server certificate, empty = HTTP. A server known with HTTPS is never asked with HTTP (unless the address says `http://`). The fingerprint is only recorded after the normal certificate check – it never makes a certificate trusted |
| `ca_certs` | additional trusted certificates (PEM), see below |
| `device_cookies` | device cookies: they only spare this device the delay after failed logins and do not replace the password |

The directory is created with mode 0700 and written files get 0600. If `tryton.conf`, `profiles.cfg` or `ca_certs` is missing, it is copied from the newest older series, like the desktop client does. Settings of earlier versions of this client are moved into the files at the first start; existing entries win. Session tokens stay in the keychain/keystore of the system; theme, sizes and menu width stay in the app's own preferences.

**macOS:** the app runs in the App Sandbox and may only access `~/.config/tryton/`. It cannot create a missing `~/.config`: then the files are kept in the app container (`~/Library/Containers/de.jankstar.tryton-flutter-client-82/Data/.config/tryton/8.2`) and move to `~/.config/tryton/8.2` at the first start after `~/.config` exists (`mkdir ~/.config`).

**Known limitation – both clients running at the same time:** the Python client reads `tryton.conf` only at its start and writes its own state back after a login and when it quits; changes this client made to `tryton.conf` in between (last profile, language) are lost then. It also drops `login.service.port` whenever it writes the file; this client therefore keeps a copy in `[flutter] service_port`. `known_hosts` and `device_cookies` are read again before every change by both clients. The Python client reads `profiles.cfg` when its login window opens and writes that state back when its profile editor is closed.

### HTTPS with a self-signed certificate

The client checks the server certificate against the certificates the operating system trusts **plus** those in the file `ca_certs` of the configuration directory; there is no „accept anyway“. With an untrusted certificate (e.g. trytond's `[ssl] certificate`/`privatekey` on a development server) the login says „No secure connection (HTTPS) to the server: its certificate is not trusted …“ – even though the same address works in a browser where the certificate was accepted once.

**Desktop – `ca_certs`:** add the certificate (PEM, never the private key) to the file and restart the client:

```bash
cat cert.pem >> ~/.config/tryton/8.2/ca_certs
```

> **Different from the Python client:** this client *adds* `ca_certs` to the certificates of the system, the Python client *replaces* them by the file. If `ca_certs` only contains your own certificate, the Python client no longer trusts any public server (e.g. `demo8.2.tryton.org` or a server with a Let's Encrypt certificate). If you use both, put a complete CA bundle into the file first (e.g. Mozilla's from <https://curl.se/docs/caextract.html>) and append your certificate to it.

`ca_certs` applies to the connections of the client itself. The page of a login service opens in the browser, which uses its own trusted certificates.

**iOS/iPadOS, Android – import:** login screen → edit profiles → „Import certificates or profiles…“ and choose the certificate (PEM or DER) or a whole `ca_certs` file. After a confirmation it is trusted at once; a private key in the file is ignored. The same button takes the profiles of a `profiles.cfg` (existing ones stay, saved with OK); „Export…“ saves either file, e.g. for the desktop. Only import certificates from a source you trust.

**Or make the system trust the certificate** (also needed for the browser page of a login service):

- **macOS:** add the certificate to the „login“ keychain in Keychain Access and set „When using this certificate“ to „Always Trust“; restart the client.
- **iOS/iPadOS:** send the certificate as a `.crt` file to the device (AirDrop or mail – never the private key), install it in Settings → General → VPN & Device Management, then switch it on in Settings → General → About → Certificate Trust Settings („Enable full trust for root certificates“).
- **Windows, Linux, Android:** add it to the trusted root certificates of the system.

iOS only accepts such a certificate if it has `subjectAltName` with the server's name or IP, `basicConstraints=CA:TRUE` (for the full trust switch), `extendedKeyUsage=serverAuth` and a validity of at most 825 days, e.g.:

```bash
openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
  -keyout key.pem -out cert.pem -subj "/CN=192.168.1.10" \
  -addext "subjectAltName=IP:192.168.1.10,DNS:localhost" \
  -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,digitalSignature,keyEncipherment,keyCertSign" \
  -addext "extendedKeyUsage=serverAuth"
```

For the web client (SAO) and single sign-on over the network HTTPS is required: trytond sets the session cookie of a login service as `Secure`, which browsers only store over HTTPS (or on `localhost`). The desktop and mobile clients get the session through `http://localhost:<port>/` and need no cookie.

## Tryton compatibility

Like Tryton, there is one branch per series:

| Branch | Tryton series | Releases |
|---|---|---|
| `main` | **8.2** (trytond 8.2.x) | `v8.2.N`, test versions `v8.2.N-beta.N` |
| [`8.0`](https://github.com/jankstar/tryton_flutter_client/tree/8.0) | 8.0 (trytond 8.0.x) | `v8.0.N` (fixes only) |

This branch is developed and tested against trytond 8.2; reference implementations are the Tryton desktop client 8.2 (primary) and SAO 8.2. Compared with the client of the series 8.0 it follows the changed interfaces of trytond 8.2: among others the routes of the CSV export URL and the HTML editor, optional columns stored per occurrence, the login services with icons and the size of binary fields without a file.

Like the official clients, it checks the server version before the database list and the login (`common.server.version`): only the series (major.minor) is compared with the client's (`8.2`), so every 8.2.x server works, while servers of other series (e.g. 8.0 or 7.6) are refused with *Incompatible server version*. The series is set at build time (`--dart-define=TRYTON_SERIES=8.2`, taken from the release tag); building for another series alone does not make the client compatible with it, as the protocol details and the client logic follow the series of the branch. The update notice only announces releases of the app's own series.

## License

GPL-3.0-or-later, like Tryton. Large parts of the client logic are ports of the Tryton desktop client and SAO (both GPL-3.0-or-later).

Third-party components:
- Tryton UI icons (`assets/icons/tryton/`) – Apache License 2.0
- Lato font (`assets/fonts/`) – SIL Open Font License 1.1
- Flutter/Dart packages – BSD-3-Clause, MIT, Apache-2.0, MPL-2.0

Full copyright and license details: [COPYRIGHT](COPYRIGHT), license text: [LICENSE](LICENSE).
