# Changelog

## 3.0.1

- Bump the native dependency to `com.github.popbrain-sdk:PopbrainAdsSdk:3.0.1` (latest), so the
  Flutter wrapper ships the same native SDK as the current native and React Native releases. No
  Dart/API changes.

## 3.0.0

Flutter wrapper over the Popbrain Android SDK **3.0.0**, aligned with the React Native wrapper.

- Bridges the native SDK `com.github.popbrain-sdk:PopbrainAdsSdk:3.0.0` (was `1.2.0`); all
  attribution logic lives in the native SDK, unchanged.
- Public API: `trackEvent`, `getClickId`, `setAdvertiserId`, `setLoggingEnabled`,
  `initAnalytics` — identical surface to the React Native wrapper.
- Install attribution runs automatically at app start via the native `ContentProvider` — no
  Dart-side initialisation.
- Nested maps and lists in event params are serialised as real JSON.
- README documents the Play Store campaign URL (`referrer=utm_source%3Dpopbrain`; Popbrain
  injects the `clickId`, do not hardcode it) and the full API.
- Android only. Calls are no-ops on other platforms rather than throwing.

## 0.1.0

Initial release. Flutter wrapper over the Popbrain Android SDK 1.2.0.

- Install attribution runs automatically at app start — no Dart-side initialisation.
- `trackEvent`, `getClickId`, `setAdvertiserId`, `setLoggingEnabled`, `initAnalytics`.
- Nested maps and lists in event params are serialised as real JSON.
- Android only. Calls are no-ops on other platforms rather than throwing.
