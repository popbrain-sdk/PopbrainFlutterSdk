import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popbrain_ads_sdk/popbrain_ads_sdk.dart';
import 'package:popbrain_ads_sdk/src/popbrain_ads_sdk_method_channel.dart';
import 'package:popbrain_ads_sdk/src/popbrain_ads_sdk_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _FakePopbrainAdsSdk
    with MockPlatformInterfaceMixin
    implements PopbrainAdsSdkPlatform {
  final calls = <(String, List<Object?>)>[];

  String? clickIdToReturn;

  @override
  Future<void> trackEvent(String eventName, Map<String, Object?>? params) async {
    calls.add(('trackEvent', [eventName, params]));
  }

  @override
  Future<String?> getClickId() async {
    calls.add(('getClickId', []));
    return clickIdToReturn;
  }

  @override
  Future<void> setAdvertiserId(String advertiserId) async {
    calls.add(('setAdvertiserId', [advertiserId]));
  }

  @override
  Future<void> setLoggingEnabled(bool enabled) async {
    calls.add(('setLoggingEnabled', [enabled]));
  }

  @override
  Future<void> initAnalytics(String clickId, String? advertiserId) async {
    calls.add(('initAnalytics', [clickId, advertiserId]));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PopbrainAdsSdk forwards to the platform', () {
    late _FakePopbrainAdsSdk fake;

    setUp(() {
      fake = _FakePopbrainAdsSdk();
      PopbrainAdsSdkPlatform.instance = fake;
    });

    test('trackEvent passes the name and params through', () async {
      await PopbrainAdsSdk.trackEvent('purchase', {'value': 499});
      final call = fake.calls.single;
      expect(call.$1, 'trackEvent');
      expect(call.$2, ['purchase', {'value': 499}]);
    });

    test('trackEvent params are optional', () async {
      await PopbrainAdsSdk.trackEvent('signup');
      final call = fake.calls.single;
      expect(call.$1, 'trackEvent');
      expect(call.$2, ['signup', null]);
    });

    test('getClickId returns the platform value', () async {
      fake.clickIdToReturn = 'abc123';
      expect(await PopbrainAdsSdk.getClickId(), 'abc123');
    });

    test('getClickId is null for an organic install', () async {
      expect(await PopbrainAdsSdk.getClickId(), isNull);
    });

    test('initAnalytics advertiserId is optional', () async {
      await PopbrainAdsSdk.initAnalytics('click-1');
      final call = fake.calls.single;
      expect(call.$1, 'initAnalytics');
      expect(call.$2, ['click-1', null]);
    });
  });

  group('MethodChannelPopbrainAdsSdk', () {
    final platform = MethodChannelPopbrainAdsSdk();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(platform.methodChannel, null);
    });

    test('sends the arguments the Kotlin side reads by name', () async {
      MethodCall? received;
      messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
        received = call;
        return null;
      });

      await platform.trackEvent('purchase', {'value': 499});

      expect(received!.method, 'trackEvent');
      expect(received!.arguments, {
        'eventName': 'purchase',
        'params': {'value': 499},
      });
    });

    test('getClickId decodes the channel reply', () async {
      messenger.setMockMethodCallHandler(
        platform.methodChannel,
        (call) async => 'abc123',
      );

      expect(await platform.getClickId(), 'abc123');
    });

    // Without a registered handler the channel throws MissingPluginException, which is
    // exactly what a non-Android platform sees. Calls must degrade to a no-op there rather
    // than crash an app that shares this Dart code across platforms.
    test('degrades to a no-op when no platform implementation is registered',
        () async {
      await expectLater(platform.trackEvent('purchase', null), completes);
      expect(await platform.getClickId(), isNull);
      await expectLater(platform.setLoggingEnabled(true), completes);
    });
  });
}
