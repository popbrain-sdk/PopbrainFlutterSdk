# Changelog

## 0.1.0

Initial release. Flutter wrapper over the Popbrain Android SDK 1.2.0.

- Install attribution runs automatically at app start — no Dart-side initialisation.
- `trackEvent`, `getClickId`, `setAdvertiserId`, `setLoggingEnabled`, `initAnalytics`.
- Nested maps and lists in event params are serialised as real JSON.
- Android only. Calls are no-ops on other platforms rather than throwing.
