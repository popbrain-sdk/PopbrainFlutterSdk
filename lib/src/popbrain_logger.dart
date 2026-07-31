import 'dart:developer' as developer;

/// SDK logging.
///
/// Referrer / clickId data is only emitted when the integrator opts in via
/// `PopbrainAdsSdk.setLoggingEnabled`. Off by default so attribution data never leaks from a
/// release build.
abstract final class PopbrainLogger {
  static const _name = 'PopbrainSDK';

  static bool enabled = false;

  static void d(String message) {
    if (enabled) developer.log(message, name: _name);
  }

  /// Errors carry no attribution data, so they are always logged.
  static void e(String message, [Object? error, StackTrace? stackTrace]) {
    developer.log(
      message,
      name: _name,
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
