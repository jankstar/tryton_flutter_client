// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/icons/tryton_icon.dart';
import 'package:tryton_flutter_client/features/model/model_service.dart';

import '../../features/views/form_harness.dart';

const _svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path d="M0 0h24v24H0z"/></svg>';

/// Icons like SAO's IconFactory: own icons from the assets, module icons
/// from ir.ui.icon (list_icons, read in batches).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeFormRpc rpc;
  // failures to come per method
  final failures = <String, int>{};
  ModelService service() => ModelService(
      rpc: rpc, getContext: () => const {}, getDatabase: () => 'test');
  Object? failing(String method, Object? Function() answer) {
    final n = failures[method] ?? 0;
    if (n > 0) {
      failures[method] = n - 1;
      throw Exception('$method failed');
    }
    return answer();
  }

  setUp(() {
    IconFactory.clear();
    IconFactory.retryDelay = Duration.zero;
    failures.clear();
    rpc = FakeFormRpc({
      'model.ir.ui.icon.list_icons': (_) => failing('list_icons', () => [
            for (var i = 1; i <= 30; i++) [i, 'module-icon-$i']
          ]),
      'model.ir.ui.icon.read': (p) => failing('read', () => [
            for (final id in p[0] as List)
              {'id': id, 'name': 'module-icon-$id', 'icon': _svg}
          ]),
      'model.ir.ui.icon.search_read': (p) => failing('search_read', () {
            final names = ((p[0] as List).single as List)[2] as List;
            return [
              for (final n in names)
                if ('$n'.startsWith('module-icon-'))
                  {'id': 1, 'name': n, 'icon': _svg}
            ];
          }),
    });
    IconFactory.setService(service());
  });
  tearDown(() {
    IconFactory.clear();
    IconFactory.setService(null);
    IconFactory.retryDelay = const Duration(seconds: 2);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  test('own icons come from the assets, not from the server', () async {
    expect(localIcons, contains('tryton-ok'));
    expect(localIcons, contains('tryton-switch'));
    await IconFactory.ensure('tryton-ok');
    expect(isIconCached('tryton-ok'), isTrue);
    expect(rpc.calls, isEmpty);
  });

  test('module icon: list_icons once, read of the icon and its neighbours',
      () async {
    await Future.wait([
      IconFactory.ensure('module-icon-15'),
      IconFactory.ensure('module-icon-15'), // shared
    ]);
    expect(rpc.named('model.ir.ui.icon.list_icons'), hasLength(1));
    final read = rpc.named('model.ir.ui.icon.read').single;
    final ids = read.params[0] as List;
    expect(ids, contains(15));
    expect(ids, hasLength(IconFactory.batch));
    expect(read.params[1], ['name', 'icon']);
    // the neighbours are cached now: no further call
    await IconFactory.ensure('module-icon-16');
    expect(rpc.named('model.ir.ui.icon.read'), hasLength(1));
  });

  test('unknown icon: null, Material fallback, no repeated requests',
      () async {
    await IconFactory.ensure('nope');
    expect(isIconCached('nope'), isTrue);
    expect(rpc.named('model.ir.ui.icon.read'), isEmpty);
    final calls = rpc.calls.length;
    await IconFactory.ensure('nope');
    await preloadIconSvgs(service(), {'nope'});
    expect(rpc.calls, hasLength(calls));
  });

  test('list_icons fails: nothing cached, the next demand loads',
      () async {
    failures['list_icons'] = 2;
    await IconFactory.loadIcons(); // start sequence
    await IconFactory.ensure('module-icon-4');
    expect(isIconCached('module-icon-4'), isFalse,
        reason: 'not marked as missing');
    expect(rpc.named('model.ir.ui.icon.list_icons'), hasLength(2));
    await IconFactory.ensure('module-icon-4');
    expect(rpc.named('model.ir.ui.icon.list_icons'), hasLength(3));
    expect(isIconCached('module-icon-4'), isTrue);
    expect(isIconSvg('module-icon-4'), isTrue);
  });

  test('a failing list_icons is not repeated before retryDelay', () async {
    IconFactory.retryDelay = const Duration(minutes: 1);
    failures['list_icons'] = 5;
    await Future.wait([
      for (var i = 1; i <= 8; i++) IconFactory.ensure('module-icon-$i')
    ]);
    await IconFactory.ensure('module-icon-1');
    expect(rpc.named('model.ir.ui.icon.list_icons'), hasLength(1),
        reason: 'shared, then paused');
    expect(isIconCached('module-icon-1'), isFalse);
  });

  test('read fails: no lasting fallback, a later demand loads', () async {
    failures['read'] = 1;
    await IconFactory.ensure('module-icon-7');
    expect(isIconCached('module-icon-7'), isFalse);
    await IconFactory.ensure('module-icon-7');
    expect(isIconSvg('module-icon-7'), isTrue);
  });

  test('search_read of the preload fails: a later preload loads', () async {
    failures['search_read'] = 1;
    await preloadIconSvgs(service(), {'module-icon-1', 'module-icon-2'});
    expect(isIconCached('module-icon-1'), isFalse);
    await preloadIconSvgs(service(), {'module-icon-1', 'module-icon-2'});
    expect(isIconSvg('module-icon-1'), isTrue);
    expect(isIconSvg('module-icon-2'), isTrue);
    expect(rpc.named('model.ir.ui.icon.search_read'), hasLength(2));
  });

  test('a load of the logged out session writes nothing', () async {
    final load = IconFactory.ensure('module-icon-9');
    IconFactory.clear(); // logout while the read runs
    IconFactory.setService(null);
    await load;
    expect(isIconCached('module-icon-9'), isFalse);
  });

  testWidgets('TrytonIcon loads module and own icons and shows the SVG',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Row(children: [
        TrytonIcon(iconName: 'module-icon-3', fallback: Icons.play_arrow),
        TrytonIcon(iconName: 'tryton-ok', fallback: Icons.play_arrow),
      ]),
    ));
    expect(find.byType(SvgPicture), findsNothing, reason: 'still loading');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.byType(SvgPicture), findsNWidgets(2));
    expect(find.byIcon(Icons.play_arrow), findsNothing);
  });

  testWidgets('drawn before setService: the SVG appears once the service '
      'is set', (tester) async {
    IconFactory.clear();
    IconFactory.setService(null);
    await tester.pumpWidget(const MaterialApp(
      home: TrytonIcon(iconName: 'module-icon-5', fallback: Icons.play_arrow),
    ));
    await settle(tester);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(isIconCached('module-icon-5'), isFalse,
        reason: 'no service is not „no icon“');
    expect(rpc.calls, isEmpty);

    IconFactory.setService(service());
    await settle(tester);
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('logout and login while the icon is shown (the menu keeps '
      'its rows for a frame): the SVG of the new session', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: TrytonIcon(iconName: 'module-icon-5', fallback: Icons.play_arrow),
    ));
    await settle(tester);
    expect(find.byType(SvgPicture), findsOneWidget);
    // logout (SessionBootstrap.clear), the row is built once more
    IconFactory.clear();
    IconFactory.setService(null);
    await tester.pumpWidget(const MaterialApp(
      home: Center(
          child: TrytonIcon(
              iconName: 'module-icon-5', fallback: Icons.play_arrow)),
    ));
    await settle(tester);
    expect(isIconCached('module-icon-5'), isFalse);
    // login
    IconFactory.setService(service());
    await IconFactory.loadIcons();
    await settle(tester);
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('a failed load: the icon is drawn when it arrives later '
      '(another load fills the cache)', (tester) async {
    failures['read'] = 1;
    await tester.pumpWidget(const MaterialApp(
      home: TrytonIcon(iconName: 'module-icon-20', fallback: Icons.play_arrow),
    ));
    await settle(tester);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await tester.runAsync(
        () => preloadIconSvgs(service(), {'module-icon-20'}));
    await settle(tester);
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('menu icons: rows drawn while the preload runs share its one '
      'search_read (T6)', (tester) async {
    final names = {for (var i = 1; i <= 12; i++) 'module-icon-$i'};
    late Future<void> preload;
    await tester.runAsync(() async {
      preload = preloadIconSvgs(service(), names);
    });
    await tester.pumpWidget(MaterialApp(
      home: Column(children: [
        for (final n in names) TrytonIcon(iconName: n, size: 16),
      ]),
    ));
    await tester.runAsync(() => preload);
    await settle(tester);
    expect(find.byType(SvgPicture), findsNWidgets(names.length));
    expect(rpc.named('model.ir.ui.icon.search_read'), hasLength(1));
    expect(rpc.named('model.ir.ui.icon.read'), isEmpty);
    expect(rpc.named('model.ir.ui.icon.list_icons'), isEmpty);
  });
}

bool isIconSvg(String name) =>
    isIconCached(name) &&
    (IconFactory.debugSvg(name)?.contains('<svg') ?? false);
