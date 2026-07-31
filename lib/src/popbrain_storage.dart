import 'popbrain_platform.dart';

/// Durable state for the SDK.
///
/// Two independent flags drive the install pipeline:
///  - [referrerProcessed] — the Play referrer has been read and parsed once. Stops the SDK from
///    binding to the Play Store service on every launch.
///  - [installReported] — the install reached Popbrain successfully. Only set on a 2xx
///    response, so an install that happens offline is retried on the next launch instead of
///    being lost.
///
/// Values are held in memory after [load] and written through to the platform store. Reading
/// from the cache keeps every caller synchronous, which is what stops two awaited reads of
/// [installAttempts] from interleaving and losing an increment.
///
/// The store name and keys match the native Android SDK's, so an app that previously shipped
/// the Kotlin SDK keeps its attribution state across the switch instead of re-reporting the
/// install.
class PopbrainStorage {
  PopbrainStorage(this._platform);

  static const keyClickId = 'click_id';
  static const keyAdvertiserId = 'advertiser_id';
  static const keyReferrer = 'referrer';
  static const keyReferrerProcessed = 'referrer_processed';
  static const keyInstallReported = 'install_reported';
  static const keyInstallAttempts = 'install_attempts';

  /// Written by the legacy broadcast receiver while no Flutter engine is running.
  static const keyBroadcastReferrer = 'broadcast_referrer';

  final PopbrainPlatform _platform;
  final Map<String, Object?> _cache = <String, Object?>{};

  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;
    final stored = await _platform.loadState();
    // putIfAbsent, not addAll: an integrator may call setAdvertiserId before initialize()
    // finishes, and that explicit value must win over whatever was on disk.
    for (final entry in stored.entries) {
      _cache.putIfAbsent(entry.key, () => entry.value);
    }
    _loaded = true;
  }

  String? get clickId => _cache[keyClickId] as String?;

  set clickId(String? value) => _put(keyClickId, value);

  String? get advertiserId => _cache[keyAdvertiserId] as String?;

  set advertiserId(String? value) => _put(keyAdvertiserId, value);

  String? get referrer => _cache[keyReferrer] as String?;

  set referrer(String? value) => _put(keyReferrer, value);

  String? get broadcastReferrer => _cache[keyBroadcastReferrer] as String?;

  /// Dropped once consumed, so the raw referrer is not left sitting in the store after the
  /// install has been attributed.
  void clearBroadcastReferrer() => _put(keyBroadcastReferrer, null);

  bool get referrerProcessed => _cache[keyReferrerProcessed] as bool? ?? false;

  set referrerProcessed(bool value) => _put(keyReferrerProcessed, value);

  bool get installReported => _cache[keyInstallReported] as bool? ?? false;

  set installReported(bool value) => _put(keyInstallReported, value);

  /// Bounds the cross-launch retry loop for an install that keeps failing.
  int get installAttempts => _cache[keyInstallAttempts] as int? ?? 0;

  set installAttempts(int value) => _put(keyInstallAttempts, value);

  void _put(String key, Object? value) {
    _cache[key] = value;
    // Fire and forget: the in-memory cache is already authoritative for this launch, and a
    // failed write only costs a repeated attempt on the next one.
    _platform.saveState(<String, Object?>{key: value});
  }
}
