import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/security/session_guard.dart';
import 'core/server_url_provider.dart';
import 'core/theme.dart';
import 'features/auth/app_lock.dart';
import 'features/auth/auth_provider.dart';
import 'features/home/home_provider.dart';
import 'features/shell/main_shell.dart';

class HorillaApp extends ConsumerStatefulWidget {
  const HorillaApp({super.key});

  @override
  ConsumerState<HorillaApp> createState() => _HorillaAppState();
}

class _HorillaAppState extends ConsumerState<HorillaApp> {
  late final ValueNotifier<int> _refresh = ValueNotifier(0);
  late final GoRouter _router = buildAppRouter(
    isServerLoaded: () => ref.read(serverUrlProvider).loaded,
    isServerReady: () => ref.read(serverUrlProvider).isReady,
    isAuthenticated: () =>
        ref.read(authProvider).status == AuthStatus.authenticated,
    isAuthUnknown: () => ref.read(authProvider).status == AuthStatus.unknown,
    refreshOn: _refresh,
  );

  @override
  void dispose() {
    _refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(serverUrlProvider, (_, _) => _refresh.value++);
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

    // Warm home once signed in (same as before MaterialApp.router).
    final auth = ref.watch(authProvider);
    ref.watch(appLockEnabledProvider);
    if (auth.status == AuthStatus.authenticated) {
      ref.watch(mobileHomeProvider);
    }

    return MaterialApp.router(
      title: 'ClockMe',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: _router,
      builder: (context, child) {
        final ready = ref.read(serverUrlProvider).isReady;
        final body = child ?? const SizedBox.shrink();
        return ready ? SessionGuard(child: body) : body;
      },
    );
  }
}
