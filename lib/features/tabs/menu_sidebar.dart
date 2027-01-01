import 'dart:async';
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/icons/tryton_icon.dart';
import '../../core/l10n/locale_provider.dart';
import '../../core/model/model.dart' hide TextField;
import '../../core/pyson/pyson_evaluator.dart';
import '../../core/rpc/rpc_exceptions.dart';
import '../../core/screen/screen.dart';
import '../actions/action_service.dart';
import '../auth/auth_provider.dart';
import '../auth/login_errors.dart';
import '../auth/user_preferences_provider.dart';
import '../model/model_rpc.dart';
import '../model/model_service.dart';
import '../shell/tab_manager.dart';
import '../../shared/errors/error_dialogs.dart';
import '../../core/screen/tryton_url.dart';
import '../../core/theme/tryton_colors.dart';
import '../actions/url_opener.dart';
import '../shell/about_dialog.dart' show appName;
import 'menu_scale.dart';

// ─── Menu screen (spec 10.1) ──────────────────────────────────────────────────

/// Screen attributes of the menu action of the preferences (`pyson_menu`,
/// SAO `Sao.menu`): tree views of the action, PYSON domain/context/order
/// with the session context, no limit.
ScreenAttributes? menuAttributes(
    Map<String, dynamic> preferences, Map<String, dynamic> sessionContext) {
  final raw = preferences['pyson_menu'];
  if (raw is! String || raw.isEmpty) return null;
  final decoded = PYSONEvaluator(const {}).eval(jsonDecode(raw));
  if (decoded is! Map) return null;
  final action = Map<String, dynamic>.from(decoded);
  final views = action['views'];
  final viewId = action['view_id'];
  final viewIds = <int?>[
    if (views is List && views.isNotEmpty)
      for (final v in views) ((v as List)[0] as int?)
    else if (viewId is List && viewId.isNotEmpty)
      viewId.first as int?,
  ];
  dynamic decode(dynamic value) {
    if (value is! String || value.isEmpty) return null;
    return PYSONEvaluator({...sessionContext, 'context': sessionContext})
        .eval(jsonDecode(value));
  }

  final context = decode(action['pyson_context']);
  final domain = decode(action['pyson_domain']);
  final order = decode(action['pyson_order']);
  return ScreenAttributes(
    '${action['res_model'] ?? 'ir.ui.menu'}',
    mode: const ['tree'],
    viewIds: viewIds,
    domain: domain is List ? domain : const [],
    context: context is Map ? context.cast<String, dynamic>() : const {},
    order: order is List ? order : null,
    limit: null,
  );
}

/// Menu screens replaced by a rebuild of [menuScreenProvider]; the
/// sidebar still shows the last one until the new menu is built.
final _retiredMenuScreens = Provider<List<TrytonScreen>>((ref) => []);

/// The menu screen of the current preferences (null when logged out). On a
/// rebuild (language, `reload menu`) the previous screen stays alive – the
/// sidebar keeps showing it – and is disposed once the new one is built.
final menuScreenProvider = FutureProvider<TrytonScreen?>((ref) async {
  final retired = ref.read(_retiredMenuScreens);
  void disposeRetired() {
    for (final old in [...retired]) {
      old.dispose();
    }
    retired.clear();
  }

  final preferences = ref.watch(preferencesProvider);
  if (preferences == null) {
    disposeRetired();
    return null;
  }
  final svc = ref.read(modelServiceProvider);
  final attributes =
      menuAttributes(preferences, ref.read(sessionProvider).context);
  if (attributes == null) {
    disposeRetired();
    return null;
  }
  final screen = TrytonScreen(attributes, session: modelSessionFor(svc));
  var replaced = false;
  ref.onDispose(() {
    replaced = true;
    retired.add(screen);
  });
  await screen.switchView();
  await screen.searchFilter();
  // a newer build disposes this one with the other replaced screens
  if (!replaced) disposeRetired();
  return screen;
});

/// Favorites of the menu (`<menu model>.favorite.get()` → `[[id, name,
/// icon], …]`).
final menuFavoritesProvider = FutureProvider<List<List<dynamic>>>((ref) async {
  final screen = await ref.watch(menuScreenProvider.future);
  if (screen == null) return const [];
  try {
    final result = await ref
        .read(modelServiceProvider)
        .execute<dynamic>('${screen.model.name}.favorite', 'get', [],
            processException: false);
    return [
      for (final f in (result as List? ?? const []))
        if (f is List && f.length >= 2) f
    ];
  } catch (_) {
    return const [];
  }
});

