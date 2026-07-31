/// The parsed Play Store install referrer.
class AttributionResult {
  const AttributionResult({
    required this.isOrganic,
    this.referrer,
    this.campaign,
    this.clickId,
    this.advertiserId,
    this.params = const <String, String>{},
  });

  final bool isOrganic;
  final String? referrer;
  final String? campaign;
  final String? clickId;
  final String? advertiserId;

  /// Decoded referrer key/value pairs, forwarded as-is to the install endpoint.
  final Map<String, String> params;
}
