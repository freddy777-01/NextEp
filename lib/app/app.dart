import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/notifications/notification_providers.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_mode_provider.dart';
import 'router/app_router.dart';
import 'widgets/nextep_splash_overlay.dart';

/// Root widget for NextEp wiring Material 3 themes, persisted theme mode,
/// playful handwriting splash overlay, local release reminders, and GoRouter.
class NextEpApp extends ConsumerWidget {
  const NextEpApp({
    this.showSplash = true,
    super.key,
  });

  final bool showSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(appRouterProvider);

    // Keep local notifications synchronized with Watch List changes & settings.
    ref.watch(reminderSyncProvider);
    ref.read(notificationServiceProvider).setRouteHandler((route) {
      router.push(route);
    });

    return MaterialApp.router(
      title: 'NextEp',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return NextEpSplashOverlay(
          enabled: showSplash,
          child: child,
        );
      },
    );
  }
}
