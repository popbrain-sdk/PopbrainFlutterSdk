# popbrain_ads_sdk

Install attribution for Flutter apps, using the Google Play Install Referrer API.

The SDK reads the `clickId` that Popbrain attaches to the Play Store referrer, reports the
install back to Popbrain so the click can be counted as a conversion, and attributes any
in-app events you send to that same click.

This is a **standalone implementation**, not a wrapper. Referrer parsing, the attribution
state machine, install reporting, the event queue and the retry logic are all written in Dart.
The native side does only what Dart cannot: bind to the Play Install Referrer service, hold the
key/value store, and receive the legacy install broadcast.

## Installation

```yaml
dependencies:
  popbrain_ads_sdk: ^0.1.0
```

No Gradle edits, no extra repositories. The plugin has **no third-party dependencies** — not on
the Dart side, and only Google's own Install Referrer library on the Android side. An
attribution SDK that pulls in an HTTP or serialisation package forces a version constraint on
every app that embeds it; `dart:io` and `dart:convert` cover everything this SDK needs.

## 🚀 Quick Start

Call `initialize()` once, as early as you can:

```dart
import 'package:popbrain_ads_sdk/popbrain_ads_sdk.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PopbrainAdsSdk.initialize();
  runApp(const MyApp());
}
```

That reads the install referrer, extracts the `clickId` and reports the install. It is safe to
call more than once; the work runs only on the first call.

The install is reported **once per device** — it is only marked as sent after the server
confirms it, so an install that happens offline is retried on the next launch. A permanently
rejected install stops retrying after 10 launches rather than calling the API forever.

## 📊 In-app events

```dart
PopbrainAdsSdk.trackEvent('purchase', {
  'value': 499,
  'currency': 'INR',
});
```

`eventName` is **mandatory** — a blank or whitespace-only name is rejected and the event is
dropped rather than sent.

Events fired before the referrer has been read are queued in memory (up to 100, oldest
dropped) and sent as soon as the `clickId` is known, so an event at app start is not lost.

`clickId`, `advertiserId` and `eventName` are reserved — passing them in the params map is
ignored, so an event can never be re-attributed to a different click. A param whose value
cannot be JSON-encoded (`double.nan`, say) drops itself rather than the whole event.

A failed event is retried twice, after 2s and 8s, but only when the failure is transient — a
4xx is never retried.

## ⚙️ Optional configuration

```dart
// Only if your advertiser id does not arrive in the referrer
PopbrainAdsSdk.setAdvertiserId('your_advertiser_id');

// The clickId this install was attributed to (null when organic)
final clickId = PopbrainAdsSdk.getClickId();

// Referrer/clickId logging — keep off in release builds
PopbrainAdsSdk.setLoggingEnabled(kDebugMode);
```

If you already know the ids out of band, the explicit entry point still works:

```dart
PopbrainAdsSdk.initAnalytics('your_click_id', 'your_advertiser_id');
```

### Reading `getClickId` too early

`getClickId()` is synchronous and reads cached state, so it returns `null` until
`initialize()` has completed. **Do not treat an early `null` as "organic install"** — await
`initialize()` first, or re-read later.

## 📱 Platform support

| Platform | Supported |
|----------|-----------|
| Android  | ✅ (minSdk 21) |
| iOS      | ❌ |

Install-referrer attribution is a Play Store mechanism with no iOS equivalent — iOS would need
SKAdNetwork or Apple Search Ads Attribution, which is a different design entirely.

Every method is a **safe no-op** on non-Android platforms rather than throwing, so shared Dart
code needs no `Platform.isAndroid` guards. `getClickId()` returns `null` there.

## Migrating from the native Android SDK

An app that previously shipped `com.github.popbrain-sdk:PopbrainAdsSdk` can drop it and add
this plugin instead. The store name (`popbrain_sdk_prefs`) and all keys match the native SDK's,
so `referrer_processed` and `install_reported` carry over and the install is **not** reported a
second time.

The one behavioural difference: the native SDK self-starts from a `ContentProvider` and needs
no call at all. Here the logic lives in Dart, which cannot run before the Flutter engine
exists, so `initialize()` has to be called from `main()`.

## Architecture

| Concern | Where |
|---|---|
| Referrer parsing, attribution flags | Dart — `ReferrerParser`, `ConversionTracker` |
| Install reporting, retry/give-up policy | Dart — `ConversionTracker`, `ApiResult` |
| Event queue, backoff, payload building | Dart — `PopbrainAnalyticsManager` |
| HTTP | Dart — `dart:io` `HttpClient` |
| Play Install Referrer service | Kotlin — unavoidable |
| Key/value store | Kotlin — the broadcast receiver needs it with no engine running |
| Legacy `INSTALL_REFERRER` broadcast | Kotlin — parks the raw referrer for the next launch |

The backend environment is a single constant in `lib/src/popbrain_env.dart`. **Switch it before
publishing.**

## Development

```bash
flutter pub get
flutter analyze
flutter test
```

The Dart tests cover the referrer parser, the retry classification, the install pipeline and
the event queue against fake platform and API layers — no engine, no network.

```bash
cd example
flutter run
```

A referrer only exists on a build actually installed from the Play Store, so a locally
installed debug build shows `clickId: null`. To test attribution end to end, install through
Play (internal testing track) from a Popbrain click link.
