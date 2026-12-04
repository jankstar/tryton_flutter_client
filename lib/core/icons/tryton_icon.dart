import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';

import '../../features/model/model_service.dart';

// ─── Global SVG cache (name → SVG string) ────────────────────────────────────

/// name → SVG; null = the icon does not exist (Material fallback for the
/// session). Icons that could not be loaded yet (no service, RPC error)
/// are never entered: they are tried again later.
final _svgCache = <String, String?>{};

/// Stores SVG data in the cache (null: the icon does not exist) and tells
/// the waiting [TrytonIcon]s.
void cacheIconSvg(String name, String? svg) {
  _svgCache[name] = svg;
  IconFactory._changed();
}

/// Checks whether an icon is already in the cache.
bool isIconCached(String name) => _svgCache.containsKey(name);

/// Tryton's own icons shipped with the client (`assets/icons/tryton/`,
/// from the Python client 8.0 / SAO, Apache 2.0; SAO `LOCAL_ICONS`). They
/// are not in `ir.ui.icon` on the server.
const localIcons = {
  'tryton-add',
  'tryton-archive',
  'tryton-arrow-down',
  'tryton-arrow-left',
  'tryton-arrow-right',
  'tryton-arrow-up',
  'tryton-attach',
  'tryton-back',
  'tryton-barcode-scanner',
  'tryton-bookmark',
  'tryton-bookmark-border',
  'tryton-bookmarks',
  'tryton-cancel',
  'tryton-chat',
  'tryton-clear',
  'tryton-close',
  'tryton-copy',
  'tryton-create',
  'tryton-date',
  'tryton-delete',
  'tryton-download',
  'tryton-drag',
  'tryton-email',
  'tryton-error',
  'tryton-exit',
  'tryton-export',
  'tryton-filter',
  'tryton-format-align-center',
  'tryton-format-align-justify',
  'tryton-format-align-left',
  'tryton-format-align-right',
  'tryton-format-bold',
  'tryton-format-color-text',
  'tryton-format-italic',
  'tryton-format-underline',
  'tryton-forward',
  'tryton-history',
  'tryton-import',
  'tryton-info',
  'tryton-launch',
  'tryton-link',
  'tryton-log',
  'tryton-menu',
  'tryton-note',
  'tryton-notification',
  'tryton-notification-off',
  'tryton-notification-on',
  'tryton-ok',
  'tryton-open',
  'tryton-print',
  'tryton-public',
  'tryton-question',
  'tryton-refresh',
  'tryton-remove',
  'tryton-save',
  'tryton-search',
  'tryton-send',
  'tryton-sound-off',
  'tryton-sound-on',
  'tryton-star',
  'tryton-star-border',
  'tryton-switch',
  'tryton-translate',
  'tryton-unarchive',
  'tryton-undo',
  'tryton-unfold-less',
  'tryton-unfold-more',
  'tryton-warning',
};

/// Icons of the client and the server (spec 4, SAO `IconFactory`): own
/// icons from the assets, module icons from `ir.ui.icon` – names by
/// `list_icons()`, SVGs by `read([ids], ['name', 'icon'])` in batches of
/// [batch] around the wanted one, or by one `search_read` for a set of
/// names ([preloadIconSvgs], the menu); a running load is shared.
///
/// Only „the server has no such icon“ is cached as null. Without a service
/// (before the start sequence, after the logout) nothing is loaded: the
/// waiting [TrytonIcon]s load at [setService]; after an RPC error nothing is cached and the icon is
/// tried again on the next demand (not before [retryDelay]). Loads of a
/// replaced service ([generation]) write nothing.
class IconFactory {
  static ModelService? _svc;
  static Map<String, int>? _name2id;
  static final Map<String, Future<void>> _pending = {};
  static Future<void>? _iconsLoad;
  static DateTime? _iconsFailedAt;
  static final Map<String, DateTime> _failedAt = {};
  static Completer<void>? _serviceWait;
  static int _generation = 0;
  static bool _notifyScheduled = false;

  /// Icons read per `read` (SAO `batchnum`).
  static const batch = 10;

  /// A failed load is not repeated before this delay (no request flood).
  static Duration retryDelay = const Duration(seconds: 2);

