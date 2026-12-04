/// The one place the backend environment is selected.
///
/// ```
/// ┌──────────────────────────────────────────────────────────────────────────┐
/// │  SWITCH THIS BEFORE PUBLISHING                                           │
/// │                                                                          │
/// │  Test build   → https://devserver.popbrain.ai/                           │
/// │  Production   → https://server.popbrain.ai/                              │
/// └──────────────────────────────────────────────────────────────────────────┘
/// ```
///
/// Endpoints reached from this base:
///  - `api/v3/analytics/install/add?clickId={clickId}` — install conversion
///  - `api/v3/pixel/s2s`                               — in-app events (JSON POST)
///
/// The URL is baked into the published package, so it must match the target before the
/// release is cut. Keeping it as a single constant means the switch is one line and
/// greppable.
abstract final class PopbrainEnv {
  static const testBaseUrl = 'https://devserver.popbrain.ai/';
  static const productionBaseUrl = 'https://server.popbrain.ai/';

  /// Currently: PRODUCTION
  static const baseUrl = productionBaseUrl;
}
