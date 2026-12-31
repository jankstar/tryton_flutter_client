import 'dart:convert';
import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/rpc/tls.dart';
import '../../core/session/session.dart'
    show kAppLabel, kAppVersion, kClientVersion;

/// Update notice (TODO T8, like Python `common.check_version`): a newer
/// release of the client's own series on GitHub is announced in a bar of
/// the main window with a download link – never installed automatically.

/// The releases of the client (GitHub REST API, unauthenticated).
const releasesUrl =
    'https://api.github.com/repos/jankstar/tryton_flutter_client/releases';

/// The installed version: the release label with its suffix
/// (`8.0.1-beta.2`, `--dart-define=APP_LABEL`), else the numeric version
/// of a local build.
String get installedVersion => kAppLabel.isNotEmpty ? kAppLabel : kAppVersion;

/// The update check runs on the desktop and Android only. iOS: the client
/// is not released for iOS (no asset) and apps there are updated through
/// the App Store/TestFlight – Apple's rules forbid pointing to other
/// downloads of the app, a notice without a download would be no help.
/// Web: the page is always the deployed version.
bool updateCheckSupported(
        [TargetPlatform? platform, bool web = kIsWeb]) =>
    !web && (platform ?? defaultTargetPlatform) != TargetPlatform.iOS;

/// A version `major.minor.patch[-pre]` (a leading `v` is allowed), ordered
/// like SemVer: `8.0.1` > `8.0.1-beta.2` > `8.0.1-beta.1` > `8.0.0`.
@immutable
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch, [this.pre = const []]);

  final int major, minor, patch;

  /// The pre-release identifiers (`beta.2` → `['beta', '2']`).
  final List<String> pre;

  static final _pattern = RegExp(
      r'^v?(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?$');

  /// Null when [text] is no such version.
  static AppVersion? tryParse(String text) {
    final m = _pattern.firstMatch(text.trim());
    if (m == null) return null;
    return AppVersion(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!),
        m[4] == null ? const [] : m[4]!.split('.'));
  }

  bool get isPrerelease => pre.isNotEmpty;

  /// `major.minor`, compared with the series of the client.
  String get series => '$major.$minor';

  @override
  int compareTo(AppVersion other) {
    for (final (a, b) in [
      (major, other.major),
      (minor, other.minor),
      (patch, other.patch),
    ]) {
      if (a != b) return a.compareTo(b);
    }
    // a release is higher than its pre-releases
    if (pre.isEmpty || other.pre.isEmpty) {
      return (pre.isEmpty ? 1 : 0) - (other.pre.isEmpty ? 1 : 0);
    }
    for (var i = 0; i < pre.length && i < other.pre.length; i++) {
      final c = _compareIdentifier(pre[i], other.pre[i]);
      if (c != 0) return c;
    }
    return pre.length.compareTo(other.pre.length);
  }

  /// Numbers numerically and below texts, texts in ASCII order.
  static int _compareIdentifier(String a, String b) {
    final na = int.tryParse(a), nb = int.tryParse(b);
    if (na != null && nb != null) return na.compareTo(nb);
    if (na != null) return -1;
    if (nb != null) return 1;
    return a.compareTo(b);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, Object.hashAll(pre));

  @override
  String toString() =>
      '$major.$minor.$patch${pre.isEmpty ? '' : '-${pre.join('.')}'}';
}