/// Menu activation (SAO `main_menu_row_activate`): keyword `tree_open` of
/// the entry, without ids (no name suffix) and without warning.
Future<void> openMenuEntry(
    BuildContext context, WidgetRef ref, String model, int id) async {
  try {
    await ref.read(actionServiceProvider).execKeyword(
          'tree_open',
          {'model': model, 'id': id},
          warning: false,
          ui: DialogActionUi(context),
        );
  } catch (e) {
    if (context.mounted) await showErrorDialog(context, e);
  }
}

// ─── Sidebar ──────────────────────────────────────────────────────────────────

/// Menu in the shell's sidebar (spec 10.1): favorites, the menu tree of
/// `pyson_menu` (children of `field_childs` loaded when expanded, star for
/// favorites, expanded entries remembered locally) and the global search.
class MenuSidebar extends ConsumerStatefulWidget {
  const MenuSidebar({super.key});

  @override
  ConsumerState<MenuSidebar> createState() => _MenuSidebarState();
}

class _MenuSidebarState extends ConsumerState<MenuSidebar> {
  /// Expanded menu entries (tree state, kept in shared preferences).
  Set<int> _expanded = {};
  String? _stateKey;

  /// The menu shown, the entries asked for (with [Record.cancelCount]) and
  /// the error of a failed read. A new menu starts anew.
  TrytonScreen? _screen;
  final Map<Record, int> _requested = {};
  Object? _loadError;
  bool _favoritesOpen = true;

  String _key() {
    final session = ref.read(sessionProvider);
    return 'menu_tree_state:${session.login}@${session.database}';
  }