  /// Changes of the cache, the service or the session ([TrytonIcon]s
  /// waiting for their icon listen to it).
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// Counts service changes and [clear]s: a load started in an older
  /// generation writes nothing.
  static int get generation => _generation;

  static void _changed() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      changes.value++;
    });
  }

  /// The service of the session (start sequence); null at logout. Loads
  /// waiting for a service start now.
  static void setService(ModelService? svc) {
    _svc = svc;
    _name2id = null;
    _iconsLoad = null;
    _iconsFailedAt = null;
    _failedAt.clear();
    _generation++;
    if (svc != null) {
      final wait = _serviceWait;
      _serviceWait = null;
      wait?.complete();
    }
    _changed();
  }

  /// Completes when a service is set.
  static Future<void> _serviceSet() =>
      (_serviceWait ??= Completer<void>()).future;

  static bool _recentlyFailed(DateTime? at) =>
      at != null && DateTime.now().difference(at) < retryDelay;

  /// `ir.ui.icon.list_icons()` → name → id; never throws (a failure leaves
  /// the names unknown, the next demand asks again).
  static Future<void> loadIcons() async {
    final svc = _svc;
    if (svc == null) return;
    await _loadIcons(svc);
  }

  /// One running `list_icons` is shared.
  static Future<void> _loadIcons(ModelService svc) {
    final running = _iconsLoad;
    if (running != null) return running;
    if (_recentlyFailed(_iconsFailedAt)) return Future.value();
    final gen = _generation;
    final future = () async {
      try {
        final result = await svc.execute<dynamic>(
            'ir.ui.icon', 'list_icons', const [],
            processException: false);
        if (gen != _generation) return;
        _name2id = {
          for (final i in (result as List? ?? const []))
            if (i is List && i.length > 1) '${i[1]}': i[0] as int
        };
        _iconsFailedAt = null;
      } catch (_) {
        if (gen == _generation) _iconsFailedAt = DateTime.now();
      }
    }();
    _iconsLoad = future;
    future.whenComplete(() {
      if (identical(_iconsLoad, future)) _iconsLoad = null;
    });
    return future;
  }

  /// Loads [name] into the cache (null when the server has no such icon).
  /// Without a service it completes at [setService] without loading (the
  /// caller asks again); after an error the icon stays out of the cache.
  static Future<void> ensure(String name) {
    if (_svgCache.containsKey(name)) return Future.value();
    final running = _pending[name];
    if (running != null) return running;
    if (_recentlyFailed(_failedAt[name])) return Future.value();
    final future = _load(name);
    _pending[name] = future;
    // (the callback must not return the removed future: whenComplete would
    // wait for itself)
    future.whenComplete(() {
      if (identical(_pending[name], future)) _pending.remove(name);
    });
    return future;
  }

  static Future<void> _load(String name) async {
    if (localIcons.contains(name)) {
      try {
        cacheIconSvg(
            name, await rootBundle.loadString('assets/icons/tryton/$name.svg'));
      } catch (_) {
        cacheIconSvg(name, null); // not shipped: a fixed fact
      }
      return;
    }
    // Without a service (before the start sequence, after the logout) the
    // load waits for it and ends without loading: the TrytonIcons still
    // shown load again ([changes]), the icons of widgets gone meanwhile
    // cost no request after the login.
    if (_svc == null) {
      await _serviceSet();
      return;
    }
    // a service replaced during the load (logout, new login): again
    while (true) {
      final svc = _svc;
      if (svc == null) return;
      final gen = _generation;
      if (_svgCache.containsKey(name)) return;
      var map = _name2id;
      if (map == null || !map.containsKey(name)) {
        // unknown names ask the server again (Python `refresh=True`)
        if (map != null) _name2id = null;
        await _loadIcons(svc);
        if (gen != _generation) continue;
        map = _name2id;
        if (map == null) {
          _failedAt[name] = DateTime.now(); // list_icons failed
          return;
        }
      }
      final id = map[name];
      if (id == null) {
        cacheIconSvg(name, null); // the server has no such icon
        return;
      }
      if (_svgCache.containsKey(name)) return;
      // the wanted icon and its neighbours neither loaded nor being loaded
      // (SAO)
      final ids = [
        for (final e in map.entries)
          if (e.key == name ||
              (!_svgCache.containsKey(e.key) && !_pending.containsKey(e.key)))
            e.value
      ];
      final idx = ids.indexOf(id);
      final from = (idx - batch ~/ 2).clamp(0, ids.length);
      final to = (idx + batch ~/ 2).clamp(from + 1, ids.length);
      final List<dynamic> rows;
      try {
        rows = await svc.execute<dynamic>(
                'ir.ui.icon',
                'read',
                [
                  ids.sublist(from, to),
                  ['name', 'icon']
                ],
                processException: false) as List? ??
            const [];
      } catch (_) {
        if (gen != _generation) continue;
        _failedAt[name] = DateTime.now();
        return;
      }
      if (gen != _generation) continue;
      for (final r in rows) {
        if (r is! Map) continue;
        final icon = r['icon'];
        cacheIconSvg(
            '${r['name']}', icon is String && icon.isNotEmpty ? icon : null);
      }
      // read without the wanted icon: it was deleted meanwhile
      if (!_svgCache.containsKey(name)) cacheIconSvg(name, null);
      return;
    }
  }

  /// One `search_read` for the module icons of [names] neither cached nor
  /// being loaded; names being loaded are awaited, not asked again.
  static Future<void> _preload(ModelService svc, Set<String> names) async {
    // Tryton's own icons (e.g. `tryton-launch` of wizards) are not in
    // ir.ui.icon: TrytonIcon loads them from the assets – marking them as
    // missing here would show the Material fallback instead
    final running = <Future<void>>{for (final n in names) ?_pending[n]};
    final missing = [
      for (final n in names)
        if (!_svgCache.containsKey(n) &&
            !localIcons.contains(n) &&
            !_pending.containsKey(n) &&
            !_recentlyFailed(_failedAt[n]))
          n
    ];
    if (missing.isNotEmpty) {
      final future = _searchRead(svc, missing);
      for (final n in missing) {
        _pending[n] = future;
      }
      running.add(future.whenComplete(() {
        for (final n in missing) {
          if (identical(_pending[n], future)) _pending.remove(n);
        }
      }));
    }
    await Future.wait(running);
  }

  static Future<void> _searchRead(
      ModelService svc, List<String> missing) async {
    final gen = _generation;
    final List<dynamic> records;
    try {
      records = await svc.searchRead(
        'ir.ui.icon',
        domain: [
          ['name', 'in', missing]
        ],
        fields: ['name', 'icon'],
        limit: null,
      );
    } catch (_) {
      if (gen != _generation) return;
      final now = DateTime.now();
      for (final n in missing) {
        _failedAt[n] = now;
      }
      return;
    }
    // a load of the replaced session: the icons are loaded on demand
    if (gen != _generation) return;
    final found = <String>{};
    for (final r in records) {
      final name = r['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      found.add(name);
      final icon = r['icon'];
      cacheIconSvg(name, icon is String && icon.isNotEmpty ? icon : null);
    }
    for (final n in missing.toSet().difference(found)) {
      cacheIconSvg(n, null); // the server has no such icon
    }
  }

  /// The cached SVG of [name] (tests).
  @visibleForTesting
  static String? debugSvg(String name) => _svgCache[name];

  /// Logout: icons of the session are forgotten; running loads of it
  /// write nothing.
  static void clear() {
    _svgCache.clear();
    _name2id = null;
    _iconsLoad = null;
    _iconsFailedAt = null;
    _failedAt.clear();
    _generation++;
    _changed();
  }
}

