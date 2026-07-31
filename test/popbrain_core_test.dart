import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:popbrain_ads_sdk/src/popbrain_core.dart';
import 'package:popbrain_ads_sdk/src/popbrain_platform.dart';
import 'package:popbrain_ads_sdk/src/popbrain_storage.dart';

import 'fakes.dart';

void main() {
  test('a referrer already processed does not bind to the Play service again', () async {
    final platform = FakePlatform(state: {
      PopbrainStorage.keyReferrerProcessed: true,
      PopbrainStorage.keyReferrer: 'utm_source=popbrain&clickId=abc123',
      PopbrainStorage.keyInstallReported: true,
    });
    final api = FakeApi();

    await PopbrainCore(platform: platform, api: api).initialize();

    // Re-binding on every launch is what would report a fresh install conversion each time
    // the app starts.
    expect(platform.fetchCount, 0);
    expect(api.gets, isEmpty);
  });

  test('a fresh install reads the referrer and reports it', () async {
    final platform = FakePlatform()
      ..fetchResult = const ReferrerFetch.available('utm_source=popbrain&clickId=abc123');
    final api = FakeApi();
    final core = PopbrainCore(platform: platform, api: api);

    await core.initialize();

    expect(platform.fetchCount, 1);
    expect(api.gets.single.query, containsPair('clickId', 'abc123'));
    expect(core.clickId, 'abc123');
    expect(platform.state[PopbrainStorage.keyInstallReported], isTrue);
  });

  test('an unavailable referrer is not recorded as an organic install', () async {
    final platform = FakePlatform()
      ..fetchResult = const ReferrerFetch.unavailable('service disconnected');
    final core = PopbrainCore(platform: platform, api: FakeApi());

    await core.initialize();

    // Persisting "processed" here would permanently misclassify a paid install after one
    // transient Play Store failure.
    expect(core.storage.referrerProcessed, isFalse);
    expect(platform.state[PopbrainStorage.keyReferrerProcessed], isNull);
  });

  test('a parked broadcast referrer is consumed and cleared', () async {
    final platform = FakePlatform(state: {
      PopbrainStorage.keyBroadcastReferrer: 'utm_source=popbrain&clickId=bcast1',
    });
    final api = FakeApi();

    await PopbrainCore(platform: platform, api: api).initialize();

    expect(platform.fetchCount, 0, reason: 'the parked broadcast is authoritative');
    expect(api.gets.single.query, containsPair('clickId', 'bcast1'));
    expect(platform.state[PopbrainStorage.keyBroadcastReferrer], isNull);
  });

  test('initialize does its work only once', () async {
    final platform = FakePlatform()
      ..fetchResult = const ReferrerFetch.available('clickId=abc123');
    final core = PopbrainCore(platform: platform, api: FakeApi());

    await core.initialize();
    await core.initialize();

    expect(platform.fetchCount, 1);
  });

  test('an event fired before initialize is flushed once attribution resolves', () async {
    final platform = FakePlatform()
      ..fetchResult = const ReferrerFetch.available('clickId=abc123');
    final api = FakeApi();
    final core = PopbrainCore(platform: platform, api: api);

    core.trackEvent('early');
    expect(api.posts, isEmpty);

    await core.initialize();
    await pumpEventQueue();

    expect(api.posts, hasLength(1));
    expect(
      jsonDecode(api.posts.single.body),
      containsPair('eventName', 'early'),
    );
  });

  test('setAdvertiserId before initialize survives the state load', () async {
    final platform = FakePlatform()
      ..fetchResult = const ReferrerFetch.unavailable('no play store');
    final core = PopbrainCore(platform: platform, api: FakeApi());

    core.setAdvertiserId('adv_explicit');
    await core.initialize();

    expect(core.storage.advertiserId, 'adv_explicit');
  });

  test('setAdvertiserId rejects a blank id', () async {
    final core = PopbrainCore(platform: FakePlatform(), api: FakeApi());
    await core.initialize();

    core.setAdvertiserId('   ');

    expect(core.storage.advertiserId, isNull);
  });
}
