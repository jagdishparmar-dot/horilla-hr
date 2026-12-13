import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/security/session_guard.dart';
import 'core/server_url_provider.dart';
import 'core/theme.dart';
import 'features/app_update/app_update_gate.dart';
import 'features/auth/app_lock.dart';
import 'features/auth/auth_provider.dart';
import 'features/home/home_provider.dart';
import 'features/shell/main_shell.dart';

class ClockMeApp extends ConsumerStatefulWidget {
  const ClockMeApp({super.key});

  @override
  ConsumerState<ClockMeApp> createState() => _ClockMeAppState();
}

class _ClockMeAppState extends ConsumerState<ClockMeApp> {
  late final ValueNotifier<int> _refresh = ValueNotifier(0);
  late final GoRouter _router = buildAppRouter(
    isServerLoaded: () => ref.read(serverUrlProvider).loaded,
    isServerReady: () => ref.read(serverUrlProvider).isReady,
    // Auth/Dio must not be touched until a server URL is ready — otherwise
    // startup flashes StateError: Server URL is not configured.
    isAuthenticated: () {
      if (!ref.read(serverUrlProvider).isReady) return false;
      return ref.read(authProvider).status == AuthStatus.authenticated;
    },
    isAuthUnknown: () {
      if (!ref.read(serverUrlProvider).isReady) return true;
      return ref.read(authProvider).status == AuthStatus.unknown;
    },
    refreshOn: _refresh,
  );

  @override
  void dispose() {
    _refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final server = ref.watch(serverUrlProvider);
    ref.listen(serverUrlProvider, (_, _) => _refresh.value++);

    // Defer auth (and thus Dio) until the stored server URL has loaded.
    if (server.isReady) {
      ref.listen(authProvider, (previous, next) {
        _refresh.value++;
        if (next.status != AuthStatus.unauthenticated) return;
        if (previous?.status == AuthStatus.unauthenticated) return;
        if (ref.exists(shellIndexProvider)) {
          ref.read(shellIndexProvider.notifier).state = 0;
        }
        if (ref.exists(shellVisitedTabsProvider)) {
          ref.read(shellVisitedTabsProvider.notifier).state = {0};
        }
      });

      final auth = ref.watch(authProvider);
      ref.watch(appLockEnabledProvider);
      if (auth.status == AuthStatus.authenticated) {
        ref.watch(mobileHomeProvider);
      }
    }

    return MaterialApp.router(
      title: 'ClockMe',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: _router,
      builder: (context, child) {
        final body = child ?? const SizedBox.shrink();
        if (!server.isReady) return body;
        return AppUpdateGate(child: SessionGuard(child: body));
      },
    );
  }
}
