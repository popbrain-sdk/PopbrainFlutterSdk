import 'package:flutter/services.dart';

import 'popbrain_logger.dart';

/// Result of asking the platform for the install referrer.
///
/// An unavailable referrer is deliberately distinct from an organic install: a transient Play
/// Store failure must not permanently misclassify a paid install, so the caller retries on the
/// next launch instead of writing "organic" to storage.
class ReferrerFetch {
  const ReferrerFetch.available(String this.referrer) : unavailableReason = null;

  const ReferrerFetch.unavailable(String this.unavailableReason) : referrer = null;

  final String? referrer;
  final String? unavailableReason;

  bool get isAvailable => referrer != null;
}

/// The only things this SDK cannot do in Dart.
///
/// Everything else — parsing, attribution state, HTTP, queueing, retries — lives in Dart. This
/// surface stays deliberately tiny: reading the Play referrer needs the Play Install Referrer
/// service, and the key/value store is native so the legacy broadcast receiver can write to the
/// same place while no Flutter engine is running.
abstract class PopbrainPlatform {
  static PopbrainPlatform instance = MethodChannelPopbrainPlatform();

  Future<ReferrerFetch> fetchInstallReferrer();

  Future<Map<String, Object?>> loadState();

  Future<void> saveState(Map<String, Object?> changes);
}

class MethodChannelPopbrainPlatform extends PopbrainPlatform {
  static const _channel = MethodChannel('ads.popbrain.sdk/popbrain_ads_sdk');

  @override
  Future<ReferrerFetch> fetchInstallReferrer() async {
    try {
      final response =
          await _channel.invokeMapMethod<String, Object?>('fetchInstallReferrer');
      final referrer = response?['referrer'] as String?;
      if (referrer == null) {
        return ReferrerFetch.unavailable(
          response?['reason'] as String? ?? 'no referrer returned',
        );
      }
      return ReferrerFetch.available(referrer);
    } on MissingPluginException {
      return const ReferrerFetch.unavailable('platform not supported');
    } on PlatformException catch (e) {
      return ReferrerFetch.unavailable(e.message ?? e.code);
    }
  }

  @override
  Future<Map<String, Object?>> loadState() async {
    try {
      return await _channel.invokeMapMethod<String, Object?>('loadState') ??
          <String, Object?>{};
    } on MissingPluginException {
      return <String, Object?>{};
    } on PlatformException catch (e) {
      PopbrainLogger.e('Could not load SDK state: ${e.message ?? e.code}');
      return <String, Object?>{};
    }
  }

  @override
  Future<void> saveState(Map<String, Object?> changes) async {
    try {
      await _channel.invokeMethod<void>('saveState', changes);
    } on MissingPluginException {
      // Nothing to persist to on an unsupported platform.
    } on PlatformException catch (e) {
      PopbrainLogger.e('Could not persist SDK state: ${e.message ?? e.code}');
    }
  }
}
