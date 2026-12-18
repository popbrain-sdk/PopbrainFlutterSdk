# popbrain_ads_sdk

Flutter plugin for install attribution using the Google Play Install Referrer API.

The plugin reads the `clickId` that Popbrain attaches to the Play Store referrer, reports the
install back to Popbrain so the click can be counted as a conversion, and attributes any
in-app events you send to that same click.

It is a thin bridge over the native [Popbrain Android SDK](https://github.com/popbrain-sdk/PopbrainAdsSdk)
(`3.0.1`) — all the attribution logic lives there, unchanged. This mirrors the React Native
wrapper exactly; both are bridges over the same native SDK, so behaviour is identical across
the two.

## Installation

```yaml
dependencies:
  popbrain_ads_sdk: ^3.0.1
```

The native SDK is published through JitPack, and the plugin declares that repository itself,
so a standard Flutter app needs no Gradle edits.

**Only if** your `android/settings.gradle` uses `dependencyResolutionManagement` with
`RepositoriesMode.FAIL_ON_PROJECT_REPOS`, project-level repositories are ignored and you must
add JitPack there yourself:

```groovy
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://jitpack.io") }
    }
}
```

## 🚀 Quick Start

**Nothing to call.** The native SDK self-initialises on app start via a `ContentProvider`,
reads the install referrer, extracts the `clickId` and reports the install automatically —
before Flutter has even attached. Adding the dependency is the whole integration.

The install is reported **once per device** — it is only marked as sent after the server
confirms it, so an install that happens offline is retried on the next launch.

## 📊 In-app events

```dart
import 'package:popbrain_ads_sdk/popbrain_ads_sdk.dart';

await PopbrainAdsSdk.trackEvent('purchase', {
  'value': 499,
  'currency': 'INR',
});
```

`eventName` is **mandatory** — a blank or whitespace-only name is rejected and the event is
dropped rather than sent.

Events fired before the referrer has been read are queued in memory and sent as soon as the
`clickId` is known, so an event at app start is not lost.

`clickId`, `advertiserId` and `eventName` are reserved — passing them in the params map is
ignored, so an event can never be re-attributed to a different click.

Null values are stripped from the params map. Nested maps and lists are serialised as real
JSON objects and arrays:

```dart
await PopbrainAdsSdk.trackEvent('purchase', {
  'value': 499,
  'items': [
    {'sku': 'pro_monthly', 'qty': 1},
  ],
});
```

## ⚙️ Optional configuration

```dart
// Only if your advertiser id does not arrive in the referrer
await PopbrainAdsSdk.setAdvertiserId('your_advertiser_id');

// The clickId this install was attributed to (null when organic)
final clickId = await PopbrainAdsSdk.getClickId();

// Referrer/clickId logging — keep off in release builds
await PopbrainAdsSdk.setLoggingEnabled(kDebugMode);
```

If you already know the ids out of band, the explicit entry point still works:

```dart
await PopbrainAdsSdk.initAnalytics('your_click_id', 'your_advertiser_id');
```

### Reading `getClickId` too early

The referrer lookup runs off the main thread at app start, so a call in the first frame can
return `null` and then a real value moments later. **Do not treat an early `null` as
"organic install"** — re-read it, or only act on it once you have a value.

## API

| Method | Returns | Notes |
| --- | --- | --- |
| `trackEvent(eventName, [params])` | `Future<void>` | `eventName`: 2–40 letters/digits/underscore. `params` values string / number / bool; nested maps & lists are serialised as real JSON. `clickId`, `advertiserId`, `eventName` are reserved and ignored in `params`; nulls are stripped. |
| `getClickId()` | `Future<String?>` | 24-char click id, or `null` for an organic install (see the early-read note above). |
| `setAdvertiserId(id)` | `Future<void>` | Optional; only needed when the advertiser id does not arrive in the referrer. |
| `setLoggingEnabled(enabled)` | `Future<void>` | Logcat debug output on/off. |
| `initAnalytics(clickId, [advertiserId])` | `Future<void>` | Manual attribution when the clickId is not from the Play Install Referrer. `clickId` must be 24-char; a blank one is rejected. Flushes any queued events. |

On non-Android platforms every method is a no-op and `getClickId()` resolves to `null`.

## Play Store URL for your Popbrain campaign

The SDK attributes an install only if the Popbrain `clickId` reaches the app. Google Play
forwards **only the `referrer` parameter** of the store link, so your campaign's target URL
must carry a `referrer`. **Popbrain injects the `clickId` into it on every click — you do not
hardcode it.**

Recommended target URL (replace the package name):

```
https://play.google.com/store/apps/details?id=com.your.app&referrer=utm_source%3Dpopbrain
```

| Target URL `referrer` | App receives | Counted |
| --- | --- | --- |
| `utm_source%3Dpopbrain` | `utm_source=popbrain&clickId=…` | ✅ Yes (recommended) |
| `clickId%3D{CLICK_ID}` (url-encoded `clickId=<id>`) | `clickId=…` | ✅ Yes |
| `{CLICK_ID}` (bare 24-hex id) | the bare clickId | ✅ Yes |
| (no `referrer`) | `utm_source=google-play&utm_medium=organic` | ❌ No — looks organic |
| `market://…`, a short link or your own redirect | `referrer` usually lost | ❌ Not supported |

Rules for the `referrer` value:

- **URL-encode** it: write `=` as `%3D` and `&` as `%26`, else Play cuts the value at the
  first `&` and drops the rest.
- Don't hardcode your own `clickId` / `click_id` / `utm_clickId` — Popbrain sets them.
- At most 20 extra key/value pairs; keys ≤ 60 chars, values ≤ 400 chars.

Without a valid click id the install is treated as **organic** and nothing is sent to the
server.

## 📱 Platform support

| Platform | Supported |
|----------|-----------|
| Android  | ✅ (minSdk 21) |
| iOS      | ❌ |

Install-referrer attribution is a Play Store mechanism with no iOS equivalent — iOS would need
SKAdNetwork or Apple Search Ads Attribution, which is a different design entirely.

Every method is a **safe no-op** on non-Android platforms rather than throwing
`MissingPluginException`, so shared Dart code needs no `Platform.isAndroid` guards.
`getClickId` returns `null` there.

## Example

```bash
cd example
flutter run
```

A referrer only exists on a build actually installed from the Play Store, so a locally
installed debug build shows `clickId: null`. To test attribution end to end, install a build
through Play (internal testing track) from a Popbrain click link.

## Development

```bash
flutter pub get
flutter analyze
flutter test
```

The Dart tests cover the public API and the MethodChannel argument shape against a mock
channel; they do not exercise the native SDK.
