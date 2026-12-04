import 'api_result.dart';
import 'popbrain_api_client.dart';

abstract final class ConversionApi {
  /// `{base}/api/v3/analytics/install/add?clickId={clickId}&<rest of the referrer>`
  static const _installPath = 'api/v3/analytics/install/add';

  /// Forwards the whole parsed referrer, not just the clickId — the server receives every
  /// field the Play referrer carried (utm_source, utm_campaign, gclid, …) and decides what to
  /// keep. Each key and value is percent-encoded by [HttpPopbrainApi].
  static Future<ApiResult> reportInstall(
    PopbrainApi api,
    Map<String, String> params,
    String? clickId,
  ) {
    final query = <String, String>{...params};
    if (clickId != null && !query.containsKey('clickId')) {
      query['clickId'] = clickId;
    }
    return api.get(_installPath, query, 'Install report');
  }
}