/// Loads the SVGs of [names] (ir.ui.icon) into the icon cache with one
/// `search_read` (spec T6: the menu calls this for every row of a group at
/// once); names being loaded – also by [IconFactory.ensure] – are awaited.
Future<void> preloadIconSvgs(ModelService svc, Set<String> names) =>
    IconFactory._preload(svc, names);

// ─── TrytonIcon widget ────────────────────────────────────────────────────────

/// Displays a Tryton icon: the SVG of the cache, loaded on first use by
/// [IconFactory] (own icons from the assets, module icons from the
/// server); a Material icon while loading or when unknown.
class TrytonIcon extends StatelessWidget {
  final String? iconName;
  final double size;
  final Color? color;
  final IconData fallback;

  const TrytonIcon({
    super.key,
    required this.iconName,
    this.size = 24,
    this.color,
    this.fallback = Icons.widgets_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final col = color ?? Theme.of(context).colorScheme.primary;

    if (iconName == null || iconName!.isEmpty) {
      return Icon(fallback, size: size, color: col);
    }

    // SVG from cache – colorFilter correctly preserves transparency
    // (no manual replacement of fill attributes, which would break fill="none")
    final svg = _svgCache[iconName!];
    if (svg != null && svg.isNotEmpty) {
      try {
        return SvgPicture.string(
          svg,
          width: size,
          height: size,
          colorFilter: ColorFilter.mode(col, BlendMode.srcIn),
        );
      } catch (_) {
        // Invalid SVG → fallback
      }
    }

    // Not in cache: Material fallback
    if (_svgCache.containsKey(iconName!)) {
      // In cache but SVG was null → no icon found on the server
      final mat = _materialIcon(iconName!);
      return Icon(mat ?? fallback, size: size, color: col);
    }

    // Not yet attempted to load → load asynchronously
    return _AsyncIconLoader(
      iconName: iconName!,
      size: size,
      color: col,
      fallback: fallback,
    );
  }

  /// Known Tryton icon names → Material Icons.
  /// Covers both Tryton built-in icons and module icons.
  static IconData? _materialIcon(String name) {
    const map = <String, IconData>{
      // ── Navigation ────────────────────────────────────────────────────────────
      'tryton-go-home': Icons.home,
      'tryton-go-next': Icons.arrow_forward,
      'tryton-go-previous': Icons.arrow_back,
      'tryton-first': Icons.first_page,
      'tryton-last': Icons.last_page,

      // ── CRUD ──────────────────────────────────────────────────────────────────
      'tryton-new': Icons.add,
      'tryton-save': Icons.save,
      'tryton-delete': Icons.delete_outline,
      'tryton-copy': Icons.copy,
      'tryton-clear': Icons.clear,
      'tryton-refresh': Icons.refresh,
      'tryton-search': Icons.search,
      'tryton-find': Icons.search,
      'tryton-close': Icons.close,
      'tryton-open': Icons.open_in_new,
      'tryton-launch': Icons.toys_outlined, // the propeller (not „open“)
      'tryton-edit': Icons.edit,

      // ── Documents & communication ─────────────────────────────────────────────
      'tryton-note': Icons.note,
      'tryton-attachment': Icons.attach_file,
      'tryton-email': Icons.email_outlined,
      'tryton-print': Icons.print_outlined,
      'tryton-star': Icons.star,
      'tryton-star-border': Icons.star_border,
      'tryton-bookmarks': Icons.bookmarks,
      'tryton-log': Icons.history,
      'tryton-switch': Icons.compare_arrows, // switch between tree and form view
      'tryton-chat': Icons.chat_outlined,

      // ── Status / Info ──────────────────────────────────────────────────────────
      'tryton-information': Icons.info_outline,
      'tryton-warning': Icons.warning_amber,
      'tryton-error': Icons.error_outline,
      'tryton-ok': Icons.check_circle_outline,
      'tryton-cancel': Icons.cancel_outlined,

      // ── Settings / Admin ──────────────────────────────────────────────────────
      'tryton-settings': Icons.settings_outlined,
      'tryton-preferences': Icons.settings_outlined,
      'tryton-administration': Icons.admin_panel_settings,
      'tryton-public': Icons.public,
      'tryton-password': Icons.lock_outline,

      // ── Business modules (LOCAL_ICONS in SAO – not in ir.ui.icon) ────────────
      // party
      'tryton-party': Icons.people_outline,
      'party': Icons.people_outline,
      // product
      'tryton-product': Icons.inventory_2_outlined,
      'product': Icons.inventory_2_outlined,
      // account / finance
      'tryton-account': Icons.account_balance_outlined,
      'account': Icons.account_balance_outlined,
      'tryton-currency': Icons.euro_outlined,
      'currency': Icons.euro_outlined,
      // sale
      'tryton-sale': Icons.shopping_cart_outlined,
      'sale': Icons.shopping_cart_outlined,
      // purchase
      'tryton-purchase': Icons.local_shipping_outlined,
      'purchase': Icons.local_shipping_outlined,
      // stock / warehouse
      'tryton-stock': Icons.warehouse_outlined,
      'stock': Icons.warehouse_outlined,
      // invoice
      'tryton-invoice': Icons.receipt_long_outlined,
      'invoice': Icons.receipt_long_outlined,
      // project
      'tryton-project': Icons.work_outline,
      'project': Icons.work_outline,
      // calendar
      'tryton-calendar': Icons.calendar_month_outlined,
      'calendar': Icons.calendar_month_outlined,
      // hr / payroll
      'tryton-hr': Icons.badge_outlined,
      'hr': Icons.badge_outlined,
      'tryton-payroll': Icons.payments_outlined,
      'payroll': Icons.payments_outlined,
      // production
      'tryton-production': Icons.precision_manufacturing_outlined,
      'production': Icons.precision_manufacturing_outlined,
      // shipment
      'tryton-shipment': Icons.local_shipping_outlined,
      'carrier': Icons.local_shipping_outlined,
      // country / language
      'tryton-country': Icons.flag_outlined,
      'country': Icons.flag_outlined,
      'tryton-language': Icons.language,
      // user / group
      'tryton-user': Icons.person_outline,
      'user': Icons.person_outline,
      'tryton-group': Icons.group_outlined,
      'group': Icons.group_outlined,
      // board / reporting
      'tryton-board': Icons.dashboard_outlined,
      'board': Icons.dashboard_outlined,
      'tryton-report': Icons.bar_chart,
      'report': Icons.bar_chart,
    };

    // Exact match
    if (map.containsKey(name)) return map[name];

    // Prefix match (e.g. "tryton-party-form" → "tryton-party")
    for (final entry in map.entries) {
      if (name.startsWith(entry.key)) return entry.value;
    }

    return null;
  }
}

// ─── Asynchronous loader ──────────────────────────────────────────────────────

/// Loads an icon asynchronously if it is not yet in the cache.
/// Only used for icons that were not pre-cached when the menu was loaded.
class _AsyncIconLoader extends StatefulWidget {
  final String iconName;
  final double size;
  final Color color;
  final IconData fallback;