/// A release of the GitHub list.
@immutable
class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.pageUrl,
    this.assets = const {},
  });

  final AppVersion version;

  /// The release page (`html_url`).
  final String pageUrl;

  /// Asset name → `browser_download_url`.
  final Map<String, String> assets;

  /// The release of a GitHub JSON entry; null for drafts and tags that
  /// are no version.
  static ReleaseInfo? fromJson(Object? json) {
    if (json is! Map || json['draft'] == true) return null;
    final tag = json['tag_name'];
    final version = tag is String ? AppVersion.tryParse(tag) : null;
    if (version == null) return null;
    return ReleaseInfo(
      version: version,
      pageUrl: json['html_url'] as String? ??
          'https://github.com/jankstar/tryton_flutter_client/releases',
      assets: {
        for (final a in json['assets'] as List? ?? const [])
          if (a is Map &&
              a['name'] is String &&
              a['browser_download_url'] is String)
            a['name'] as String: a['browser_download_url'] as String,
      },
    );
  }

  /// The download of [platform] (the asset of the release workflow), else
  /// the release page.
  String downloadUrl(TargetPlatform platform, {String linuxArch = 'x64'}) {
    final suffix = switch (platform) {
      TargetPlatform.macOS => '-macos.dmg',
      TargetPlatform.windows => '-windows-setup.exe',
      TargetPlatform.android => '-android.apk',
      TargetPlatform.linux => '-linux-$linuxArch.AppImage',
      _ => null,
    };
    if (suffix != null) {
      for (final e in assets.entries) {
        if (e.key.endsWith(suffix)) return e.value;
      }
    }
    return pageUrl;
  }

  Map<String, Object?> toJson() => {
        'version': version.toString(),
        'page': pageUrl,
        'assets': assets,
      };

  /// The release kept by [UpdateNotifier] (see [toJson]).
  static ReleaseInfo? fromStored(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text) as Map;
      final version = AppVersion.tryParse(json['version'] as String);
      if (version == null) return null;
      return ReleaseInfo(
        version: version,
        pageUrl: json['page'] as String,
        assets: (json['assets'] as Map).cast<String, String>(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// The newest release of the GitHub list [releases] in [series] that is
/// newer than [installed]; pre-releases (a version suffix or GitHub's
/// `prerelease`) only with [includePrereleases]. Null if there is none.
ReleaseInfo? newestRelease(
  List<Object?> releases, {
  required AppVersion installed,
  String series = kClientVersion,
  required bool includePrereleases,
}) {
  ReleaseInfo? best;
  for (final json in releases) {
    final release = ReleaseInfo.fromJson(json);
    if (release == null) continue;
    final v = release.version;
    final pre = v.isPrerelease || (json as Map)['prerelease'] == true;
    if (v.series != series || (pre && !includePrereleases)) continue;
    if (!(v > installed)) continue;
    if (best == null || v > best.version) best = release;
  }
  return best;
}

/// The architecture of the Linux AppImage (`x64`, `arm64`).
String currentLinuxArch() {
  if (kIsWeb) return 'x64';
  return Platform.version.contains('arm64') ? 'arm64' : 'x64';
}

/// The result of [UpdateNotifier.checkNow].
enum UpdateCheckResult { available, none, failed }

@immutable
class UpdateState {
  const UpdateState({
    this.enabled = true,
    this.includeBeta = false,
    this.available,
    this.checking = false,
  });

  /// „Check for updates“.
  final bool enabled;

  /// „Include test versions (beta)“.
  final bool includeBeta;

  /// The release announced in the bar (not dismissed).
  final ReleaseInfo? available;

  /// A check is running.
  final bool checking;

  UpdateState copyWith({
    bool? enabled,
    bool? includeBeta,
    ReleaseInfo? Function()? available,
    bool? checking,
  }) =>
      UpdateState(
        enabled: enabled ?? this.enabled,
        includeBeta: includeBeta ?? this.includeBeta,
        available: available != null ? available() : this.available,
        checking: checking ?? this.checking,
      );
}

/// Loads the GitHub release list (JSON array).
typedef ReleaseFetcher = Future<List<Object?>> Function();

/// The release list with a short timeout. Throws on any error.
ReleaseFetcher githubReleaseFetcher([Dio? dio]) => () async {
      final Dio client;
      if (dio != null) {
        client = dio;
      } else {
        client = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 5),
        ));
        final adapter = systemTrustAdapter();
        if (adapter != null) client.httpClientAdapter = adapter;
      }
      final response = await client.get<Object?>(
        releasesUrl,
        queryParameters: {'per_page': 50},
        options: Options(
          headers: {'Accept': 'application/vnd.github+json'},
          responseType: ResponseType.json,
        ),
      );
      final data = response.data is String
          ? jsonDecode(response.data as String)
          : response.data;
      if (data is! List) throw const FormatException('no release list');
      return data;
    };

/// The fetcher of the update check (tests replace it with a fake).
final releaseFetcherProvider =
    Provider<ReleaseFetcher>((ref) => githubReleaseFetcher());

/// The update check and its local settings (`shared_preferences`).
class UpdateNotifier extends StateNotifier<UpdateState> {
  UpdateNotifier(
    this._fetch, {
    String? installed,
    this.platformOverride,
    DateTime Function()? now,
    this.supported = true,
  })  : installed = AppVersion.tryParse(installed ?? installedVersion) ??
            const AppVersion(0, 0, 0),
        _now = now ?? DateTime.now,
        super(const UpdateState()) {
    _loaded = _load();
  }

  static const enabledKey = 'tryton_update_check';
  static const betaKey = 'tryton_update_beta';
  static const lastCheckKey = 'tryton_update_last_check';
  static const dismissedKey = 'tryton_update_dismissed';
  static const foundKey = 'tryton_update_found';

  /// At most one automatic check per [interval].
  static const interval = Duration(days: 1);

  final ReleaseFetcher _fetch;
  final AppVersion installed;
  /// The platform of the download (tests); else the current one.
  final TargetPlatform? platformOverride;
  final DateTime Function() _now;

  /// False on iOS and the web ([updateCheckSupported]): nothing is checked.
  final bool supported;

