import 'attribution_result.dart';

/// Parses the raw Play Store install referrer.
///
/// Deliberately free of any platform types so it stays unit-testable on the Dart VM.
abstract final class ReferrerParser {
  static const _clickIdKeys = ['clickId', 'utm_clickId', 'click_id', 'cid'];
  static const _advertiserIdKeys = [
    'advertiserId',
    'utm_advertiserId',
    'advertiser_id',
    'advId',
  ];

  static AttributionResult parse(String? referrer) {
    if (referrer == null ||
        referrer.isEmpty ||
        referrer.toLowerCase().contains('organic')) {
      return AttributionResult(isOrganic: true, referrer: referrer);
    }

    final params = _splitParams(referrer);

    final clickId = _firstNonEmpty(params, _clickIdKeys);
    final advertiserId = _firstNonEmpty(params, _advertiserIdKeys);

    final hasPopbrainSource =
        params['utm_source']?.toLowerCase().contains('popbrain') ?? false;
    final isNotOrganic =
        hasPopbrainSource || clickId != null || params.containsKey('gclid');

    return AttributionResult(
      isOrganic: !isNotOrganic,
      referrer: referrer,
      campaign: params['utm_campaign'],
      clickId: clickId,
      advertiserId: advertiserId,
      params: params,
    );
  }

  static String? _firstNonEmpty(Map<String, String> params, List<String> keys) {
    for (final key in keys) {
      final value = params[key];
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  /// Splits on the structural `&` / `=` first and decodes each key and value separately.
  ///
  /// Decoding the whole string up front corrupts any value that legitimately contains an
  /// encoded `&` or `=` — `utm_campaign=a%26b` becomes an extra bogus parameter instead of
  /// the value `a&b`.
  static Map<String, String> _splitParams(String referrer) {
    final params = <String, String>{};
    for (final pair in referrer.split('&')) {
      if (pair.isEmpty) continue;
      final separator = pair.indexOf('=');
      if (separator <= 0) continue;
      final key = _decode(pair.substring(0, separator));
      final value = _decode(pair.substring(separator + 1));
      if (key.isNotEmpty) params[key] = value;
    }
    return params;
  }

  /// Query-component decoding, so `+` means a space exactly as it does in a referrer.
  /// Falls back to the raw text if the segment is not valid percent-encoding.
  static String _decode(String value) {
    try {
      return Uri.decodeQueryComponent(value);
    } catch (_) {
      return value;
    }
  }
}
