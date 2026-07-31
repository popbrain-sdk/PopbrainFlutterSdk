import 'analytics_manager.dart';
import 'api_result.dart';
import 'attribution_result.dart';
import 'conversion_api.dart';
import 'popbrain_api_client.dart';
import 'popbrain_logger.dart';
import 'popbrain_storage.dart';
import 'referrer_parser.dart';

class ConversionTracker {
  ConversionTracker(this._storage, this._api, this._analytics);

  /// Give up after this many failed launches. Without a bound, an install the server keeps
  /// rejecting would hit the API on every app start for the lifetime of the app.
  static const _maxInstallAttempts = 10;

  final PopbrainStorage _storage;
  final PopbrainApi _api;
  final PopbrainAnalyticsManager _analytics;

  /// Persists the attribution, wires the clickId into analytics, and reports the install
  /// exactly once.
  Future<void> track(AttributionResult result) async {
    _storage.referrer = result.referrer;
    _storage.referrerProcessed = true;

    if (result.clickId != null) _storage.clickId = result.clickId;
    if (result.advertiserId != null) _storage.advertiserId = result.advertiserId;

    // The clickId parsed from the referrer now becomes the identity every in-app event is
    // attributed to, releasing anything queued before this point.
    _analytics.onAttributionResolved();

    if (result.isOrganic) {
      PopbrainLogger.d('Organic install, nothing to report');
      return;
    }

    await reportInstallIfNeeded();
  }

  /// Retries a previously parsed-but-unsent install using the persisted referrer. Called on
  /// launch when [PopbrainStorage.referrerProcessed] is set but the send never succeeded.
  Future<void> reportInstallIfNeeded() async {
    if (_storage.installReported) {
      PopbrainLogger.d('Install already reported, skipping');
      return;
    }

    final attempts = _storage.installAttempts;
    if (attempts >= _maxInstallAttempts) {
      PopbrainLogger.e('Install report abandoned after $attempts attempts');
      return;
    }

    final stored = ReferrerParser.parse(_storage.referrer);
    if (stored.isOrganic) return;

    final candidate = stored.clickId ?? _storage.clickId;
    final clickId = (candidate != null && candidate.isNotEmpty) ? candidate : null;

    _storage.installAttempts = attempts + 1;
    PopbrainLogger.d(
      'Reporting install (attempt ${attempts + 1}) for clickId=$clickId',
    );

    final result = await ConversionApi.reportInstall(_api, stored.params, clickId);

    switch (result) {
      case ApiSuccess():
        _storage.installReported = true;
      case ApiPermanent(:final reason):
        // Retrying sends the identical bad request, so stop rather than burn a network call
        // on every launch. Logged loudly — this needs a fix.
        _storage.installAttempts = _maxInstallAttempts;
        PopbrainLogger.e('Install rejected permanently: $reason');
      case ApiRetryable(:final reason):
        // Attempt counter already incremented; next launch tries again.
        PopbrainLogger.d('Install will retry next launch: $reason');
    }
  }
}
