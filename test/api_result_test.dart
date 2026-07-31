import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:popbrain_ads_sdk/src/api_result.dart';

/// The retry decision drives whether an install is re-sent on the next launch, so the
/// classification is worth pinning down.
void main() {
  test('2xx is success', () {
    expect(ApiResult.fromHttp(200, null), isA<ApiSuccess>());
    expect(ApiResult.fromHttp(201, null), isA<ApiSuccess>());
    expect(ApiResult.fromHttp(299, null), isA<ApiSuccess>());
  });

  test('success carries the status code', () {
    expect((ApiResult.fromHttp(204, null) as ApiSuccess).code, 204);
  });

  test('server errors are retryable', () {
    expect(ApiResult.fromHttp(500, null), isA<ApiRetryable>());
    expect(ApiResult.fromHttp(502, null), isA<ApiRetryable>());
    expect(ApiResult.fromHttp(503, null), isA<ApiRetryable>());
  });

  test('timeout and rate limit are retryable', () {
    expect(ApiResult.fromHttp(408, null), isA<ApiRetryable>());
    expect(ApiResult.fromHttp(429, null), isA<ApiRetryable>());
  });

  test('client errors are permanent', () {
    expect(ApiResult.fromHttp(400, null), isA<ApiPermanent>());
    expect(ApiResult.fromHttp(401, null), isA<ApiPermanent>());
    expect(ApiResult.fromHttp(404, null), isA<ApiPermanent>());
    expect(ApiResult.fromHttp(422, null), isA<ApiPermanent>());
  });

  test('io failures are retryable', () {
    expect(ApiResult.fromError(const SocketException('offline')), isA<ApiRetryable>());
    expect(ApiResult.fromError(const HttpException('reset')), isA<ApiRetryable>());
    expect(ApiResult.fromError(TimeoutException('slow')), isA<ApiRetryable>());
  });

  test('non-io failures are permanent', () {
    expect(ApiResult.fromError(ArgumentError('bad url')), isA<ApiPermanent>());
    expect(ApiResult.fromError(StateError('boom')), isA<ApiPermanent>());
    expect(ApiResult.fromError(const FormatException('bad uri')), isA<ApiPermanent>());
  });

  test('error body is included in the reason', () {
    final result = ApiResult.fromHttp(400, 'clickId missing') as ApiPermanent;
    expect(result.reason, contains('HTTP 400'));
    expect(result.reason, contains('clickId missing'));
  });

  test('blank error body adds no suffix', () {
    expect((ApiResult.fromHttp(400, '  ') as ApiPermanent).reason, 'HTTP 400');
    expect((ApiResult.fromHttp(500, null) as ApiRetryable).reason, 'HTTP 500');
  });

  test('long error body is truncated', () {
    final result = ApiResult.fromHttp(400, 'x' * 500) as ApiPermanent;
    expect(result.reason.length, lessThan(250));
  });
}
