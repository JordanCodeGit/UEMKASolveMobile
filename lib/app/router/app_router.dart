import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_colors.dart';
import '/core/widgets/main_shell.dart';
import '/data/models/transaction_model.dart';
import '/features/auth/controllers/auth_controller.dart';
import '/features/auth/screens/forgot_password_screen.dart';
import '/features/auth/screens/login_screen.dart';
import '/features/auth/screens/register_screen.dart';
import '/features/auth/screens/verify_email_screen.dart';
import '/features/transactions/transaction_form_screen.dart';
import '/features/splash/splash_screen.dart';

final _routerRefreshProvider = Provider<_RouterRefreshNotifier>((ref) {
  return _RouterRefreshNotifier(ref);
});

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ref.watch(_routerRefreshProvider);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final session = authState.valueOrNull;
      final location = state.matchedLocation;

      final isSplashRoute = location == '/splash';
      final isLoadingRoute = location == '/loading';

      final isAuthRoute = location == '/login' ||
          location == '/register' ||
          location == '/forgot-password' ||
          location == '/verify-email';

      final isLoggedIn = session != null;

      // Penting:
      // Saat proses register/forgot/reset sedang loading,
      // jangan paksa pindah ke /loading kalau sedang berada di halaman auth.
      // Ini mencegah RegisterScreen terpental sebelum context.go('/verify-email').
      if (authState.isLoading) {
        if (isSplashRoute || isAuthRoute) return null;
        return isLoadingRoute ? null : '/loading';
      }

      if (isLoggedIn) {
        if (isSplashRoute) return null;

        final role = (session.user.role ?? '').toLowerCase().trim();
        final isSekretaris = role == 'sekretaris';

        if (isSekretaris && location == '/home') {
          return '/cashbook';
        }

        if (isSekretaris && location == '/members') {
          return '/category';
        }

        if (isLoadingRoute || isAuthRoute) {
          return isSekretaris ? '/cashbook' : '/home';
        }

        return null;
      }

      if (!isLoggedIn) {
        if (isSplashRoute) {
          return null;
        }

        if (isLoadingRoute) {
          return '/login';
        }

        if (!isAuthRoute) {
          return '/login';
        }

        return null;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/loading',
        builder: (context, state) => const _LoadingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) {
          final email = state.uri.queryParameters['email'] ?? '';

          return VerifyEmailScreen(email: email);
        },
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const MainShell(initialIndex: 0),
      ),
      GoRoute(
        path: '/cashbook',
        builder: (context, state) => MainShell(
          initialIndex: _isSekretarisRoute(ref) ? 0 : 1,
        ),
      ),
      GoRoute(
        path: '/category',
        builder: (context, state) => MainShell(
          initialIndex: _isSekretarisRoute(ref) ? 1 : 2,
        ),
      ),
      GoRoute(
        path: '/members',
        builder: (context, state) => const MainShell(initialIndex: 2),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => MainShell(
          initialIndex: _isOwnerRoute(ref) ? 3 : 2,
        ),
      ),
      GoRoute(
        path: '/transactions/create',
        pageBuilder: (context, state) {
          final extra = state.extra;
          final initialReceiptPath = extra is String
              ? extra
              : extra is Map
                  ? extra['initialReceiptPath'] as String?
                  : null;
          final initialTransaction = extra is Map
              ? extra['transaction'] as TransactionModel?
              : null;
          final initialScan = initialTransaction == null &&
              initialReceiptPath == null && state.uri.queryParameters['scan'] == '1';

          return CustomTransitionPage<void>(
            key: state.pageKey,
            opaque: false,
            barrierDismissible: true,
            barrierColor: Colors.black.withValues(alpha: 0.58),
            child: TransactionFormScreen(
              initialScan: initialScan,
              initialReceiptPath: initialReceiptPath,
              initialTransaction: initialTransaction,
            ),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic,
              );

              return FadeTransition(
                opacity: curved,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
                  child: child,
                ),
              );
            },
          );
        },
      ),
    ],
  );
});

String _normalizedRole(Ref ref) {
  return (ref.read(authControllerProvider).valueOrNull?.user.role ?? '')
      .toLowerCase()
      .trim();
}

bool _isSekretarisRoute(Ref ref) {
  return _normalizedRole(ref) == 'sekretaris';
}

bool _isOwnerRoute(Ref ref) {
  final role = _normalizedRole(ref);

  if (role.isEmpty) return true;

  return role == 'owner' || role == 'admin' || role == 'pemilik';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(this.ref) {
    ref.listen(
      authControllerProvider,
      (_, __) => notifyListeners(),
    );
  }

  final Ref ref;
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: Center(
        child: CircularProgressIndicator(
          color: AppColors.blue,
        ),
      ),
    );
  }
}