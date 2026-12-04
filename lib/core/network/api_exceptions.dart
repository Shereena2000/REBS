/// Typed exceptions so repositories/cubits can react to *why* a call failed
/// without re-parsing Dio's generic [DioException] everywhere.
sealed class ApiException implements Exception {
  final String message;
  const ApiException(this.message);
}

/// The request timed out. The server may or may not have processed it —
/// this is exactly the ambiguous case the idempotency design handles.
class ApiTimeoutException extends ApiException {
  const ApiTimeoutException() : super('The request timed out.');
}

/// No network path was available, so the request was never sent.
class ApiOfflineException extends ApiException {
  const ApiOfflineException() : super('No internet connection.');
}

/// Server responded with a 4xx/5xx. [statusCode] and [body] are kept so
/// callers can distinguish e.g. a 409 duplicate-conflict from a 422
/// validation rejection from a plain 500.
class ApiServerException extends ApiException {
  final int statusCode;
  final Map<String, dynamic>? body;

  const ApiServerException(this.statusCode, this.body, String message) : super(message);
}
