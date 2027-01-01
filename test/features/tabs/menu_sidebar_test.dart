import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryton_flutter_client/core/rpc/rpc_exceptions.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/auth/user_preferences_provider.dart';
import 'package:tryton_flutter_client/features/model/model_service.dart';
import 'package:tryton_flutter_client/features/shell/tab_manager.dart';
import 'package:tryton_flutter_client/features/tabs/menu_scale.dart';
import 'package:tryton_flutter_client/features/tabs/menu_sidebar.dart';
import 'package:tryton_flutter_client/features/tabs/user_chip.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

import '../views/form_harness.dart';

/// Menu of `pyson_menu` (F1) with favorites (F2), opened by `tree_open`.
void main() {
  // pyson_menu of trytond 8.0 (get_preferences(false), shortened).
  final pysonMenu = jsonEncode({
    'type': 'ir.action.act_window',
    'res_model': 'ir.ui.menu',
    'views': [
      [3, 'tree']
    ],
    'pyson_domain': jsonEncode([
      ['parent', '=', null]
    ]),
    'pyson_order': jsonEncode([
      ['sequence', 'ASC NULLS LAST'],
      ['id', null]
    ]),
    'pyson_context': '{}',
    'limit': null,
  });
  final menu = {
    1: {'name': 'Parties', 'childs': <int>[], 'favorite': false},
    2: {'name': 'Sales', 'childs': [21], 'favorite': true},
    21: {'name': 'Orders', 'childs': <int>[], 'favorite': false},
  };

  FakeFormRpc server() => FakeFormRpc({
        'model.ir.ui.menu.fields_view_get': (_) => {
              'type': 'tree',
              'view_id': 3,
              'field_childs': 'childs',
              'arch': '<tree keyword_open="1" tree_state="1">'
                  '<field name="name"/><field name="icon"/>'
                  '<field name="favorite" tree_invisible="1"/></tree>',
              'fields': {
                'name': {'type': 'char', 'string': 'Menu'},
                'icon': {'type': 'char', 'string': 'Icon'},
                'favorite': {'type': 'boolean', 'string': 'Favorite'},
                'childs': {
                  'type': 'one2many',
                  'string': 'Children',
                  'relation': 'ir.ui.menu',
                  'relation_field': 'parent',
                },
              },
            },
        'model.ir.ui.menu.search': (_) => [1, 2],
        'model.ir.ui.menu.read': (p) => [
              for (final id in p[0] as List)
                {
                  'id': id,
                  ...menu[id]!,
                  'icon': null,
                  '_timestamp': '1',
                }
            ],
        'model.ir.ui.menu.favorite.get': (_) => [
              [2, 'Sales', 'tryton-sale']
            ],
        'model.ir.ui.menu.favorite.set': (_) => null,
        'model.ir.action.keyword.get_keyword': (p) => [
              {
                'type': 'ir.action.act_window',
                'name': 'Parties',
                'res_model': 'party.party',
                'domains': const [],
              }
            ],
      });

  Future<ProviderContainer> pumpMenu(WidgetTester tester, FakeFormRpc rpc,
      {Map<String, Object> prefs = const {},
      Size size = const Size(400, 900),
      double textScale = 1}) async {
    SharedPreferences.setMockInitialValues(prefs);
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final svc = ModelService(
        rpc: rpc,
        getContext: () => {'language': 'en'},
        getDatabase: () => 'test');
    final container = ProviderContainer(overrides: [
      rpcClientProvider.overrideWithValue(rpc),
      modelServiceProvider.overrideWithValue(svc),
    ]);
    addTearDown(container.dispose);
    container.read(preferencesProvider.notifier).state = {
      'pyson_menu': pysonMenu
    };
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: MenuSidebar()),
      ),
    ));
    await pumpFrames(tester);
    return container;
  }

  testWidgets('menu tree of pyson_menu; entry → tree_open → tab',
      (tester) async {
    final rpc = server();
    final container = await pumpMenu(tester, rpc);

    // The action's view, domain and order, no limit; no own search_read.
    final view = rpc.named('model.ir.ui.menu.fields_view_get').single;
    expect(view.params, [3, 'tree']);
    final search = rpc.named('model.ir.ui.menu.search').single;
    expect(search.params[0], [
      ['parent', '=', null]
    ]);
    expect(search.params[2], isNull, reason: 'no limit');
    expect(search.params[3], [
      ['sequence', 'ASC NULLS LAST'],
      ['id', null]
    ]);
    expect(rpc.named('model.ir.ui.menu.search_read'), isEmpty);

    expect(find.text('Parties'), findsOneWidget);
    // Favorites on top (and the entry itself in the tree).
    expect(find.text('Sales'), findsNWidgets(2));
    expect(find.text('Orders'), findsNothing, reason: 'collapsed');

    await tester.tap(find.byKey(const ValueKey('menu-1')));
    await pumpFrames(tester);
    final keyword = rpc.named('model.ir.action.keyword.get_keyword').single;
    expect(keyword.params, [
      'tree_open',
      ['ir.ui.menu', 1]
    ]);
    final tabs = container.read(tabsProvider).tabs;
    expect(tabs.single.title, 'Parties', reason: 'without ids: no suffix');
    expect(tabs.single.attributes.model, 'party.party');

    // A parent expands (and is remembered) and opens its action, too.
    await tester.tap(find.byKey(const ValueKey('menu-2')));
    await pumpFrames(tester);
    expect(find.text('Orders'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(prefs.getKeys().single), ['2']);
  });

  testWidgets('star → ir.ui.menu.favorite.set', (tester) async {
    final rpc = server();
    await pumpMenu(tester, rpc);
    expect(find.byKey(const ValueKey('menu-star-1')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('menu-star-1')));
    await pumpFrames(tester);
    expect(rpc.named('model.ir.ui.menu.favorite.set').single.params, [1]);
    expect(
        tester
            .widget<Icon>(find.descendant(
                of: find.byKey(const ValueKey('menu-star-1')),
                matching: find.byType(Icon)))
            .icon,
        Icons.star);
    // favorites loaded again
    expect(rpc.named('model.ir.ui.menu.favorite.get'), hasLength(2));
  });

  testWidgets('compact rows: 28 px also with the favorite star (desktop)',
      (tester) async {
    final rpc = server();
    await pumpMenu(tester, rpc);
    expect(tester.getSize(find.byKey(const ValueKey('menu-1'))).height, 28);
  }, variant: TargetPlatformVariant.desktop());

  // ── Menu size (local setting tryton_menu_scale) ─────────────────────────

  double rowHeight(WidgetTester tester, int id) =>
      tester.getSize(find.byKey(ValueKey('menu-$id'))).height;
  double? fontSize(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.fontSize;
  double? iconSize(WidgetTester tester, int id, IconData icon) => tester
      .widget<Icon>(find.descendant(
          of: find.byKey(ValueKey('menu-$id')), matching: find.byIcon(icon)))
      .size;

  testWidgets('„Normal“ looks as before: 28 px rows, 13 px text, the icon '
      'sizes and the 40 px header of the menu', (tester) async {
    await pumpMenu(tester, server(),
        prefs: {MenuScaleNotifier.prefKey: 'normal'});
    expect(rowHeight(tester, 1), 28);
    expect(fontSize(tester, 'Parties'), 13);
    expect(iconSize(tester, 1, Icons.circle), 7);
    expect(iconSize(tester, 2, Icons.folder_outlined), 18);
    expect(iconSize(tester, 2, Icons.arrow_right), 20);
    expect(iconSize(tester, 1, Icons.star_border), 16);
    expect(tester.getSize(find.byKey(const ValueKey('menu-header'))).height,
        40);
    expect(tester.getSize(find.byKey(const ValueKey('menu-favorites'))).height,
        greaterThan(28));
  }, variant: TargetPlatformVariant.desktop());

  for (final scale in [UiScale.small, UiScale.large, UiScale.xlarge]) {
    testWidgets('${scale.name}: icons, texts and rows × ${scale.factor(TargetPlatform.macOS)}',
        (tester) async {
      final f = scale.factor(TargetPlatform.macOS);
      await pumpMenu(tester, server(),
          prefs: {MenuScaleNotifier.prefKey: scale.name});
      expect(rowHeight(tester, 1), closeTo(28 * f, 0.01));
      expect(fontSize(tester, 'Parties'), closeTo(13 * f, 0.01));
      expect(fontSize(tester, 'Favorites'), closeTo(13 * f, 0.01));
      expect(iconSize(tester, 2, Icons.folder_outlined), closeTo(18 * f, 0.01));
      expect(iconSize(tester, 2, Icons.arrow_right), closeTo(20 * f, 0.01));
      expect(iconSize(tester, 1, Icons.star_border), closeTo(16 * f, 0.01));
      expect(
          tester.getSize(find.byKey(const ValueKey('menu-header'))).height,
          closeTo(40 * f, 0.01));
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }

  testWidgets('expanded entries are indented by 16 px × factor per level',
      (tester) async {
    for (final (scale, f) in [('normal', 1.0), ('xlarge', 1.5)]) {
      await pumpMenu(tester, server(),
          prefs: {MenuScaleNotifier.prefKey: scale});
      await tester.tap(find.descendant(
          of: find.byKey(const ValueKey('menu-2')),
          matching: find.byIcon(Icons.arrow_right)));
      await pumpFrames(tester);
      expect(
          tester.getTopLeft(find.text('Orders')).dx -
              tester.getTopLeft(find.text('Parties')).dx,
          closeTo(16 * f, 0.01));
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('automatic: large on touch platforms, normal on the desktop',
      (tester) async {
    await pumpMenu(tester, server());
    final touch = isTouchPlatform(defaultTargetPlatform);
    expect(fontSize(tester, 'Parties'), touch ? closeTo(16.25, 0.01) : 13);
    expect(rowHeight(tester, 1), touch ? 44 : 28);
  }, variant: TargetPlatformVariant.all());

  testWidgets('touch: rows, favorites and header buttons at least 44 px, '
      'also „Small“', (tester) async {
    for (final scale in ['small', 'normal']) {
      await pumpMenu(tester, server(),
          prefs: {MenuScaleNotifier.prefKey: scale});
      expect(rowHeight(tester, 1), 44);
      expect(rowHeight(tester, 2), 44);
      expect(
          tester.getSize(find.byKey(const ValueKey('menu-favorites'))).height,
          greaterThanOrEqualTo(44));
      expect(
          tester.getSize(find.byKey(const ValueKey('global-search'))).height,
          greaterThanOrEqualTo(44));
      expect(
          tester.getSize(find.byKey(const ValueKey('menu-star-1'))).height,
          44);
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: const TargetPlatformVariant(
      {TargetPlatform.iOS, TargetPlatform.android}));

  testWidgets('the system text scale stays, limited to 2 × in all, without '
      'overflow', (tester) async {
    await pumpMenu(tester, server(),
        prefs: {MenuScaleNotifier.prefKey: 'xlarge'}, textScale: 3);
    final scaler = MediaQuery.textScalerOf(tester.element(find.text('Parties')));
    expect(scaler.scale(1) * 1.5, closeTo(2, 0.01));
    expect(rowHeight(tester, 1), 42);
    expect(tester.getSize(find.text('Parties')).height,
        lessThanOrEqualTo(rowHeight(tester, 1)));
    expect(tester.takeException(), isNull);

    await pumpMenu(tester, server(),
        prefs: {MenuScaleNotifier.prefKey: 'normal'}, textScale: 1.3);
    expect(
        MediaQuery.textScalerOf(tester.element(find.text('Parties'))).scale(1),
        closeTo(1.3, 0.01));
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('„Appearance…“: the menu changes at once, the size is saved '
      'when the dialog closes', (tester) async {
    final container = await pumpMenu(tester, server(),
        size: const Size(1200, 900));
    expect(rowHeight(tester, 1), 28);
    final dialog =
        showAppearanceDialog(tester.element(find.byType(MenuSidebar)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu-scale')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-blueOcean')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('menu-scale-xlarge')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('menu-scale-xlarge')));
    await tester.pumpAndSettle();
    expect(container.read(menuScaleProvider), UiScale.xlarge);
    expect(rowHeight(tester, 1), 42, reason: 'live preview behind the dialog');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(MenuScaleNotifier.prefKey), isNull,
        reason: 'saved when the dialog closes');

    await tester.tap(find.byKey(const ValueKey('appearance-close')));
    await tester.pumpAndSettle();
    await dialog;
    expect(prefs.getString(MenuScaleNotifier.prefKey), 'xlarge');
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a rebuild (language) keeps the previous menu until the new '
      'one is there', (tester) async {
    Completer<void>? gate;
    final rpc = server();
    final search = rpc.handlers['model.ir.ui.menu.search']!;
    rpc.handlers['model.ir.ui.menu.search'] = (p) async {
      await gate?.future;
      return search(p);
    };
    final container = await pumpMenu(tester, rpc);
    expect(find.text('Parties'), findsOneWidget);

    gate = Completer<void>();
    container.read(preferencesProvider.notifier).state = {
      'pyson_menu': pysonMenu,
      'language': 'de',
    };
    await pumpFrames(tester);
    expect(rpc.named('model.ir.ui.menu.search'), hasLength(2));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Parties'), findsOneWidget, reason: 'the old menu');

    gate.complete();
    await pumpFrames(tester);
    expect(find.text('Parties'), findsOneWidget, reason: 'the new menu');
    expect(rpc.named('model.ir.ui.menu.read'), hasLength(2));
  });

  // ── Loading errors (T11 R3) ────────────────────────────────────────────

  final retry = find.byKey(const ValueKey('menu-retry'));

  testWidgets('rows cannot be loaded: one call, the message and „Retry“; '
      'another call only on the click', (tester) async {
    final rpc = server();
    final read = rpc.handlers['model.ir.ui.menu.read']!;
    Object? error = const RpcConnectException('refused');
    rpc.handlers['model.ir.ui.menu.read'] =
        (p) => error == null ? read(p) : throw error;
    await pumpMenu(tester, rpc);
    final en = lookupAppLocalizations(const Locale('en'));
    expect(rpc.named('model.ir.ui.menu.read'), hasLength(1));
    expect(find.text(en.serverUnreachable), findsOneWidget);

    // still failing, now with 403: its own message
    error = const RpcHttpException(403, 'Forbidden');
    await tester.tap(retry);
    await pumpFrames(tester);
    expect(rpc.named('model.ir.ui.menu.read'), hasLength(2));
    expect(find.text(en.serverForbidden), findsOneWidget);
    expect(find.text(en.serverUnreachable), findsNothing);

    error = null;
    await tester.tap(retry);
    await pumpFrames(tester);
    expect(rpc.named('model.ir.ui.menu.read'), hasLength(3));
    expect(retry, findsNothing);
    expect(find.text('Parties'), findsOneWidget);
  });

  testWidgets('an entry missing in the answer is asked for once, not in '
      'every frame', (tester) async {
    final rpc = server();
    final read = rpc.handlers['model.ir.ui.menu.read']!;
    rpc.handlers['model.ir.ui.menu.read'] = (p) => [
          for (final r in read(p) as List)
            if (r['id'] != 1) r
        ];
    await pumpMenu(tester, rpc);
    expect(rpc.named('model.ir.ui.menu.read'), hasLength(1));
    expect(find.text('Sales'), findsNWidgets(2));
  });

  testWidgets('children cannot be loaded: the loaded entries stay, the '
      'message above', (tester) async {
    final rpc = server();
    final read = rpc.handlers['model.ir.ui.menu.read']!;
    var fail = true;
    rpc.handlers['model.ir.ui.menu.read'] = (p) =>
        fail && (p[0] as List).contains(21)
            ? throw const RpcConnectionLostException('closed')
            : read(p);
    await pumpMenu(tester, rpc);
    await tester.tap(find.byKey(const ValueKey('menu-2')));
    await pumpFrames(tester);
    expect(rpc.named('model.ir.ui.menu.read'), hasLength(2));
    expect(retry, findsOneWidget);
    expect(find.text('Parties'), findsOneWidget);
    fail = false;
    await tester.tap(retry);
    await pumpFrames(tester);
    expect(retry, findsNothing);
    expect(find.text('Orders'), findsOneWidget);
  });

  testWidgets('the menu itself fails (search): the message instead of the '
      'exception; „Reload menu“ and „Retry“ ask again', (tester) async {
    final rpc = server();
    final search = rpc.handlers['model.ir.ui.menu.search']!;
    var fail = true;
    rpc.handlers['model.ir.ui.menu.search'] = (p) =>
        fail ? throw const RpcConnectException('refused') : search(p);
    await pumpMenu(tester, rpc);
    final en = lookupAppLocalizations(const Locale('en'));
    expect(rpc.named('model.ir.ui.menu.search'), hasLength(1));
    expect(find.text(en.serverUnreachable), findsOneWidget);
    expect(find.textContaining('RpcConnectException'), findsNothing);
    await tester.tap(find.byIcon(Icons.refresh));
    await pumpFrames(tester);
    expect(rpc.named('model.ir.ui.menu.search'), hasLength(2));
    fail = false;
    await tester.tap(retry);
    await pumpFrames(tester);
    expect(find.text('Parties'), findsOneWidget);
  });

  testWidgets('after an error „Reload menu“ loads the menu anew',
      (tester) async {
    final rpc = server();
    final read = rpc.handlers['model.ir.ui.menu.read']!;
    var fail = true;
    rpc.handlers['model.ir.ui.menu.read'] =
        (p) => fail ? throw const RpcConnectException('refused') : read(p);
    await pumpMenu(tester, rpc);
    fail = false;
    await tester.tap(find.byIcon(Icons.refresh));
    await pumpFrames(tester);
    expect(retry, findsNothing);
    expect(find.text('Parties'), findsOneWidget);
  });
}