  late final Future<void> _loaded;
  Future<void>? _running;

  TargetPlatform get platform => platformOverride ?? defaultTargetPlatform;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final found = ReleaseInfo.fromStored(prefs.getString(foundKey));
    state = state.copyWith(
      enabled: prefs.getBool(enabledKey) ?? true,
      // default: on while the installed version is a test version itself
      includeBeta: prefs.getBool(betaKey) ?? installed.isPrerelease,
    );
    // a release found by an earlier check (also within the interval)
    if (found != null && _announce(found, prefs)) {
      state = state.copyWith(available: () => found);
    }
  }

  /// [release] is to be shown: newer than the installed version, of the
  /// chosen kind and not dismissed.
  bool _announce(ReleaseInfo release, SharedPreferences prefs) {
    if (!(release.version > installed)) return false;
    if (release.version.isPrerelease && !state.includeBeta) return false;
    final dismissed = AppVersion.tryParse(prefs.getString(dismissedKey) ?? '');
    return dismissed == null || release.version > dismissed;
  }

  /// After the login: checks when switched on and the last check is older
  /// than [interval]. Never blocks or reports errors (only logged).
  Future<void> checkIfDue() async {
    if (!supported) return;
    await _loaded;
    if (!mounted || !state.enabled) return;
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(lastCheckKey);
    if (last != null &&
        _now().difference(DateTime.fromMillisecondsSinceEpoch(last)) <
            interval) {
      return;
    }
    await _check(prefs, manual: false);
  }

  /// „Check now“: checks at once (also when the automatic check is off)
  /// and announces a found release even if it was dismissed.
  Future<UpdateCheckResult> checkNow() async {
    await _loaded;
    final prefs = await SharedPreferences.getInstance();
    return _check(prefs, manual: true);
  }

  Future<UpdateCheckResult> _check(SharedPreferences prefs,
      {required bool manual}) async {
    // a running check is awaited, not started twice
    while (_running != null) {
      await _running;
    }
    final done = _running = _doCheck(prefs, manual);
    final result = await done;
    _running = null;
    return result;
  }

  Future<UpdateCheckResult> _doCheck(
      SharedPreferences prefs, bool manual) async {
    if (mounted) state = state.copyWith(checking: true);
    try {
      final List<Object?> releases;
      try {
        releases = await _fetch();
      } on DioException catch (e) {
        // a refused answer (rate limit 403/429, …) counts as a check, a
        // missing connection does not: tried again at the next start
        if (e.response != null) await _stamp(prefs);
        debugPrint('update check failed: ${e.response?.statusCode ?? e.type}');
        return UpdateCheckResult.failed;
      }
      await _stamp(prefs);
      final release = newestRelease(releases,
          installed: installed, includePrereleases: state.includeBeta);
      if (release == null) {
        await prefs.remove(foundKey);
        if (mounted) state = state.copyWith(available: () => null);
        return UpdateCheckResult.none;
      }
      await prefs.setString(foundKey, jsonEncode(release.toJson()));
      if (manual) await prefs.remove(dismissedKey);
      if (mounted) {
        state = state.copyWith(
            available: () => _announce(release, prefs) ? release : null);
      }
      return UpdateCheckResult.available;
    } catch (e) {
      debugPrint('update check failed: $e');
      return UpdateCheckResult.failed;
    } finally {
      if (mounted) state = state.copyWith(checking: false);
    }
  }

  Future<void> _stamp(SharedPreferences prefs) =>
      prefs.setInt(lastCheckKey, _now().millisecondsSinceEpoch);

  /// „Close“ on the bar: this version is not announced again (a newer
  /// one is).
  Future<void> dismiss() async {
    final release = state.available;
    if (release == null) return;
    state = state.copyWith(available: () => null);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(dismissedKey, release.version.toString());
  }

  Future<void> setEnabled(bool value) async {
    await _loaded;
    state = state.copyWith(enabled: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, value);
  }

  Future<void> setIncludeBeta(bool value) async {
    await _loaded;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(betaKey, value);
    if (!mounted) return;
    state = state.copyWith(includeBeta: value);
    // a found test version is hidden when betas are switched off
    final found = state.available ??
        ReleaseInfo.fromStored(prefs.getString(foundKey));
    state = state.copyWith(
        available: () =>
            found != null && _announce(found, prefs) ? found : null);
  }

  /// Where „Download“ leads on this platform.
  String downloadUrl(ReleaseInfo release) =>
      release.downloadUrl(platform, linuxArch: currentLinuxArch());
}

final updateProvider = StateNotifierProvider<UpdateNotifier, UpdateState>(
  (ref) => UpdateNotifier(ref.watch(releaseFetcherProvider),
      supported: updateCheckSupported()),
);
