// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/features/actions/url_opener.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/model/metadata_service.dart';
import 'package:tryton_flutter_client/features/model/model_service.dart';
import 'package:tryton_flutter_client/features/shell/tab_manager.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

import '../views/form_harness.dart';

/// M15 (Python 8.2 `Main._open_url`): a `model` URL without `name` opens
/// its tab with the model's name (MODELNAME), with a name that name.
void main() {
  Future<ProviderContainer> pump(WidgetTester tester) async {
    final rpc = FakeFormRpc({
      'model.ir.model.get_names': (_) => {'party.party': 'Party'},
    });
    final svc = ModelService(
        rpc: rpc,
        getContext: () => {'language': 'en'},
        getDatabase: () => 'tryton');
    svc.metadata = MetadataService(svc);
    final container = ProviderContainer(overrides: [
      rpcClientProvider.overrideWithValue(rpc),
      modelServiceProvider.overrideWithValue(svc),
    ]);
    addTearDown(container.dispose);
    container.read(sessionProvider).database = 'tryton';
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Consumer(builder: (context, ref, _) {
          return Scaffold(
            body: Column(children: [
              for (final (key, url) in [
                ('no-name', 'tryton://localhost/tryton/model/party.party'),
                ('named',
                    'tryton://localhost/tryton/model/sale.sale;name=%22Customers%22'),
              ])
                TextButton(
                  key: ValueKey(key),
                  onPressed: () => openTrytonUrl(context, ref, url),
                  child: Text(key),
                ),
            ]),
          );
        }),
      ),
    ));
    return container;
  }

  testWidgets('without name the model name, with name the name',
      (tester) async {
    final container = await pump(tester);
    await tester.tap(find.byKey(const ValueKey('no-name')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('named')));
    await tester.pumpAndSettle();
    final tabs = container.read(tabsProvider).tabs;
    expect([for (final t in tabs) t.title], ['Party', 'Customers']);
    expect(tabs.first.attributes.model, 'party.party');
  });
}
