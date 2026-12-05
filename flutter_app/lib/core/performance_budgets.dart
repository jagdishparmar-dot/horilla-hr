/// Interim client performance budgets for ClockMe mobile (checklist **6.0**).
///
/// Field p95/p99 against production backends is still deferred. These values
/// are the v1 guardrails the app and automated smoke tests enforce.
class PerformanceBudgets {
  PerformanceBudgets._();

  /// Dio connect timeout — must match [dio_client] BaseOptions.
  static const apiConnectTimeout = Duration(seconds: 20);

  /// Dio receive timeout — must match [dio_client] BaseOptions.
  static const apiReceiveTimeout = Duration(seconds: 30);

  /// Target: after a successful home API payload is available, first useful
  /// content (greeting / check-in) should be on screen within this wall time
  /// in widget tests (generous for CI machines). Production target is tighter
  /// (~500ms on mid-tier phones) once field measurement exists.
  static const homeFirstContent = Duration(seconds: 3);

  /// Documented interim API latency SLO (client-observed), pending field
  /// measurement: p95 under this for interactive GETs on a healthy network.
  static const interactiveGetP95Target = Duration(milliseconds: 1500);
}
