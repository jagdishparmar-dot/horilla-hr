import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/dio_client.dart';
import '../../core/auth/session_revocation.dart';
import '../../core/server_url_provider.dart';
import 'auth_repository.dart';
import 'models.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  const AuthState({required this.status, this.session, this.error});

  final AuthStatus status;
  final AuthSession? session;
  final String? error;

  AuthState copyWith({
    AuthStatus? status,
    AuthSession? session,
    String? error,
    bool clearError = false,
    bool clearSession = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      session: clearSession ? null : (session ?? this.session),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._repo, {required bool bootstrap})
    : super(const AuthState(status: AuthStatus.unknown)) {
    if (bootstrap) {
      _bootstrap();
    }
  }

  final AuthRepository _repo;

  Future<void> _bootstrap() async {
    try {
      final has = await _repo.hasSession();
      if (!mounted || state.status != AuthStatus.unknown) return;
      if (!has) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
      var session = await _repo.restoreSession();
      if (session == null) {
        // Older installs only stored tokens — refill capabilities once.
        try {
          final caps = await _repo.fetchCapabilities();
          session = AuthSession(
            employeeId: 0,
            fullName: 'Employee',
            capabilities: caps,
          );
          await _repo.persistSession(session);
        } catch (_) {
          session = null;
        }
      }
      if (!mounted || state.status != AuthStatus.unknown) return;
      state = AuthState(
        status: AuthStatus.authenticated,
        session: session,
      );
    } catch (_) {
      if (!mounted || state.status != AuthStatus.unknown) return;
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  /// Storage was cleared because the server rejected refresh.
  void onSessionRevoked() {
    if (!mounted) return;
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<bool> login(
    String username,
    String password, {
    void Function()? onAttemptFinished,
  }) async {
    state = state.copyWith(clearError: true);
    try {
      final session = await _repo.login(username: username, password: password);
      onAttemptFinished?.call();
      if (!mounted) return true;
      state = AuthState(status: AuthStatus.authenticated, session: session);
      return true;
    } catch (e) {
      onAttemptFinished?.call();
      if (!mounted) return false;
      state = AuthState(
        status: AuthStatus.unauthenticated,
        error: userFacingError(e),
      );
      return false;
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    if (!mounted) return;
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Drops stored tokens without calling logout. Password change already
  /// revokes the refresh token on the server.
  Future<void> signOutLocal() async {
    await _repo.clearLocalSession();
    if (!mounted) return;
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// After a successful face enrolment upload — marks the session as enrolled.
  Future<void> markFaceEnrolled() async {
    final current = state.session;
    if (!mounted || current == null) return;
    final next = current.copyWith(
      faceDetectionImageUrl: 'enrolled',
    );
    await _repo.persistSession(next);
    if (!mounted) return;
    state = state.copyWith(session: next);
  }

  /// Sync company face-detection toggle into the persisted session.
  Future<void> updateFaceDetection({
    required bool enabled,
    String? imageUrl,
  }) async {
    final current = state.session;
    if (!mounted || current == null) return;
    final next = current.copyWith(
      faceDetectionEnabled: enabled,
      faceDetectionImageUrl: imageUrl,
    );
    if (next.faceDetectionEnabled == current.faceDetectionEnabled &&
        next.faceDetectionImageUrl == current.faceDetectionImageUrl) {
      return;
    }
    await _repo.persistSession(next);
    if (!mounted) return;
    state = state.copyWith(session: next);
  }

  /// Fills employee id/name from `/mobile/home/` when the snapshot is incomplete.
  Future<void> enrichFromHome({
    required int employeeId,
    String? fullName,
    String? avatarUrl,
  }) async {
    final current = state.session;
    if (!mounted || current == null || employeeId <= 0) return;
    if (current.employeeId > 0 &&
        (fullName == null || fullName.isEmpty) &&
        avatarUrl == null) {
      return;
    }
    final next = current.copyWith(
      employeeId: current.employeeId > 0 ? current.employeeId : employeeId,
      fullName: (fullName != null && fullName.isNotEmpty)
          ? fullName
          : current.fullName,
      avatarUrl: avatarUrl ?? current.avatarUrl,
    );
    if (next.employeeId == current.employeeId &&
        next.fullName == current.fullName &&
        next.avatarUrl == current.avatarUrl) {
      return;
    }
    await _repo.persistSession(next);
    if (!mounted) return;
    state = state.copyWith(session: next);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final serverReady = ref.watch(serverUrlProvider.select((s) => s.isReady));
  final notifier = AuthNotifier(
    ref.watch(authRepositoryProvider),
    bootstrap: serverReady,
  );
  final sub = ref.watch(sessionRevocationProvider).stream.listen((_) {
    notifier.onSessionRevoked();
  });
  ref.onDispose(sub.cancel);
  return notifier;
});
