import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/core/security/session_guard.dart';

void main() {
  test('background session expires at the limit and not before', () {
    final paused = DateTime.utc(2026, 1, 1, 8);
    expect(backgroundSessionExpired(pausedAt: null, now: paused), isFalse);
    expect(
      backgroundSessionExpired(
        pausedAt: paused,
        now: paused
            .add(backgroundSessionLimit)
            .subtract(const Duration(seconds: 1)),
      ),
      isFalse,
    );
    expect(
      backgroundSessionExpired(
        pausedAt: paused,
        now: paused.add(backgroundSessionLimit),
      ),
      isTrue,
    );
  });
}
