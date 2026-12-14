import 'package:flutter_test/flutter_test.dart';
import 'package:siao/core/retry/retry_with_backoff.dart';

void main() {
  test('retries retryable failures and returns the later success', () async {
    var calls = 0;
    final result = await retryWithBackoff(
      () async {
        calls++;
        if (calls < 3) throw Exception('offline');
        return 'ok';
      },
      delays: const [Duration.zero, Duration.zero],
    );

    expect(result, 'ok');
    expect(calls, 3);
  });

  test('does not retry an error the caller rejects', () async {
    var calls = 0;
    await expectLater(
      retryWithBackoff(
        () async {
          calls++;
          throw StateError('invalid session');
        },
        delays: const [Duration.zero, Duration.zero],
        shouldRetry: (_) => false,
      ),
      throwsStateError,
    );

    expect(calls, 1);
  });

  test('rethrows the last error when the attempts are exhausted', () async {
    var calls = 0;
    await expectLater(
      retryWithBackoff(
        () async {
          calls++;
          throw Exception('still offline');
        },
        delays: const [Duration.zero, Duration.zero],
      ),
      throwsException,
    );

    expect(calls, 3);
  });
}
