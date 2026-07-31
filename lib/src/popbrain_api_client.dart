import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'api_result.dart';
import 'popbrain_env.dart';
import 'popbrain_logger.dart';

/// The HTTP surface the SDK needs. Abstract so the attribution logic can be tested without a
/// network.
abstract class PopbrainApi {
  Future<ApiResult> get(String path, Map<String, String> query, String label);

  Future<ApiResult> postJson(String path, String json, String label);
}

/// Minimal HTTP layer built on `dart:io`'s own [HttpClient].
///
/// The SDK makes exactly two kinds of call, so pulling in a package like `http` or `dio` would
/// add a dependency — and a version constraint every integrator has to satisfy — for no
/// functional gain. This is the same reasoning that keeps the native SDK on HttpURLConnection.
class HttpPopbrainApi implements PopbrainApi {
  HttpPopbrainApi({HttpClient? client})
      : _client = client ?? (HttpClient()..connectionTimeout = _connectTimeout);

  static const _connectTimeout = Duration(seconds: 15);
  static const _readTimeout = Duration(seconds: 20);
  static const _maxErrorBodyBytes = 512;

  final HttpClient _client;

  @override
  Future<ApiResult> get(String path, Map<String, String> query, String label) {
    return _send(label, () => _execute(_buildUri(path, query), 'GET', null));
  }

  @override
  Future<ApiResult> postJson(String path, String json, String label) {
    return _send(
      label,
      () => _execute(_buildUri(path, const {}), 'POST', json),
    );
  }

  /// Single funnel, so no call site can forget to classify a failure or log the outcome.
  Future<ApiResult> _send(String label, Future<ApiResult> Function() work) async {
    ApiResult result;
    try {
      result = await work();
    } catch (error) {
      result = ApiResult.fromError(error);
    }

    switch (result) {
      case ApiSuccess(:final code):
        PopbrainLogger.d('$label ok ($code)');
      case ApiRetryable(:final reason):
        PopbrainLogger.e('$label failed, retryable: $reason');
      case ApiPermanent(:final reason):
        PopbrainLogger.e('$label failed, permanent: $reason');
    }
    return result;
  }

  Uri _buildUri(String path, Map<String, String> query) {
    final base = PopbrainEnv.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final buffer = StringBuffer('$base/${path.replaceAll(RegExp(r'^/+'), '')}');

    if (query.isNotEmpty) {
      buffer.write('?');
      var first = true;
      for (final entry in query.entries) {
        if (!first) buffer.write('&');
        first = false;
        // Encoded per key/value, so a referrer value containing '#', '&' or a space cannot
        // corrupt the request.
        buffer
          ..write(Uri.encodeQueryComponent(entry.key))
          ..write('=')
          ..write(Uri.encodeQueryComponent(entry.value));
      }
    }
    return Uri.parse(buffer.toString());
  }

  Future<ApiResult> _execute(Uri uri, String method, String? body) async {
    final request = await _client.openUrl(method, uri).timeout(_connectTimeout);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');

    if (body != null) {
      final bytes = utf8.encode(body);
      request.headers
          .set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
      request.contentLength = bytes.length;
      request.add(bytes);
    }

    final response = await request.close().timeout(_readTimeout);
    final code = response.statusCode;

    if (code >= 200 && code <= 299) {
      // Draining lets the platform release/reuse the socket cleanly. The content is
      // irrelevant on success, so a read failure here changes nothing.
      await response.drain<void>().catchError((_) {});
      return ApiSuccess(code);
    }
    return ApiResult.fromHttp(code, await _readBounded(response));
  }

  /// Bounded so a huge error page cannot be pulled into memory or into a log line.
  Future<String?> _readBounded(HttpClientResponse response) async {
    try {
      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length >= _maxErrorBodyBytes) break;
      }
      if (bytes.isEmpty) return null;
      final bounded = bytes.length > _maxErrorBodyBytes
          ? bytes.sublist(0, _maxErrorBodyBytes)
          : bytes;
      return utf8.decode(bounded, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }
}
