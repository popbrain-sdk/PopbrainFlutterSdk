# Changelog

## 0.1.0

Initial release — a standalone Dart implementation of Popbrain install attribution.

- Install attribution via the Google Play Install Referrer, reported once per device.
- `initialize`, `trackEvent`, `getClickId`, `setAdvertiserId`, `setLoggingEnabled`,
  `initAnalytics`.
- Attribution logic, HTTP, the event queue and the retry policy are all in Dart. Native code is
  limited to the Play Install Referrer service, the key/value store and the legacy install
  broadcast.
- No third-party dependencies on either side beyond Google's Install Referrer library.
- Storage is compatible with the native Android SDK's, so an app migrating from it does not
  re-report its install.
- Android only. Calls are no-ops on other platforms rather than throwing.
