import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'popbrain_ads_sdk_method_channel.dart';

/// The interface every platform implementation of `popbrain_ads_sdk` conforms
/// to.
///
/// Only Android ships an implementation today. The type exists so tests can
/// swap in a fake via [instance] without touching a real [MethodChannel], and
/// so an iOS attribution backend can be added later without changing the public
/// [PopbrainAdsSdk] API.
abstract class PopbrainAdsSdkPlatform extends PlatformInterface {
  PopbrainAdsSdkPlatform() : super(token: _token);

  static final Object _token = Object();

  static PopbrainAdsSdkPlatform _instance = MethodChannelPopbrainAdsSdk();

  /// The implementation currently in use. Defaults to
  /// [MethodChannelPopbrainAdsSdk].
  static PopbrainAdsSdkPlatform get instance => _instance;

  static set instance(PopbrainAdsSdkPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<void> trackEvent(String eventName, Map<String, Object?>? params) {
    throw UnimplementedError('trackEvent() has not been implemented.');
  }

  Future<String?> getClickId() {
    throw UnimplementedError('getClickId() has not been implemented.');
  }

  Future<void> setAdvertiserId(String advertiserId) {
    throw UnimplementedError('setAdvertiserId() has not been implemented.');
  }

  Future<void> setLoggingEnabled(bool enabled) {
    throw UnimplementedError('setLoggingEnabled() has not been implemented.');
  }

  Future<void> initAnalytics(String clickId, String? advertiserId) {
    throw UnimplementedError('initAnalytics() has not been implemented.');
  }
}