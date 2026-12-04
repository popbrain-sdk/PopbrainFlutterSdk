import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:popbrain_ads_sdk/src/analytics_manager.dart';
import 'package:popbrain_ads_sdk/src/api_result.dart';
import 'package:popbrain_ads_sdk/src/popbrain_storage.dart';

import 'fakes.dart';

void main() {
  late FakeApi api;
  late PopbrainStorage storage;
  late PopbrainAnalyticsManager analytics;

  Future<void> build({String? clickId, String? advertiserId}) async {
    api = FakeApi();
    storage = PopbrainStorage(FakePlatform(state: {
      if (clickId != null) PopbrainStorage.keyClickId: clickId,
      if (advertiserId != null) PopbrainStorage.keyAdvertiserId: advertiserId,
    }));
    await storage.load();
    // Delays are stubbed out so a retry test does not actually wait ten seconds.
    analytics = PopbrainAnalyticsManager(storage, api, delay: (_) async {});
  }

  Map<String, Object?> body(int index) =>
      jsonDecode(api.posts[index].body) as Map<String, Object?>;

  test('a blank event name is dropped, not queued', () async {
    await build(clickId: 'abc');
    analytics.sendEvent('   ');
    await pumpEventQueue();

    expect(api.posts, isEmpty);
    expect(analytics.pendingCount, 0);
  });

  test('an event carries the attribution identity', () async {
    await build(clickId: 'abc', advertiserId: 'adv_9');
    analytics.sendEvent('purchase', {'value': 499, 'currency': 'INR'});
    await pumpEventQueue();

    expect(api.posts.single.path, 'api/v3/pixel/s2s');
    expect(body(0), {
      'value': 499,
      'currency': 'INR',
      'clickId': 'abc',
      'advertiserId': 'adv_9',
      'eventName': 'purchase',
    });
  });

  test('advertiserId is omitted when unknown', () async {
    await build(clickId: 'abc');
    analytics.sendEvent('signup');
    await pumpEventQueue();

    expect(body(0).containsKey('advertiserId'), isFalse);
  });

  test('reserved params cannot re-attribute an event', () async {
    await build(clickId: 'abc');
    analytics.sendEvent('purchase', {
      'clickId': 'hijacked',
      'advertiserId': 'hijacked',
      'eventName': 'hijacked',
      'value': 1,
    });
    await pumpEventQueue();

    expect(body(0)['clickId'], 'abc');
    expect(body(0)['eventName'], 'purchase');
    expect(body(0).containsKey('advertiserId'), isFalse);
    expect(body(0)['value'], 1);
  });

  test('a blank param key is ignored', () async {
    await build(clickId: 'abc');
    analytics.sendEvent('purchase', {'  ': 'x', 'value': 1});
    await pumpEventQueue();

    expect(body(0).containsKey('  '), isFalse);
    expect(body(0)['value'], 1);
  });

  test('an unserialisable param drops itself, not the event', () async {
    await build(clickId: 'abc');
    analytics.sendEvent('purchase', {'bad': double.nan, 'good': 1});
    await pumpEventQueue();

    expect(api.posts, hasLength(1));
    expect(body(0).containsKey('bad'), isFalse);
    expect(body(0)['good'], 1);
  });

  test('events fired before attribution are queued, then flushed', () async {
    await build();
    analytics.sendEvent('early_one');
    analytics.sendEvent('early_two');
    await pumpEventQueue();

    expect(api.posts, isEmpty);
    expect(analytics.pendingCount, 2);

    storage.clickId = 'abc';
    analytics.onAttributionResolved();
    await pumpEventQueue();

    expect(api.posts, hasLength(2));
    expect(analytics.pendingCount, 0);
    expect(body(0)['eventName'], 'early_one');
    expect(body(1)['eventName'], 'early_two');
  });

  test('the pending queue is bounded and drops the oldest event', () async {
    await build();
    for (var i = 0; i < 105; i++) {
      analytics.sendEvent('event_$i');
    }

    expect(analytics.pendingCount, 100);

    storage.clickId = 'abc';
    analytics.onAttributionResolved();
    await pumpEventQueue();

    // The first five were evicted, so the queue starts at event_5.
    expect(body(0)['eventName'], 'event_5');
    expect(api.posts, hasLength(100));
  });

  test('a retryable event is retried twice, then dropped', () async {
    await build(clickId: 'abc');
    api.postResults = [
      const ApiRetryable('HTTP 500'),
      const ApiRetryable('HTTP 500'),
      const ApiRetryable('HTTP 500'),
    ];

    analytics.sendEvent('purchase');
    await pumpEventQueue();

    expect(api.posts, hasLength(3));
  });

  test('a permanent event failure is never retried', () async {
    await build(clickId: 'abc');
    api.postResult = const ApiPermanent('HTTP 400');

    analytics.sendEvent('purchase');
    await pumpEventQueue();

    expect(api.posts, hasLength(1));
  });

  test('initAnalytics rejects a blank clickId', () async {
    await build();
    analytics.initAnalytics('   ');

    expect(storage.clickId, isNull);
  });

  test('initAnalytics sets the ids and releases the queue', () async {
    await build();
    analytics.sendEvent('early');
    analytics.initAnalytics('abc', 'adv_9');
    await pumpEventQueue();

    expect(storage.clickId, 'abc');
    expect(storage.advertiserId, 'adv_9');
    expect(api.posts, hasLength(1));
    expect(body(0)['eventName'], 'early');
  });
}
