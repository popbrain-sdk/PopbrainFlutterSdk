import 'package:flutter/foundation.dart';

import 'src/popbrain_core.dart';
import 'src/popbrain_logger.dart';

export 'src/attribution_result.dart' show AttributionResult;
export 'src/referrer_parser.dart' show ReferrerParser;

/// Install attribution for Flutter apps, using the Google Play Install Referrer.
///
/// The SDK reads the `clickId` that Popbrain attaches to the Play Store referrer, reports the
/// install back to Popbrain so the click can be counted as a conversion, and attributes any
/// in-app events you send to that same click.
///
/// Call [initialize] once, as early as possible:
///
/// ```dart
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   await PopbrainAdsSdk.initialize();
///   runApp(const MyApp());
/// }
/// ```
///
/// Only Android is supported — install-referrer attribution has no iOS equivalent. Every
/// method is a safe no-op elsewhere, so calls can be left unguarded in shared code.
class PopbrainAdsSdk {
  PopbrainAdsSdk._();

  static PopbrainCore _core = PopbrainCore();

  /// Replaces the whole SDK with one built on fakes. Test-only.
  @visibleForTesting
  static set core(PopbrainCore value) => _core = value;

  @visibleForTesting
  static PopbrainCore get core => _core;

  /// Reads the install referrer, reports the install, and releases any queued events.
  ///
  /// Safe to call more than once — the work runs only on the first call. The install is
  /// reported **once per device**, and only marked as sent after the server confirms it, so an
  /// install that happens offline is retried on the next launch.
  static Future<void> initialize() => _core.initialize();

  /// Reports an in-app event (`purchase`, `signup`, `level_complete`…).
  ///
  /// ```dart
  /// PopbrainAdsSdk.trackEvent('purchase', {'value': 499, 'currency': 'INR'});
  /// ```
  ///
  /// [eventName] is mandatory — a blank or whitespace-only name is rejected and the event is
  /// dropped rather than sent.
  ///
  /// Events fired before the referrer has been read are queued in memory and sent as soon as
  /// the `clickId` is known, so an event at app start is not lost.
  ///
  /// `clickId`, `advertiserId` and `eventName` are reserved — passing them in [params] is
  /// ignored, so an event can never be re-attributed to a different click. A param whose value
  /// cannot be JSON-encoded drops itself rather than the whole event.
  static void trackEvent(String eventName, [Map<String, Object?>? params]) {
    _core.trackEvent(eventName, params);
  }

  /// The `clickId` this install was attributed to, or `null` for an organic install.
  ///
  /// Also `null` before [initialize] has completed, since the referrer lookup is asynchronous.
  /// Do not treat an early `null` as "organic".
  static String? getClickId() => _core.clickId;

  /// Optional — only needed when the advertiser id does not arrive in the referrer.
  static void setAdvertiserId(String advertiserId) =>
      _core.setAdvertiserId(advertiserId);

  /// Enables SDK logging of referrer/`clickId` data. Off by default; keep it off in release
  /// builds: `PopbrainAdsSdk.setLoggingEnabled(kDebugMode)`.
  static void setLoggingEnabled(bool enabled) => PopbrainLogger.enabled = enabled;

  /// Explicit initialisation for integrators who already know their ids out of band.
  ///
  /// Optional — the SDK resolves both from the install referrer by itself. A blank [clickId]
  /// is rejected.
  static void initAnalytics(String clickId, [String? advertiserId]) =>
      _core.initAnalytics(clickId, advertiserId);
}