  Future<void> _loadTreeState() async {
    final key = _key();
    if (key == _stateKey) return;
    _stateKey = key;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(key) ?? const [];
      if (mounted) {
        setState(() => _expanded = {for (final i in ids) ?int.tryParse(i)});
      }
    } catch (_) {}
  }

  Future<void> _saveTreeState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key(), [for (final i in _expanded) '$i']);
    } catch (_) {}
  }

  void _toggle(Record record) {
    setState(() {
      if (!_expanded.remove(record.id)) _expanded.add(record.id);
    });
    _saveTreeState();
  }

  /// Row values with the neighbours in one read; icons into the cache.
  /// Every entry is asked for once: neither an error nor an entry missing
  /// in the answer is read again by the next build, only by [_retry] or a
  /// new menu (T11 R3).
  void _ensureLoaded(TrytonScreen screen, Record record) {
    if (_loadError != null ||
        record.isLoaded('name') ||
        _requested[record] == record.cancelCount) {
      return;
    }
    _requested[record] = record.cancelCount;
    record.load('name', processException: false).then((_) {
      if (mounted) setState(() {});
      return _loadIcons(record);
    }, onError: (Object e) {
      if (mounted && identical(screen, _screen)) {
        setState(() => _loadError = e);
      }
    });
  }

  Future<void> _loadIcons(Record record) async {
    try {
      final icons = <String>{
        for (final r in record.group)
          if (r.values['icon'] case final String icon when icon.isNotEmpty)
            icon
      };
      if (!mounted) return;
      await preloadIconSvgs(ref.read(modelServiceProvider), icons);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  /// Reads the entries that failed again (a failed read leaves them with
  /// null values and [Record.exception]).
  void _retry(TrytonScreen screen) {
    final childs = screen.currentView?.fieldChilds;
    void reset(Iterable<Record> records) {
      for (final record in records) {
        if (record.exception) {
          record.cancel();
        } else if (childs != null && record.isLoaded(childs)) {
          final children = record.fieldGetClient(childs);
          if (children is RecordGroup) reset(children);
        }
      }
    }

    setState(() {
      reset(screen.group);
      _requested.clear();
      _loadError = null;
    });
  }

  Future<void> _toggleFavorite(TrytonScreen screen, Record record) async {
    final favorite = record.values['favorite'] == true;
    try {
      await ref.read(modelServiceProvider).execute<dynamic>(
          '${screen.model.name}.favorite', favorite ? 'unset' : 'set', [record.id]);
      record.set({'favorite': !favorite}, modified: false, validate: false);
      ref.invalidate(menuFavoritesProvider);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  /// Sizes of the menu for the chosen „Menu size“ (set by [build]).
  MenuMetrics _m = MenuMetrics(1, touch: false);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final menu = ref.watch(menuScreenProvider);
    final tc = TrytonColors.of(context);
    final m = _m = MenuMetrics.of(context, ref.watch(menuScaleProvider));
    final headerButton = BoxConstraints(
        minWidth: m(28), minHeight: m.touch ? m.rowHeight : m(28));
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('menu-header'),
          constraints: BoxConstraints(minHeight: m(40)),
          padding: EdgeInsets.symmetric(horizontal: m(10)),
          color: tc.menuHeaderBackground,
          child: _colored(tc.menuHeaderForeground, Row(children: [
            Expanded(
              child: Text(appName,
                  style: TextStyle(
                      fontSize: m(13), fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis),
            ),
            IconButton(
              key: const ValueKey('global-search'),
              icon: Icon(Icons.search, size: m(16)),
              tooltip: '${l.globalSearch} (Ctrl+K)',
              padding: EdgeInsets.zero,
              constraints: headerButton,
              onPressed: () => showGlobalSearch(context, ref),
            ),
            IconButton(
              icon: Icon(Icons.refresh, size: m(16)),
              tooltip: l.reloadMenu,
              padding: EdgeInsets.zero,
              constraints: headerButton,
              onPressed: () => ref.invalidate(menuScreenProvider),
            ),
          ])),
        ),
        Divider(height: 1, thickness: 1, color: TrytonColors.of(context).menuDivider),
        Expanded(
          // a rebuild keeps the previous menu until the new one is there;
          // only the first build shows the progress indicator
          child: menu.when(
            skipLoadingOnReload: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: SingleChildScrollView(
                child: _MenuError(
                  error: e,
                  onRetry: () => ref.invalidate(menuScreenProvider),
                ),
              ),
            ),
            data: (screen) {
              if (screen == null) {
                return Center(child: Text(l.noMenuEntriesFound));
              }
              _loadTreeState();
              if (!identical(screen, _screen)) {
                _screen = screen;
                _requested.clear();
                _loadError = null;
              }
              final rows = _buildMenu(screen);
              final error = _loadError;
              if (error == null) return rows;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _MenuError(error: error, onRetry: () => _retry(screen)),
                  Expanded(child: rows),
                ],
              );
            },
          ),
        ),
      ],
    );
    // the menu's own background (Blue Ocean: SAO grey), else as it is
    final background = tc.menuBackground;
    // the system's text scale stays, menu factor × system scale limited
    return m.clampTextScale(background == null
        ? column
        : ColoredBox(color: background, child: column));
  }

  /// Icons and texts of the menu header in the theme's colour; unchanged
  /// without one.
  static Widget _colored(Color? color, Widget child) => color == null
      ? child
      : IconTheme.merge(
          data: IconThemeData(color: color),
          child: DefaultTextStyle.merge(
              style: TextStyle(color: color), child: child));

  Widget _buildMenu(TrytonScreen screen) {
    final rows = <Widget>[_buildFavorites(screen)];
    final childs = screen.currentView?.fieldChilds;
    void add(Iterable<Record> records, int depth) {
      for (final record in records) {
        _ensureLoaded(screen, record);
        // no empty rows for entries that could not be read
        if (record.exception) continue;
        rows.add(_row(screen, record, depth, childs));
        final children = childs != null && record.isLoaded(childs)
            ? record.fieldGetClient(childs)
            : null;
        if (_expanded.contains(record.id) && children is RecordGroup) {
          add(children, depth + 1);
        }
      }
    }

    add(screen.group, 0);
    if (screen.group.isEmpty) {
      rows.add(Padding(
        padding: const EdgeInsets.all(16),
        child: Text(context.l10n.noMenuEntriesFound),
      ));
    }
    return ListView(children: rows);
  }

  Widget _buildFavorites(TrytonScreen screen) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final m = _m;
    final favorites = ref.watch(menuFavoritesProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const ValueKey('menu-favorites'),
          onTap: () => setState(() => _favoritesOpen = !_favoritesOpen),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: m.minTapHeight),
            child: Padding(
            padding: EdgeInsets.fromLTRB(m(8), m(6), m(8), m(6)),
            child: Row(children: [
              Icon(_favoritesOpen ? Icons.arrow_drop_down : Icons.arrow_right,
                  size: m(20), color: TrytonColors.of(context).menuIcon),
              Icon(Icons.star, size: m(16), color: Colors.amber),
              SizedBox(width: m(6)),
              Flexible(
                child: Text(l.favorites,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: m(13), fontWeight: FontWeight.w600)),
              ),
            ]),
          )),
        ),
        if (_favoritesOpen)
          if (favorites.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(m(36), 0, m(8), m(6)),
              child: Text(l.noFavorites,
                  style: TextStyle(fontSize: m(11), color: cs.outline)),
            )
          else
            for (final f in favorites)
              InkWell(
                onTap: () =>
                    openMenuEntry(context, ref, screen.model.name, f[0] as int),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: m.minTapHeight),
                  child: Padding(
                  padding: EdgeInsets.fromLTRB(m(36), m(6), m(8), m(6)),
                  child: Row(children: [
                    TrytonIcon(
                        iconName: f.length > 2 ? '${f[2]}' : null,
                        size: m(16),
                        color: TrytonColors.of(context).menuIcon,
                        fallback: Icons.circle),
                    SizedBox(width: m(8)),
                    Expanded(
                      child: Text('${f[1]}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: m(13))),
                    ),
                  ]),
                )),
              ),
        Divider(height: 1, color: TrytonColors.of(context).menuDivider),
      ],
    );
  }

  Widget _row(TrytonScreen screen, Record record, int depth, String? childs) {
    final cs = Theme.of(context).colorScheme;
    final m = _m;
    // 28 px at factor 1 (was 36 px), at least 44 px on touch
    final rowHeight = m.rowHeight;
    final button = BoxConstraints(minWidth: m(28), minHeight: m(28));
    final l = context.l10n;
    final loaded = record.isLoaded('name');
    final name = loaded ? '${record.values['name'] ?? ''}' : '';
    final icon = record.values['icon'];
    final children = childs != null && record.isLoaded(childs)
        ? record.fieldGetClient(childs)
        : null;
    final hasChildren = children is RecordGroup && children.isNotEmpty;
    final expanded = _expanded.contains(record.id);
    final favorite = record.values['favorite'];
    return InkWell(
      key: ValueKey('menu-${record.id}'),
      // Activation: tree_open; a parent also opens.
      onTap: () {
        if (hasChildren && !expanded) _toggle(record);
        openMenuEntry(context, ref, screen.model.name, record.id);
      },
      child: Padding(
        padding: EdgeInsets.only(left: m(8) + depth * m(16), right: m(4)),
        child: Row(children: [
          // compact rows: 28 px, no 48 px tap targets (desktop)
          SizedBox(
            width: m(28),
            height: rowHeight,
            child: hasChildren
                ? IconButton(
                    padding: EdgeInsets.zero,
                    constraints: button,
                    style: IconButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    icon: Icon(
                        expanded ? Icons.arrow_drop_down : Icons.arrow_right,
                        size: m(20),
                        color: TrytonColors.of(context).menuIcon.withAlpha(180)),
                    tooltip: expanded ? l.collapse : l.expand,
                    onPressed: () => _toggle(record),
                  )
                : null,
          ),
          if (icon is String && icon.isNotEmpty)
            TrytonIcon(
                iconName: icon,
                size: m(18),
                color: TrytonColors.of(context).menuIcon.withAlpha(200),
                fallback: Icons.widgets_outlined)
          else
            Icon(hasChildren ? Icons.folder_outlined : Icons.circle,
                size: hasChildren ? m(18) : m(7), color: TrytonColors.of(context).menuIcon.withAlpha(80)),
          SizedBox(width: m(8)),
          Expanded(
            child: Text(name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: m(13),
                    color: TrytonColors.of(context).menuText,
                    fontWeight: depth == 0 && hasChildren
                        ? FontWeight.w600
                        : FontWeight.normal)),
          ),
          // Favorite star (field `favorite`; null = not possible)
          if (favorite is bool)
            IconButton(
              key: ValueKey('menu-star-${record.id}'),
              padding: EdgeInsets.zero,
              constraints: m.touch
                  ? BoxConstraints(minWidth: m(28), minHeight: rowHeight)
                  : button,
              style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              icon: Icon(favorite ? Icons.star : Icons.star_border,
                  size: m(16), color: favorite ? Colors.amber : cs.outline),
              tooltip: favorite ? l.removeFromFavorites : l.addToFavorites,
              onPressed: () => _toggleFavorite(screen, record),
            ),
        ]),
      ),
    );
  }
}

