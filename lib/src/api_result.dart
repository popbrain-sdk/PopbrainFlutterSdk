import 'dart:async';
import 'dart:io';

/// Outcome of a Popbrain API call, split by whether retrying can ever help.
///
/// This distinction is what keeps attribution correct: an [ApiRetryable] failure must leave
/// the install unmarked so the next launch tries again, while an [ApiPermanent] failure must
/// stop the retry loop instead of hitting the server on every app start forever.
sealed class ApiResult {
  const ApiResult();

  static ApiResult fromHttp(int code, String? errorBody) {
    if (code >= 200 && code <= 299) return ApiSuccess(code);
    if (code == 408 || code == 429 || code >= 500) {
      return ApiRetryable('HTTP $code${_suffix(errorBody)}');
    }
    return ApiPermanent('HTTP $code${_suffix(errorBody)}');
  }

  static ApiResult fromError(Object error) {
    // dart:io surfaces connectivity problems, DNS failures and TLS errors as IOException
    // subtypes; a read timeout arrives as TimeoutException. Both may succeed later.
    if (error is IOException || error is TimeoutException) {
      return ApiRetryable('network failure: ${error.runtimeType}', error);
    }
    // Anything else is a bug in the request we built — retrying cannot fix it.
    return ApiPermanent('unexpected failure: ${error.runtimeType}', error);
  }

  static String _suffix(String? errorBody) {
    if (errorBody == null || errorBody.trim().isEmpty) return '';
    final body = errorBody.length > 200 ? errorBody.substring(0, 200) : errorBody;
    return ' - $body';
  }
}

class ApiSuccess extends ApiResult {
  const ApiSuccess(this.code);

  final int code;
}

/// No connectivity, timeout, 5xx, 408 or 429 — the same request may succeed later.
class ApiRetryable extends ApiResult {
  const ApiRetryable(this.reason, [this.cause]);

  final String reason;
  final Object? cause;
}

/// 4xx (other than 408/429) or a malformed request — retrying sends the same bad call.
class ApiPermanent extends ApiResult {
  const ApiPermanent(this.reason, [this.cause]);

  final String reason;
  final Object? cause;
}
