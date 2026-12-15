// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/wizard/wizard.dart';
import 'package:tryton_flutter_client/features/views/wizard_widget.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

import '../../core/model/fake_rpc.dart';

/// Wizard dialog (spec 13): view with buttons, Escape = end-state button.
void main() {
  testWidgets('dialog shows the view; Escape runs the end state', (tester) async {
    final calls = <String>[];
    TrytonWizard wizard() => TrytonWizard(
          action: 'test.wiz',
          name: 'Check',
          session: fakeSession(FakeRpc()),
          rpc: (method, params, {context}) async {
            calls.add(method.split('.').last);
            return switch (method.split('.').last) {
              'create' => [1, 'start', 'end'],
              'execute' => {
                  'view': {
                    'fields_view': {
                      'model': 'test.wiz.start',
                      'type': 'form',
                      'arch': '<form><label name="name"/><field name="name"/></form>',
                      'fields': {
                        'name': {'type': 'char', 'string': 'Name'}
                      },
                    },
                    'buttons': [
                      {'state': 'end', 'string': 'Cancel'},
                      {'state': 'go', 'string': 'Go', 'default': true},
                    ],
                    'defaults': {'name': 'X'},
                    'values': <String, dynamic>{},
                    'state': 'start',
                  }
                },
              _ => null,
            };
          },
        );

    late TrytonWizard w;
    var finished = false;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              w = wizard();
              await runWizardDialog(context, w);
              finished = true;
            },
            child: const Text('Start'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('Check'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Go'), findsOneWidget,
        reason: 'default button is primary');
    expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget,
        reason: 'end-state button is a link');
    expect(find.text('X'), findsOneWidget, reason: 'defaults');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(calls, ['create', 'execute', 'delete']);
    expect(find.text('Check'), findsNothing, reason: 'dialog closed');
    expect(finished, isTrue);
    expect(w.done, isTrue);
  });

  testWidgets('dialog by its content: the question icon takes its size, '
      'the date beside a long label its natural width', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // like account_payment's "Create Direct Debit"
    final w = TrytonWizard(
      action: 'test.wiz',
      name: 'Create Direct Debit',
      session: fakeSession(FakeRpc()),
      rpc: (method, params, {context}) async => switch (method.split('.').last) {
        'create' => [1, 'start', 'end'],
        'execute' => {
            'view': {
              'fields_view': {
                'model': 'test.wiz.start',
                'type': 'form',
                'arch': '<form col="2">'
                    '<image name="tryton-question" xexpand="0" xfill="0"/>'
                    '<group col="2" xexpand="1" id="create_date">'
                    '<label string="Create Direct Debit for date" id="create"/>'
                    '<field name="date"/></group></form>',
                'fields': {
                  'date': {'type': 'date', 'string': 'Date', 'required': true},
                },
              },
              'buttons': [
                {'state': 'end', 'string': 'Cancel'},
                {'state': 'create_', 'string': 'Create', 'default': true},
              ],
              'state': 'start',
            }
          },
        _ => null,
      },
    );
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => runWizardDialog(context, w),
            child: const Text('Start'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    final date = tester.getSize(find.byType(InputDecorator).first);
    expect(date.width, greaterThanOrEqualTo(150), reason: 'not squeezed');
    final dialog = tester.getRect(find
        .descendant(of: find.byType(Dialog), matching: find.byType(Material))
        .first);
    final label =
        tester.getRect(find.textContaining('Create Direct Debit for date'));
    expect(label.left - dialog.left, lessThan(150),
        reason: 'the icon takes only its size');
    expect(dialog.width, inInclusiveRange(480, 960));
    expect(tester.takeException(), isNull);
  });

  testWidgets('unused grid columns collapse: group in <form col="10">',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // Like real_estate.billing_unit.start: groups without colspan.
    final w = TrytonWizard(
      action: 'test.wiz',
      name: 'Run',
      session: fakeSession(FakeRpc()),
      rpc: (method, params, {context}) async => switch (method.split('.').last) {
        'create' => [1, 'start', 'end'],
        'execute' => {
            'view': {
              'fields_view': {
                'model': 'test.wiz.start',
                'type': 'form',
                'arch': '<form col="10"><group col="4" id="g" string="Selected">'
                    '<label name="company"/><field name="company" colspan="1"/>'
                    '</group><newline/><group col="4" id="g2" string="Run">'
                    '<label name="date"/><field name="date"/></group></form>',
                'fields': {
                  'company': {'type': 'char', 'string': 'Company'},
                  'date': {'type': 'date', 'string': 'Date'},
                },
              },
              'buttons': [
                {'state': 'end', 'string': 'Cancel'}
              ],
              'state': 'start',
            }
          },
        _ => null,
      },
    );
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => runWizardDialog(context, w),
            child: const Text('Start'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    final dialog = tester.getSize(find
        .descendant(of: find.byType(Dialog), matching: find.byType(Material))
        .first);
    final widths = [
      for (final e in find.byType(InputDecorator).evaluate())
        (e.renderObject as RenderBox).size.width
    ]..sort();
    expect(widths, hasLength(2));
    // (the label cell `Company:` stands before the field, spec 9.2.2)
    expect(widths.last, greaterThan(dialog.width * 0.6),
        reason: 'char: not 1/10 of the width');
    // the date keeps its natural width (spec 9.2.2), not a tenth either
    expect(widths.first, inInclusiveRange(120, 250));
  });

  testWidgets('M20: the buttons follow their states on the record '
      '(invisible, readonly; Enter respects them)', (tester) async {
    final calls = <String>[];
    // like ir.module.activate_upgrade: OK readonly while `modules` is empty
    const notModules = '{"readonly": {"__class__": "Not", "v": '
        '{"__class__": "Eval", "v": "modules", "d": ""}}}';
    final w = TrytonWizard(
      action: 'test.wiz',
      name: 'Upgrade',
      session: fakeSession(FakeRpc()),
      rpc: (method, params, {context}) async {
        calls.add(method.split('.').last);
        return switch (method.split('.').last) {
          'create' => [1, 'start', 'end'],
          'execute' when calls.where((c) => c == 'execute').length == 1 => {
              'view': {
                'fields_view': {
                  'model': 'test.wiz.start',
                  'type': 'form',
                  'arch': '<form><label name="modules"/>'
                      '<field name="modules"/></form>',
                  'fields': {
                    'modules': {'type': 'char', 'string': 'Modules'}
                  },
                },
                'buttons': [
                  {'state': 'end', 'string': 'Cancel', 'states': '{}'},
                  {
                    'state': 'upgrade',
                    'string': 'OK',
                    'default': true,
                    'states': notModules,
                  },
                  {
                    'state': 'force',
                    'string': 'Force',
                    'states': '{"invisible": true}',
                  },
                ],
                'defaults': <String, dynamic>{},
                'values': <String, dynamic>{},
                'state': 'start',
              }
            },
          _ => null,
        };
      },
    );
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => runWizardDialog(context, w),
            child: const Text('Start'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    FilledButton ok() => tester
        .widget<FilledButton>(find.byKey(const ValueKey('wizard-button-upgrade')));
    expect(find.text('Force'), findsNothing, reason: 'invisible');
    expect(find.text('Cancel'), findsOneWidget);
    expect(ok().onPressed, isNull, reason: 'readonly without modules');

    // Enter does not run a read-only default button
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls.where((c) => c == 'execute'), hasLength(1));

    await tester.enterText(find.byType(TextField), 'sale');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(ok().onPressed, isNotNull, reason: 'modules chosen');
    await tester.tap(find.byKey(const ValueKey('wizard-button-upgrade')));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c == 'execute'), hasLength(2));
  });
}
