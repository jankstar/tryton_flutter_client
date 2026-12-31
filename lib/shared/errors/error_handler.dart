import '../../core/rpc/error_processing.dart';
import '../../core/domain/domain_parser.dart';
import '../../core/rpc/rpc_exceptions.dart';

/// Answer to the UserWarning dialog (spec 2.6).
enum WarningChoice { cancel, ok, always }

/// Connection problems with their own message (spec T1).
enum ConnectionProblem {
  /// No connection could be set up ([RpcConnectException]).
  unreachable,

  /// The certificate of the server is not trusted ([RpcTlsException]).
  certificate,

  /// Broken while the server was processing the request
  /// ([RpcConnectionLostException]): the result is unknown.
  interrupted,

  /// The user stopped waiting ([RpcWaitAbandonedException]).
  abandoned,

  /// HTTP 504: the server stopped the call after its `rpc.timeout`
  /// (trytond 8.2, rolled back) or a proxy gave up waiting; not repeated
  /// (Python 8.2 repeats only 503).
  serverTimeout,
}

/// Shows the dialogs of the central error handling. Implemented with real
/// dialogs in `error_dialogs.dart`, faked in tests.
abstract class ErrorPresenter {
  /// UserError: warning with title = message, text = description.
  Future<void> userError(String message, String description);

  /// UserWarning: "Always ignore" / "OK" / "Cancel".
  Future<WarningChoice> userWarning(String message, String description);

  /// Any other server exception: "Application Error" with expandable
  /// details (traceback).
  Future<void> applicationError(String title, String details);

  /// HTTP error with [code], or network error when [code] is null.
  Future<void> httpError(int? code, String text);

  /// Server unreachable / connection lost during a request / stopped
  /// waiting (spec T1).
  Future<void> connectionError(ConnectionProblem problem);

  /// ConcurrencyException that was not resolved by the caller (A1).
  Future<void> concurrency();
}

/// Central error handling for RPC calls from the UI (spec 2.6, task B6).
///
/// [run] executes an action; errors are shown via [presenter]. A
/// [UserWarning] asks the user; on OK/Always `res.user.warning.skip(name,
/// always)` is called and the action is repeated.
///
/// As [RpcErrorProcessor] (`ModelService.execute` with
/// `processException: true`) it shows the error and throws a
/// [HandledRpcError]; [run] and [show] do not show such an error again.
class ErrorHandler implements RpcErrorProcessor {
  final ErrorPresenter presenter;

  /// Calls `model.res.user.warning.skip(name, always, ctx)`.
  final Future<void> Function(String name, bool always) skipWarning;

  const ErrorHandler({required this.presenter, required this.skipWarning});

  /// Runs [action]. Returns true on success, false when it failed (the error
  /// was shown) or the user cancelled a warning.
  Future<bool> run(Future<void> Function() action) async {
    while (true) {
      try {
        await action();
        return true;
      } on HandledRpcError {
        return false; // already shown by the processor
      } on UserWarning catch (w) {
        final choice = await presenter.userWarning(w.message, w.description);
        if (choice == WarningChoice.cancel) return false;
        try {
          await skipWarning(w.name, choice == WarningChoice.always);
        } catch (e) {
          await show(e);
          return false;
        }
        // Repeat the original call.
      } catch (e) {
        await show(e);
        return false;
      }
    }
  }

  /// Runs [call]; an error is shown and rethrown as [HandledRpcError]
  /// (also when the user cancels a UserWarning) – except a
  /// [ConcurrencyException], which goes unchanged to the caller.
  @override
  Future<T> process<T>(Future<T> Function() call) async {
    while (true) {
      try {
        return await call();
      } on HandledRpcError {
        rethrow;
      } on ConcurrencyException {
        // resolved by the caller (Python `process_exception`: the
        // concurrency dialog of a write/delete, `runWithConcurrencyCheck`);
        // unresolved it reaches [run]/[show]
        rethrow;
      } on UserWarning catch (w) {
        final choice = await presenter.userWarning(w.message, w.description);
        if (choice == WarningChoice.cancel) throw HandledRpcError(w);
        try {
          await skipWarning(w.name, choice == WarningChoice.always);
        } catch (e) {
          await show(e);
          throw HandledRpcError(e);
        }
        // Repeat the original call.
      } catch (e) {
        await show(e);
        throw HandledRpcError(e);
      }
    }
  }

  /// Shows the dialog matching [error] (nothing for a [HandledRpcError]).
  Future<void> show(Object error) {
    return switch (error) {
      HandledRpcError() => Future<void>.value(),
      UserError(:final message) =>
        presenter.userError(message, userErrorDescription(error)),
      UserWarning(:final message, :final description) =>
        presenter.userError(message, description),
      ConcurrencyException() => presenter.concurrency(),
      LoginException(:final message) => presenter.userError(message, ''),
      RpcHttpException(statusCode: 504) =>
        presenter.connectionError(ConnectionProblem.serverTimeout),
      RpcHttpException(:final statusCode) =>
        presenter.httpError(statusCode, httpReason(statusCode)),
      RpcTlsException() =>
        presenter.connectionError(ConnectionProblem.certificate),
      RpcConnectException() =>
        presenter.connectionError(ConnectionProblem.unreachable),
      RpcConnectionLostException() =>
        presenter.connectionError(ConnectionProblem.interrupted),
      RpcWaitAbandonedException() =>
        presenter.connectionError(ConnectionProblem.abandoned),
      RpcNetworkException(:final message) => presenter.httpError(null, message),
      // [str(exception), traceback]
      RpcServerException(:final errorType, :final message) =>
        presenter.applicationError(errorType, message),
      TrytonException(:final message) =>
        presenter.applicationError(message, error.toString()),
      _ => presenter.applicationError(error.toString(), ''),
    };
  }

  /// Short one-line text, e.g. for an error placeholder in a page.
  /// Description of a UserError with its violated domain as search text
  /// (Python client: `DomainParser(fields).string(domain)` when stringable).
  static String userErrorDescription(UserError error) {
    final domain = error.domain;
    final fields = error.domainFields;
    if (domain == null || domain.isEmpty || fields == null) {
      return error.description;
    }
    try {
      final parser = DomainParser(fields);
      if (!parser.stringable(domain)) return error.description;
      final text = parser.string(domain);
      return error.description.isEmpty ? text : '${error.description}\n$text';
    } catch (_) {
      return error.description;
    }
  }

  static String describe(Object error) => switch (error) {
        HandledRpcError(:final error) => describe(error),
        UserError(:final message) => message,
        RpcHttpException(:final statusCode) =>
          '[$statusCode] ${httpReason(statusCode)}'.trim(),
        RpcServerException(:final errorType) => errorType,
        TrytonException(:final message) => message,
        _ => error.toString(),
      };

  /// HTTP reason phrase for the common status codes.
  static String httpReason(int code) => switch (code) {
        400 => 'Bad Request',
        401 => 'Unauthorized',
        403 => 'Forbidden',
        404 => 'Not Found',
        429 => 'Too Many Requests',
        500 => 'Internal Server Error',
        502 => 'Bad Gateway',
        503 => 'Service Unavailable',
        504 => 'Gateway Timeout',
        _ => '',
      };
}