/// The menu or some of its entries could not be loaded: the message and
/// „Retry“ (nothing is read again by itself).
class _MenuError extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const _MenuError({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final error = this.error;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.error_outline,
            size: 32, color: Theme.of(context).colorScheme.error),
        const SizedBox(height: 6),
        Text(
            // 401: the re-login was cancelled
            error is RpcHttpException && error.statusCode == 401
                ? l.sessionExpired
                : localizeLoginError(loginErrorCode(error), l),
            style: const TextStyle(fontSize: 12),
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        FilledButton.tonal(
          key: const ValueKey('menu-retry'),
          onPressed: onRetry,
          child: Text(l.retry),
        ),
      ]),
    );
  }
}

// ─── Global search (spec 10.1) ────────────────────────────────────────────────

/// Global search (Ctrl/Cmd+K): `ir.model.global_search(text, limit, menu
/// model)` → `[[score, model, model_name, id, rec_name, icon], …]`; menu
/// entries open with `tree_open`, other records as a form tab.
Future<void> showGlobalSearch(BuildContext context, WidgetRef ref) async {
  final menuModel =
      ref.read(menuScreenProvider).value?.model.name ?? 'ir.ui.menu';
  final chosen = await showDialog<List<dynamic>>(
    context: context,
    builder: (_) => _GlobalSearchDialog(menuModel: menuModel),
  );
  if (chosen == null || !context.mounted) return;
  // a pasted tryton:// URL (spec 12.7, E7)
  if (chosen.first == _openUrl) {
    await openTrytonUrl(context, ref, '${chosen[1]}');
    return;
  }
  final model = '${chosen[1]}';
  final id = chosen[3] as int;
  if (model == menuModel) {
    await openMenuEntry(context, ref, model, id);
  } else {
    ref.read(tabsProvider.notifier).openTab(
          title: '${chosen[2]}',
          attributes:
              ScreenAttributes(model, mode: const ['form', 'tree'], resId: id),
        );
  }
}

