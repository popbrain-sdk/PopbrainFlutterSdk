import 'package:flutter_test/flutter_test.dart';
import 'package:popbrain_ads_sdk/src/analytics_manager.dart';
import 'package:popbrain_ads_sdk/src/api_result.dart';
import 'package:popbrain_ads_sdk/src/conversion_tracker.dart';
import 'package:popbrain_ads_sdk/src/popbrain_storage.dart';
import 'package:popbrain_ads_sdk/src/referrer_parser.dart';

import 'fakes.dart';

void main() {
  late FakePlatform platform;
  late FakeApi api;
  late PopbrainStorage storage;
  late ConversionTracker tracker;

  Future<void> build([Map<String, Object?>? state]) async {
    platform = FakePlatform(state: state);
    api = FakeApi();
    storage = PopbrainStorage(platform);
    await storage.load();
    tracker = ConversionTracker(storage, api, PopbrainAnalyticsManager(storage, api));
  }

  test('an organic install is recorded but never reported', () async {
    await build();
    await tracker.track(
      ReferrerParser.parse('utm_source=google-play&utm_medium=organic'),
    );

    expect(api.gets, isEmpty);
    expect(storage.referrerProcessed, isTrue);
    expect(storage.installReported, isFalse);
  });

  test('a paid install is reported and marked once the server confirms', () async {
    await build();
    await tracker.track(ReferrerParser.parse('utm_source=popbrain&clickId=abc123'));

    expect(api.gets.single.path, 'api/v3/analytics/install/add');
    expect(api.gets.single.query, {'utm_source': 'popbrain', 'clickId': 'abc123'});
    expect(storage.installReported, isTrue);
    expect(storage.clickId, 'abc123');
  });

  test('the whole referrer is forwarded, not just the clickId', () async {
    await build();
    await tracker.track(
      ReferrerParser.parse('utm_source=popbrain&clickId=c1&utm_campaign=diwali&gclid=g1'),
    );

    expect(api.gets.single.query, containsPair('utm_campaign', 'diwali'));
    expect(api.gets.single.query, containsPair('gclid', 'g1'));
  });

  test('a retryable failure leaves the install unmarked for the next launch', () async {
    await build();
    api.getResult = const ApiRetryable('HTTP 500');
    await tracker.track(ReferrerParser.parse('clickId=abc123'));

    expect(storage.installReported, isFalse);
    expect(storage.installAttempts, 1);
  });

  test('a permanent failure stops the cross-launch retry loop', () async {
    await build();
    api.getResult = const ApiPermanent('HTTP 400');
    await tracker.track(ReferrerParser.parse('clickId=abc123'));

    expect(storage.installReported, isFalse);
    // Pinned to the bound so the next launch does not spend another call on the same bad
    // request.
    expect(storage.installAttempts, 10);
  });

  test('an already reported install is not sent again', () async {
    await build({
      PopbrainStorage.keyInstallReported: true,
      PopbrainStorage.keyReferrer: 'clickId=abc123',
    });
    await tracker.reportInstallIfNeeded();

    expect(api.gets, isEmpty);
  });

  test('reporting is abandoned once the attempt bound is reached', () async {
    await build({
      PopbrainStorage.keyInstallAttempts: 10,
      PopbrainStorage.keyReferrer: 'clickId=abc123',
    });
    await tracker.reportInstallIfNeeded();

    expect(api.gets, isEmpty);
  });

  test('a stored organic referrer is never reported on a later launch', () async {
    await build({PopbrainStorage.keyReferrer: 'utm_source=newsletter'});
    await tracker.reportInstallIfNeeded();

    expect(api.gets, isEmpty);
  });
}
