import 'dart:collection';
import 'dart:convert';

import 'api_result.dart';
import 'popbrain_api_client.dart';
import 'popbrain_logger.dart';
import 'popbrain_storage.dart';

class _PendingEvent {
  const _PendingEvent(this.name, this.params);

  final String name;
  final Map<String, Object?>? params;
}

class PopbrainAnalyticsManager {
  PopbrainAnalyticsManager(
    this._storage,
    this._api, {
    List<Duration> retryDelays = const [Duration(seconds: 2), Duration(seconds: 8)],
    Future<void> Function(Duration)? delay,
  })  : _retryDelays = retryDelays,
        _delay = delay ?? Future<void>.delayed;

  static const _maxPendingEvents = 100;
  static const _s2sPath = 'api/v3/pixel/s2s';

  /// Retries for a transient event failure, with backoff. Permanent failures never retry.
  static const _maxEventRetries = 2;

  /// Reserved payload keys that caller-supplied params must never overwrite.
  static const _reservedKeys = {'clickId', 'advertiserId', 'eventName'};

  final PopbrainStorage _storage;
  final PopbrainApi _api;
  final List<Duration> _retryDelays;
  final Future<void> Function(Duration) _delay;

  final Queue<_PendingEvent> _pending = Queue<_PendingEvent>();

  int get pendingCount => _pending.length;

  /// Explicit initialisation, kept for integrators who already know their ids. The SDK also
  /// resolves both from the install referrer automatically, so calling this is optional.
  void initAnalytics(String clickId, [String? advertiserId]) {
    // A blank clickId would still satisfy the null check in sendEvent, so every later event
    // would ship with an empty attribution key. Reject it here instead.
    final id = clickId.trim();
    if (id.isEmpty) {
      PopbrainLogger.e('clickId is required, ignoring initAnalytics call');
      return;
    }

    _storage.clickId = id;
    final advertiser = advertiserId?.trim();
    if (advertiser != null && advertiser.isNotEmpty) {
      _storage.advertiserId = advertiser;
    }
    flushPending();
  }

  /// Called once the referrer has been parsed, to release any events queued before that.
  void onAttributionResolved() => flushPending();

  void sendEvent(String eventName, [Map<String, Object?>? extraParams]) {
    // eventName is mandatory. Dropped here rather than queued/sent, so a blank name can never
    // reach the server and create an unattributable event row.
    final name = eventName.trim();
    if (name.isEmpty) {
      PopbrainLogger.e('Event name is required, dropping event');
      return;
    }

    final clickId = _storage.clickId;
    if (clickId == null || clickId.isEmpty) {
      // The referrer lookup is asynchronous, so an event fired at app start can arrive before
      // the clickId exists. Queue it rather than dropping it on the floor.
      _queue(name, extraParams);
      return;
    }
    _fireAndForget(_dispatch(name, extraParams, clickId, _storage.advertiserId, 0));
  }

  void _queue(String eventName, Map<String, Object?>? extraParams) {
    if (_pending.length >= _maxPendingEvents) {
      _pending.removeFirst();
      PopbrainLogger.e('Pending event queue full, dropping oldest event');
    }
    _pending.addLast(_PendingEvent(eventName, extraParams));
    PopbrainLogger.d("Queued event '$eventName' until attribution resolves");
  }

  void flushPending() {
    final clickId = _storage.clickId;
    if (clickId == null || clickId.isEmpty) return;
    if (_pending.isEmpty) return;

    final advertiserId = _storage.advertiserId;
    final drained = List<_PendingEvent>.of(_pending);
    _pending.clear();

    PopbrainLogger.d('Flushing ${drained.length} queued event(s)');
    for (final event in drained) {
      _fireAndForget(_dispatch(event.name, event.params, clickId, advertiserId, 0));
    }
  }

  Future<void> _dispatch(
    String eventName,
    Map<String, Object?>? extraParams,
    String clickId,
    String? advertiserId,
    int attempt,
  ) async {
    final String body;
    try {
      body = _buildBody(eventName, extraParams, clickId, advertiserId);
    } catch (error, stackTrace) {
      PopbrainLogger.e("Could not build event '$eventName'", error, stackTrace);
      return;
    }

    final result = await _api.postJson(_s2sPath, body, "Event '$eventName'");
    if (result is! ApiRetryable) return;

    if (attempt < _maxEventRetries) {
      final delay = _retryDelays[attempt];
      PopbrainLogger.d("Retrying event '$eventName' in ${delay.inSeconds}s");
      await _delay(delay);
      await _dispatch(eventName, extraParams, clickId, advertiserId, attempt + 1);
    } else {
      PopbrainLogger.e("Event '$eventName' dropped after ${attempt + 1} attempts");
    }
  }

  String _buildBody(
    String eventName,
    Map<String, Object?>? extraParams,
    String clickId,
    String? advertiserId,
  ) {
    final json = <String, Object?>{};

    // Caller params go in first, then the reserved identity fields, so a custom "clickId" key
    // can never change which click an event is attributed to.
    if (extraParams != null) {
      for (final entry in extraParams.entries) {
        final key = entry.key;
        if (_reservedKeys.contains(key)) {
          PopbrainLogger.e("Ignoring reserved param '$key' in event '$eventName'");
          continue;
        }
        if (key.trim().isEmpty) {
          PopbrainLogger.e("Ignoring blank param key in event '$eventName'");
          continue;
        }
        try {
          // jsonEncode rejects NaN/Infinity and any non-encodable object — probe the one
          // param so a bad value drops itself rather than the whole event.
          jsonEncode(entry.value);
        } catch (_) {
          PopbrainLogger.e(
            "Ignoring unserialisable param '$key' in event '$eventName'",
          );
          continue;
        }
        json[key] = entry.value;
      }
    }

    json['clickId'] = clickId;
    if (advertiserId != null) json['advertiserId'] = advertiserId;
    json['eventName'] = eventName;

    return jsonEncode(json);
  }
}

/// Events are fire-and-forget from the caller's point of view, so nothing awaits [future].
/// The error handler is what keeps a failed send from surfacing as an unhandled async error in
/// the host app's zone — an SDK must not crash the app that embeds it.
void _fireAndForget(Future<void> future) {
  future.catchError((Object error, StackTrace stackTrace) {
    PopbrainLogger.e('Unhandled SDK failure', error, stackTrace);
  });
}