  const _AsyncIconLoader({
    required this.iconName,
    required this.size,
    required this.color,
    required this.fallback,
  });

  @override
  State<_AsyncIconLoader> createState() => _AsyncIconLoaderState();
}

class _AsyncIconLoaderState extends State<_AsyncIconLoader> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    IconFactory.changes.addListener(_onChange);
    _load();
  }

  @override
  void didUpdateWidget(_AsyncIconLoader old) {
    super.didUpdateWidget(old);
    if (old.iconName != widget.iconName) _load();
  }

  @override
  void dispose() {
    IconFactory.changes.removeListener(_onChange);
    super.dispose();
  }

  /// The icon arrived (also by another load, e.g. the menu's preload), or
  /// the service changed: draw it, or try again.
  void _onChange() {
    if (!mounted) return;
    if (isIconCached(widget.iconName)) {
      setState(() {});
    } else {
      _load();
    }
  }

  /// Own icon from the assets or module icon from the server.
  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    final name = widget.iconName;
    final gen = IconFactory.generation;
    try {
      await IconFactory.ensure(name);
    } finally {
      _loading = false;
    }
    if (!mounted) return;
    setState(() {});
    // the session changed while loading: that load wrote nothing
    if (!isIconCached(widget.iconName) &&
        (name != widget.iconName || gen != IconFactory.generation)) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final svg = _svgCache[widget.iconName];
    if (svg != null && svg.isNotEmpty) {
      return SvgPicture.string(
        svg,
        width: widget.size,
        height: widget.size,
        colorFilter: ColorFilter.mode(widget.color, BlendMode.srcIn),
      );
    }
    // while loading / unknown: the Material equivalent
    final mat = TrytonIcon._materialIcon(widget.iconName);
    return Icon(mat ?? widget.fallback, size: widget.size, color: widget.color);
  }
}
