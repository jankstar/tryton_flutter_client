// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/model/model.dart' show FloatField;
import 'package:tryton_flutter_client/core/rpc/rpc_client.dart';
import 'package:tryton_flutter_client/features/auth/auth_provider.dart';
import 'package:tryton_flutter_client/features/auth/user_preferences_provider.dart';
import 'package:tryton_flutter_client/features/model/metadata_service.dart';
import 'package:tryton_flutter_client/features/model/model_service.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';
import 'package:tryton_flutter_client/features/views/embedded_tree_widget.dart'
    show clearEmbeddedViewCache;
import 'package:tryton_flutter_client/features/views/record_field_widgets.dart'
    show clearMany2OneSelectionCache;
import 'package:tryton_flutter_client/features/views/screen_widget.dart';
import 'package:tryton_flutter_client/features/views/text_area.dart'
    show TextAreaHeights;
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

/// One recorded RPC call of the form (`model.X.method`, params without the
/// trailing context).
class FormCall {
  final String method;
  final List<dynamic> params;
  final Map<String, dynamic> context;
  FormCall(this.method, this.params, this.context);

  @override
  String toString() => '$method$params';
}

/// RpcClient fake for widget tests: answers with [handlers] (key
/// `model.X.method`), unknown calls give null.
class FakeFormRpc extends RpcClient {
  FakeFormRpc(this.handlers) : super(baseUrl: 'http://localhost');
  final Map<String, Object? Function(List<dynamic> params)> handlers;
  final calls = <FormCall>[];

  List<FormCall> named(String method) =>
      [for (final c in calls) if (c.method == method) c];

  @override
  Future<dynamic> call(String database, String method, List<dynamic> params,
      {bool reAuth = true}) async {
    final args = params.isEmpty ? <dynamic>[] : params.sublist(0, params.length - 1);
    final context = params.isEmpty || params.last is! Map
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(params.last as Map);
    calls.add(FormCall(method, args, context));
    final handler = handlers[method];
    return handler == null ? null : handler(args);
  }
}

/// `fields_view_get` answer for a form.
Map<String, dynamic> formView(String arch, Map<String, dynamic> fields) =>
    {'arch': arch, 'fields': fields, 'view_id': 1, 'type': 'form'};

/// Pumps a form screen (only the form view) of [model] on [rpc]: the
/// record [recordId] or, if negative, a new record (English texts).
Future<void> pumpForm(WidgetTester tester, FakeFormRpc rpc,
        {required String model,
        required int recordId,
        bool settle = true,
        bool metadata = false,
        Map<String, dynamic>? preferences,
        Map<String, dynamic> context = const {},
        Size size = const Size(1400, 1000),
        ThemeData? theme}) =>
    pumpScreen(
        tester,
        rpc,
        ScreenAttributes(model,
            mode: const ['form'],
            resId: recordId < 0 ? null : recordId,
            context: context),
        settle: settle,
        metadata: metadata,
        preferences: preferences,
        size: size,
        theme: theme);

/// Pumps a [ScreenWidget] with [attributes] on [rpc] (English texts).
Future<void> pumpScreen(
        WidgetTester tester, FakeFormRpc rpc, ScreenAttributes attributes,
        {bool settle = true,
        bool metadata = false,
        Map<String, dynamic>? preferences,
        Size size = const Size(1400, 1000),
        ThemeData? theme}) =>
    pumpApp(tester, rpc, ScreenWidget(attributes: attributes, title: 'Form'),
        settle: settle,
        metadata: metadata,
        preferences: preferences,
        size: size,
        theme: theme);

/// Pumps [home] in the app setup of the tests (providers on [rpc],
/// English texts); [boundary]: a RepaintBoundary around the whole app
/// (screenshots with dialogs).
Future<void> pumpApp(WidgetTester tester, FakeFormRpc rpc, Widget home,
    {bool settle = true,
    bool metadata = false,
    Map<String, dynamic>? preferences,
    Size size = const Size(1400, 1000),
    List<Override> overrides = const [],
    ThemeData? theme,
    GlobalKey? boundary}) async {
  // digits/symbols are cached per session
  FloatField.clearCaches();
  clearMany2OneSelectionCache();
  TextAreaHeights.instance.clear();
  clearEmbeddedViewCache();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final svc = ModelService(
      rpc: rpc,
      getContext: () => {'language': 'en'},
      getDatabase: () => 'test');
  // Access rights etc. from the fake server (ir.model.list_models, …).
  if (metadata) {
    // Like the start sequence (3.2): model list, history, …
    await tester.runAsync(() => (svc.metadata = MetadataService(svc)).load());
  }
  await tester.pumpWidget(ProviderScope(
    overrides: [
      rpcClientProvider.overrideWithValue(rpc),
      modelServiceProvider.overrideWithValue(svc),
      if (preferences != null)
        preferencesProvider.overrideWith((ref) => preferences),
      ...overrides,
    ],
    child: MaterialApp(
      theme: theme,
      locale: const Locale('en'),
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: boundary == null
          ? null
          : (_, child) => RepaintBoundary(key: boundary, child: child),
      home: home,
    ),
  ));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await pumpFrames(tester);
  }
}

/// Fixed number of frames instead of pumpAndSettle (the embedded table's
/// always-visible scrollbar keeps scheduling frames in tests).
Future<void> pumpFrames(WidgetTester tester, [int count = 30]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The TextField of the form field labelled [label]: the floating label
/// in the field (also `label *` of a required field, narrow windows) or
/// the label cell `label:` before it (wide windows, spec 9.2.2) – then
/// the nearest TextField right of the label on its line.
Finder textFieldOf(String label) {
  final inField = find.ancestor(
      of: find.byWidgetPredicate((w) =>
          (w is Text && w.data == label) ||
          (w is RichText && w.text.toPlainText() == '$label *')),
      matching: find.byType(TextField));
  Rect rectOf(Element e) {
    final box = e.renderObject! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Element? beside() {
    final labels =
        find.byWidgetPredicate((w) => w is Text && w.data == '$label:').evaluate();
    if (labels.isEmpty) return null;
    final l = rectOf(labels.first);
    Element? best;
    var distance = double.infinity;
    for (final e in find.byType(TextField).evaluate()) {
      final r = rectOf(e);
      final sameLine = r.top < l.bottom + 8 && r.bottom > l.top - 8;
      if (!sameLine || r.left < l.right - 2) continue;
      final d = r.left - l.right;
      if (d < distance) {
        distance = d;
        best = e;
      }
    }
    return best;
  }

  return find
      .byElementPredicate((e) =>
          e.widget is TextField &&
          (inField.evaluate().contains(e) || identical(beside(), e)))
      .first;
}
