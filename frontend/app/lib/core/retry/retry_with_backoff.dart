import 'dart:async';

/// Runs [action] again after each delay while [shouldRetry] accepts the error.
///
/// The last error is rethrown when the attempts are exhausted or when the
/// error is not retryable. This keeps transient network failures from ending
/// the app session while still surfacing permanent errors.
Future<T> retryWithBackoff<T>(
  Future<T> Function() action, {
  List<Duration> delays = const [
    Duration(seconds: 1),
    Duration(seconds: 2),
  ],
  bool Function(Object error)? shouldRetry,
  void Function(Object error, int attempt)? onRetry,
}) async {
  for (var attempt = 0;; attempt++) {
    try {
      return await action();
    } catch (error) {
      final canRetry =
          attempt < delays.length && (shouldRetry?.call(error) ?? true);
      if (!canRetry) rethrow;
      onRetry?.call(error, attempt);
      await Future<void>.delayed(delays[attempt]);
    }
  }
}
