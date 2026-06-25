import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_colors.dart';
import '../core/services/push_notification_service.dart';
import '../data/models/auth_session.dart';
import '../features/auth/controllers/auth_controller.dart';
import 'router/app_router.dart';

class UemkasolveApp extends ConsumerStatefulWidget {
  const UemkasolveApp({super.key});

  @override
  ConsumerState<UemkasolveApp> createState() => _UemkasolveAppState();
}

class _UemkasolveAppState extends ConsumerState<UemkasolveApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(_initializePushIfSessionExists);
  }

  Future<void> _initializePushIfSessionExists() async {
    final session = ref.read(authControllerProvider).valueOrNull;
    if (session == null) return;

    await ref.read(pushNotificationServiceProvider).initializeForSession(session);
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    ref.listen<AsyncValue<AuthSession?>>(authControllerProvider, (previous, next) {
      final previousSession = previous?.valueOrNull;
      final currentSession = next.valueOrNull;

      if (currentSession != null && previousSession?.accessToken != currentSession.accessToken) {
        ref.read(pushNotificationServiceProvider).initializeForSession(currentSession);
      }
    });

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'UEMKASolve',
      routerConfig: router,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final systemScale = mediaQuery.textScaler.scale(1);

        // Font sedikit diperbesar, tetapi tetap dikunci agar layout tidak jebol
        // pada emulator/device dengan text size terlalu besar.
        final safeScale = systemScale.clamp(1.03, 1.10).toDouble();

        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(safeScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.blue,
          primary: AppColors.blue,
          secondary: AppColors.teal,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          backgroundColor: Colors.white,
          foregroundColor: AppColors.darkText,
          elevation: 0,
          titleTextStyle: TextStyle(
            color: AppColors.darkText,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          isDense: false,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
