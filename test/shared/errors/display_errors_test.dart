// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';
import 'package:tryton_flutter_client/shared/errors/display_errors.dart';

class _BadLayout extends SingleChildLayoutDelegate {
  @override
  Size getSize(BoxConstraints constraints) =>
      throw StateError('secret of a record');
  @override
  bool shouldRelayout(_BadLayout old) => true;
}

/// Errors of the framework in a release build (T13): a message in place of
/// the grey area, one notice, a log without the text of the exception.
void main() {
  final notice = find.byKey(const ValueKey('display-error-notice'));

  /// Runs [body] with the handlers of a release build; gives the log.
  Future<List<String>> withHandlers(
      Future<void> Function(GlobalKey<ScaffoldMessengerState> key) body) async {
    final log = <String>[];
    final key = GlobalKey<ScaffoldMessengerState>();
    final onError = FlutterError.onError;
    final builder = ErrorWidget.builder;
    FlutterError.onError = DisplayErrors(key, log: log.add).report;
    ErrorWidget.builder = (_) => const BuildErrorMessage();
    try {
      await body(key);
    } finally {
      FlutterError.onError = onError;
      ErrorWidget.builder = builder;
    }
    return log;
  }

  Widget app(GlobalKey<ScaffoldMessengerState> key, Widget child) =>
      MaterialApp(
        scaffoldMessengerKey: key,
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      );

  testWidgets('a failed build: message in its place, one notice, no data in '
      'the log', (tester) async {
    final log = await withHandlers((key) async {
      Widget bad() =>
          Builder(builder: (_) => throw StateError('secret of a record'));
      await tester.pumpWidget(
          app(key, Column(children: [const Text('rest'), bad(), bad()])));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Dieser Teil konnte nicht angezeigt werden.'),
          findsNWidgets(2));
      expect(find.text('rest'), findsOneWidget);
      expect(notice, findsOneWidget);
      // once: gone after its time, not queued a second time
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
    });
    expect(log, isNotEmpty);
    expect(log.first, contains('widgets library: StateError'));
    expect(log.join(), isNot(contains('secret')));
  });

  testWidgets('a failed layout: the notice, logged once although it comes '
      'back', (tester) async {
    final log = await withHandlers((key) async {
      for (var i = 0; i < 3; i++) {
        await tester.pumpWidget(app(
            key,
            CustomSingleChildLayout(
                delegate: _BadLayout(), child: const SizedBox())));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(notice, findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
    expect(log.where((e) => e.contains('rendering library: StateError')),
        hasLength(1));
    expect(log.join(), isNot(contains('secret')));
  });

  testWidgets('errors elsewhere are only logged, silent ones not at all',
      (tester) async {
    final log = await withHandlers((key) async {
      await tester.pumpWidget(app(key, const SizedBox()));
      FlutterError.reportError(FlutterErrorDetails(
          exception: StateError('secret'), library: 'gesture'));
      FlutterError.reportError(FlutterErrorDetails(
          exception: StateError('x'), library: 'widgets library', silent: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(notice, findsNothing);
    });
    expect(log, hasLength(1));
    expect(log.single, startsWith('Error in gesture: StateError'));
  });

  testWidgets('the message needs nothing above it and fits a tiny cell',
      (tester) async {
    await tester.pumpWidget(const Center(
        child: SizedBox(width: 20, height: 6, child: BuildErrorMessage())));
    expect(tester.takeException(), isNull);
    expect(find.text('This part could not be displayed.'), findsOneWidget);
  });
}
