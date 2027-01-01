import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

// Errors of the framework in a release build (T13): Flutter shows a widget
// that failed to build as a grey area without text and a failed layout as
// an empty one, and writes the full text of the exception, which can hold
// data of records, into the system log. Here they get a readable message
// and a log entry without data.

/// Installs [DisplayErrors] and [BuildErrorMessage]. Not in debug builds:
/// there Flutter's red screen and its full report help more.
void installDisplayErrors(GlobalKey<ScaffoldMessengerState> messenger) {
  if (kDebugMode) return;
  FlutterError.onError = DisplayErrors(messenger).report;
  ErrorWidget.builder = (_) => const BuildErrorMessage();
}

/// Handler for [FlutterError.onError]: logs the type of the error, the
/// library and the stack, never the text of the exception, each error once
/// (a failed layout can come back with every frame). The first error of
/// building, layout or painting also shows a notice – the only sign of a
/// failed layout; errors elsewhere (e.g. in a gesture) leave no empty area.
class DisplayErrors {
  final GlobalKey<ScaffoldMessengerState> _messenger;
  final void Function(String line) _log;
  final _logged = <String>{};
  bool _noticed = false;

  DisplayErrors(this._messenger, {void Function(String line)? log})
      : _log = log ?? debugPrint;

  static const _displayLibraries = {'widgets library', 'rendering library'};

  void report(FlutterErrorDetails details) {
    if (details.silent) return;
    final what = 'Error in ${details.library ?? 'the app'}: '
        '${details.exception.runtimeType}';
    final stack = '${details.stack ?? ''}';
    // the same error comes back on other ways: compare where it was thrown
    final origin = stack.split('\n').take(3).join('\n');
    if (_logged.length < 50 && _logged.add('$what\n$origin')) {
      _log('$what\n$stack');
    }
    if (!_noticed && _displayLibraries.contains(details.library)) {
      // not during the build or layout that failed
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => _notice())
        ..ensureVisualUpdate();
    }
  }

  void _notice() {
    final messenger = _messenger.currentState;
    if (_noticed || messenger == null) return;
    _noticed = true;
    final l = _texts(messenger.context);
    messenger.showSnackBar(SnackBar(
      key: const ValueKey('display-error-notice'),
      duration: const Duration(seconds: 10),
      content: Text(l.displayErrorNotice),
    ));
  }
}

/// In place of a widget that failed to build. It works in every place:
/// without theme, texts or direction above it, and in a small cell.
class BuildErrorMessage extends StatelessWidget {
  const BuildErrorMessage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ColoredBox(
      color: cs.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Text(
          _texts(context).displayError,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: cs.onErrorContainer,
            fontSize: 13,
            fontWeight: FontWeight.normal,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

AppLocalizations _texts(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    lookupAppLocalizations(const Locale('en'));