/// Marker of the result „open this tryton:// URL“.
const _openUrl = '__tryton_url__';

class _GlobalSearchDialog extends ConsumerStatefulWidget {
  final String menuModel;
  const _GlobalSearchDialog({required this.menuModel});

  @override
  ConsumerState<_GlobalSearchDialog> createState() =>
      _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends ConsumerState<_GlobalSearchDialog> {
  Timer? _debounce;
  List<List<dynamic>> _results = const [];
  bool _busy = false;

  /// Results shown at most (SAO `Sao.config.limit` is far larger).
  static const _limit = 50;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// The text is a tryton:// URL: it is opened instead of searched.
  bool _isUrl = false;
  String _text = '';

  void _changed(String text) {
    _debounce?.cancel();
    final isUrl = TrytonUrl.parse(text) != null;
    if (isUrl != _isUrl || isUrl) {
      setState(() {
        _isUrl = isUrl;
        _text = text;
        if (isUrl) _results = const [];
      });
    }
    if (isUrl) return;
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(text));
  }

  Future<void> _search(String text) async {
    if (text.trim().isEmpty) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ref.read(modelServiceProvider).execute<dynamic>(
          'ir.model', 'global_search', [text, _limit, widget.menuModel],
          processException: false);
      if (!mounted) return;
      setState(() => _results = [
            for (final r in (result as List? ?? const []))
              if (r is List && r.length >= 5) r
          ]);
    } catch (_) {
      if (mounted) setState(() => _results = const []);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(l.globalSearch),
      content: SizedBox(
        width: 520,
        height: 400,
        child: Column(children: [
          TextField(
            key: const ValueKey('global-search-text'),
            autofocus: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: l.search,
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            onChanged: _changed,
            onSubmitted: (_) {
              if (_isUrl) {
                Navigator.pop(context, [_openUrl, _text]);
              } else if (_results.isNotEmpty) {
                Navigator.pop(context, _results.first);
              }
            },
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: ListView(children: [
              if (_isUrl)
                ListTile(
                  key: const ValueKey('global-search-open-url'),
                  dense: true,
                  leading: const Icon(Icons.link),
                  title: Text(l.openTrytonUrl),
                  subtitle: Text(_text, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(context, [_openUrl, _text]),
                ),
              for (final r in _results)
                ListTile(
                  dense: true,
                  leading: TrytonIcon(
                      iconName: r.length > 5 ? '${r[5]}' : null,
                      size: 18,
                      color: cs.primary,
                      fallback: Icons.circle),
                  title: Text('${r[4]}'),
                  subtitle: Text('${r[2]}'),
                  onTap: () => Navigator.pop(context, r),
                ),
            ]),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
      ],
    );
  }
}
