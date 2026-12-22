import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/app/presentation/screens/account_screen.dart';
import '../features/app/presentation/screens/change_password_screen.dart';
import '../features/app/presentation/screens/home_screen.dart';
import '../features/app/presentation/screens/new_request_screen.dart';
import '../features/app/presentation/screens/notice_preferences_screen.dart';
import '../features/app/presentation/screens/notices_screen.dart';
import '../features/app/presentation/screens/requests_screen.dart';
import '../features/app/presentation/screens/select_tenant_screen.dart';
import '../features/auth/presentation/screens/boot_screen.dart';
import '../features/auth/presentation/screens/forgot_password_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/reset_password_screen.dart';
import '../features/auth/providers/auth_provider.dart';
import '../shared/widgets/employee_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen<AuthState>(authProvider, (previous, next) {
    if (previous?.ready != next.ready ||
        previous?.accessToken != next.accessToken ||
        previous?.user?.activeTenant?.id != next.user?.activeTenant?.id) {
      refresh.value++;
    }
  });

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/boot',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final location = state.matchedLocation;
      const publicRoutes = {
        '/boot',
        '/login',
        '/forgot-password',
        '/reset-password',
      };
      final isPublic = publicRoutes.contains(location);
      // Mantém deep links públicos (ex.: reset-password?token=) enquanto hidrata.
      if (!auth.ready) {
        if (location == '/boot' || isPublic) {
          return null;
        }
        return '/boot';
      }
      if (location == '/boot') {
        return auth.isAuthenticated ? '/' : '/login';
      }
      if (!auth.isAuthenticated && !isPublic) {
        return '/login';
      }
      // Reset/forgot/login podem abrir mesmo com sessão antiga; reset precisa do token.
      if (auth.isAuthenticated && isPublic) {
        if (location == '/reset-password' || location == '/forgot-password') {
          return null;
        }
        if (auth.user == null) {
          return '/';
        }
        return auth.user!.activeTenant == null ? '/select-tenant' : '/';
      }
      if (auth.isAuthenticated && auth.user == null) {
        return location == '/' ? null : '/';
      }
      final needsTenant =
          auth.isAuthenticated &&
          auth.user != null &&
          auth.user!.activeTenant == null;
      if (needsTenant && location != '/select-tenant') {
        return '/select-tenant';
      }
      if (!needsTenant && location == '/select-tenant') {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/boot', builder: (context, state) => const BootScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const _BackToLogin(child: ForgotPasswordScreen()),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const _BackToLogin(child: ResetPasswordScreen()),
      ),
      GoRoute(
        path: '/select-tenant',
        builder: (context, state) => const SelectTenantScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => EmployeeShell(child: child),
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          GoRoute(
            path: '/requests',
            builder: (context, state) => const RequestsScreen(),
          ),
          GoRoute(
            path: '/requests/new',
            builder: (context, state) => const NewRequestScreen(),
          ),
          GoRoute(
            path: '/notices',
            builder: (context, state) => const NoticesScreen(),
          ),
          GoRoute(
            path: '/account',
            builder: (context, state) => const AccountScreen(),
          ),
          GoRoute(
            path: '/account/notices',
            builder: (context, state) => const NoticePreferencesScreen(),
          ),
          GoRoute(
            path: '/change-password',
            builder: (context, state) => const ChangePasswordScreen(),
          ),
        ],
      ),
    ],
  );
});

/// O voltar do celular leva ao login em vez de fechar o app.
class _BackToLogin extends StatelessWidget {
  const _BackToLogin({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) {
        context.go('/login');
      }
    },
    child: child,
  );
}
