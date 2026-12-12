import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_provider.dart';
import '../storage/token_storage.dart';

/// Background time after which a signed-in session is revoked locally
/// and, when the network allows, on the server.
const backgroundSessionLimit = Duration(hours: 12);

bool backgroundSessionExpired({
  required DateTime? pausedAt,
  required DateTime now,
  Duration limit = backgroundSessionLimit,
}) {
  if (pausedAt == null) return false;
  return !now.isBefore(pausedAt.toUtc().add(limit));
}

/// Ends the session after [backgroundSessionLimit] in the background,
/// including when the process was killed while backgrounded.
class SessionGuard extends ConsumerStatefulWidget {
  const SessionGuard({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SessionGuard> createState() => _SessionGuardState();
}

class _SessionGuardState extends ConsumerState<SessionGuard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _enforce();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _markPaused();
      case AppLifecycleState.resumed:
        _enforce();
      case AppLifecycleState.inactive:
        break;
    }
  }

  Future<void> _markPaused() async {
    if (ref.read(authProvider).status != AuthStatus.authenticated) return;
    try {
      await ref
          .read(tokenStorageProvider)
          .writeSessionPausedAt(DateTime.now().toUtc());
    } catch (_) {}
  }

  Future<void> _enforce() async {
    if (!mounted) return;
    if (ref.read(authProvider).status == AuthStatus.unknown) return;
    final storage = ref.read(tokenStorageProvider);
    DateTime? paused;
    try {
      paused = await storage.readSessionPausedAt();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final authenticated =
        ref.read(authProvider).status == AuthStatus.authenticated;
    if (!authenticated) {
      if (paused != null) {
        try {
          await storage.clearSessionPausedAt();
        } catch (_) {}
      }
      return;
    }
    if (backgroundSessionExpired(
      pausedAt: paused,
      now: DateTime.now().toUtc(),
    )) {
      await ref.read(authProvider.notifier).logout();
      return;
    }
    if (paused != null) {
      try {
        await storage.clearSessionPausedAt();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (previous, next) {
      final becameSignedIn =
          previous?.status == AuthStatus.unknown &&
          next.status == AuthStatus.authenticated;
      if (becameSignedIn) {
        Future<void>.microtask(_enforce);
      }
    });
    return widget.child;
  }
}
