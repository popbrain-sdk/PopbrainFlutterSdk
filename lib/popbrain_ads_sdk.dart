import 'src/popbrain_ads_sdk_platform_interface.dart';

/// Flutter wrapper around the Popbrain Android install-attribution SDK.
///
/// **There is nothing to initialise.** The native SDK self-starts through a
/// `ContentProvider` when the host app launches: it reads the Play Store
/// install referrer, extracts the `clickId` and reports the install on its own.
/// That happens whether or not any method on this class is ever called — adding
/// the plugin to `pubspec.yaml` is the whole integration.
///
/// The install is reported **once per device**. It is only marked as sent after
/// the server confirms it, so an install that happens offline is retried on the
/// next launch.
///
/// Only Android is supported — install-referrer attribution has no iOS
/// equivalent. Every method below is a safe no-op on other platforms, so calls
/// can be left unguarded in shared code.
class PopbrainAdsSdk {
  PopbrainAdsSdk._();

  static PopbrainAdsSdkPlatform get _platform =>
      PopbrainAdsSdkPlatform.instance;

  /// Reports an in-app event (`purchase`, `signup`, `level_complete`…).
  ///
  /// ```dart
  /// await PopbrainAdsSdk.trackEvent('purchase', {
  ///   'value': 499,
  ///   'currency': 'INR',
  /// });
  /// ```
  ///
  /// [eventName] is mandatory — a blank or whitespace-only name is rejected and
  /// the event is dropped rather than sent.
  ///
  /// Events fired before the referrer has been read are queued natively and
  /// sent as soon as the `clickId` is known, so an event at app start is not
  /// lost.
  ///
  /// `clickId`, `advertiserId` and `eventName` are reserved — passing them in
  /// [params] is ignored, so an event can never be re-attributed to a different
  /// click. Null values are stripped; nested maps and lists are serialised as
  /// real JSON objects and arrays.
  static Future<void> trackEvent(
    String eventName, [
    Map<String, Object?>? params,
  ]) {
    return _platform.trackEvent(eventName, params);
  }

  /// The `clickId` this install was attributed to, or `null` for an organic
  /// install.
  ///
  /// Also `null` before the referrer lookup has finished — it runs off the main
  /// thread at app start, so a call in the first frame may return `null` and
  /// then a value moments later. Do not treat an early `null` as "organic".
  static Future<String?> getClickId() => _platform.getClickId();

  /// Optional — only needed when the advertiser id does not arrive in the
  /// referrer.
  static Future<void> setAdvertiserId(String advertiserId) =>
      _platform.setAdvertiserId(advertiserId);

  /// Enables logcat output of referrer/`clickId` data.
  ///
  /// Keep it off in release builds: `PopbrainAdsSdk.setLoggingEnabled(kDebugMode)`.
  static Future<void> setLoggingEnabled(bool enabled) =>
      _platform.setLoggingEnabled(enabled);

  /// Explicit initialisation, for integrators who already know their ids out of
  /// band.
  ///
  /// Optional — the SDK resolves both from the install referrer by itself, so
  /// most apps never call this. A blank [clickId] is rejected.
  static Future<void> initAnalytics(String clickId, [String? advertiserId]) =>
      _platform.initAnalytics(clickId, advertiserId);
}