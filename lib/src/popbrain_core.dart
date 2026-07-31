import 'analytics_manager.dart';
import 'conversion_tracker.dart';
import 'popbrain_api_client.dart';
import 'popbrain_logger.dart';
import 'popbrain_platform.dart';
import 'popbrain_storage.dart';
import 'referrer_parser.dart';

/// Wires the SDK together and owns the one-time attribution flow.
///
/// Split out from the static `PopbrainAdsSdk` facade so every collaborator can be replaced in
/// tests — the whole install pipeline runs against a fake platform and a fake API with no
/// engine and no network.
class PopbrainCore {
  PopbrainCore({PopbrainPlatform? platform, PopbrainApi? api})
      : _platform = platform ?? PopbrainPlatform.instance,
        _api = api ?? HttpPopbrainApi() {
    storage = PopbrainStorage(_platform);
    analytics = PopbrainAnalyticsManager(storage, _api);
    tracker = ConversionTracker(storage, _api, analytics);
  }

  final PopbrainPlatform _platform;
  final PopbrainApi _api;

  late final PopbrainStorage storage;
  late final PopbrainAnalyticsManager analytics;
  late final ConversionTracker tracker;

  bool _initialized = false;

  /// Safe to call more than once; the work runs only on the first call.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await storage.load();
      await _resolveAttribution();
    } catch (error, stackTrace) {
      PopbrainLogger.e('SDK initialization failed', error, stackTrace);
    }
  }

  Future<void> _resolveAttribution() async {
    if (storage.referrerProcessed) {
      // Referrer already read on a previous launch. Do not bind to the Play service again —
      // that is what would cause a fresh install conversion on every app start.
      analytics.onAttributionResolved();
      await tracker.reportInstallIfNeeded();
      return;
    }

    // A legacy INSTALL_REFERRER broadcast can arrive while no Flutter engine is running, so
    // the receiver only parks the raw string. If one is waiting, it is the more authoritative
    // source and is consumed before binding to Play.
    final broadcast = storage.broadcastReferrer;
    if (broadcast != null && broadcast.isNotEmpty) {
      storage.clearBroadcastReferrer();
      await tracker.track(ReferrerParser.parse(broadcast));
      return;
    }

    final fetch = await _platform.fetchInstallReferrer();
    if (fetch.isAvailable) {
      await tracker.track(ReferrerParser.parse(fetch.referrer));
      return;
    }

    // Deliberately not persisted as organic. A transient Play Store failure must not
    // permanently misclassify a paid install; the next launch retries.
    PopbrainLogger.e(
      'Referrer unavailable (${fetch.unavailableReason}), will retry on next launch',
    );
  }

  void trackEvent(String eventName, [Map<String, Object?>? params]) {
    analytics.sendEvent(eventName, params);
  }

  void initAnalytics(String clickId, [String? advertiserId]) {
    analytics.initAnalytics(clickId, advertiserId);
  }

  void setAdvertiserId(String advertiserId) {
    final id = advertiserId.trim();
    if (id.isEmpty) {
      PopbrainLogger.e('advertiserId is required, ignoring setAdvertiserId call');
      return;
    }
    storage.advertiserId = id;
  }

  String? get clickId => storage.clickId;
}
