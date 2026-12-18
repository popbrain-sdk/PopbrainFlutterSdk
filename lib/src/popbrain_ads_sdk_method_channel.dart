import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'popbrain_ads_sdk_platform_interface.dart';

/// [MethodChannel]-backed implementation, served by the Kotlin
/// `PopbrainAdsSdkPlugin` on Android.
class MethodChannelPopbrainAdsSdk extends PopbrainAdsSdkPlatform {
  @visibleForTesting
  final MethodChannel methodChannel =
      const MethodChannel('ads.popbrain.sdk/popbrain_ads_sdk');

  @override
  Future<void> trackEvent(String eventName, Map<String, Object?>? params) async {
    await _invoke<Object>('trackEvent', <String, Object?>{
      'eventName': eventName,
      'params': params,
    });
  }

  @override
  Future<String?> getClickId() => _invoke<String>('getClickId');

  @override
  Future<void> setAdvertiserId(String advertiserId) async {
    await _invoke<Object>('setAdvertiserId', <String, Object?>{
      'advertiserId': advertiserId,
    });
  }

  @override
  Future<void> setLoggingEnabled(bool enabled) async {
    await _invoke<Object>('setLoggingEnabled', <String, Object?>{
      'enabled': enabled,
    });
  }

  @override
  Future<void> initAnalytics(String clickId, String? advertiserId) async {
    await _invoke<Object>('initAnalytics', <String, Object?>{
      'clickId': clickId,
      'advertiserId': advertiserId,
    });
  }

  /// The plugin only ships an Android implementation, so on every other
  /// platform the channel has no receiver and each call surfaces as a
  /// [MissingPluginException]. Swallowing it here keeps shared Dart code free
  /// of `Platform.isAndroid` guards instead of crashing an iOS, web or desktop
  /// build — attribution simply does not happen there.
  Future<T?> _invoke<T extends Object>(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      return await methodChannel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    }
  }
}