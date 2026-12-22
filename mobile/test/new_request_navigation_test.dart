import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/data/network/dio_client.dart';
import 'package:sistemaponto/features/app/presentation/screens/new_request_screen.dart';
import 'package:sistemaponto/features/app/presentation/screens/requests_screen.dart';
import 'package:sistemaponto/features/app/providers/employee_provider.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';
import 'package:sistemaponto/shared/widgets/app_toast.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(ready: true, accessToken: 'teste');
}

class _Client implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future.value(<String, dynamic>{'items': <dynamic>[], 'total': 0});
}

void main() {
  Future<GoRouter> openNew(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: '/requests',
      routes: [
        ShellRoute(
          builder: (context, state, child) => Scaffold(body: child),
          routes: [
            GoRoute(
              path: '/requests',
              builder: (context, state) => const RequestsScreen(),
            ),
            GoRoute(
              path: '/requests/new',
              builder: (context, state) => const NewRequestScreen(),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          apiClientProvider.overrideWithValue(_Client()),
          employeeSnapshotProvider.overrideWith(
            (ref) async => {'id': 1, 'situation': 'active'},
          ),
        ],
        child: MaterialApp.router(
          scaffoldMessengerKey: toastMessengerKey,
          theme: appTheme(),
          routerConfig: router,
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text('Nova solicitação'));
    await _settle(tester);
    expect(find.byType(NewRequestScreen), findsOneWidget);
    return router;
  }

  void expectReady() {
    expect(find.byType(NewRequestScreen), findsNothing);
    expect(find.byType(RequestsScreen), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  }

  testWidgets('voltar pela seta libera o botão e deixa abrir de novo', (
    tester,
  ) async {
    await openNew(tester);
    await tester.tap(find.byTooltip('Voltar'));
    await _settle(tester);
    expectReady();
    await tester.tap(find.text('Nova solicitação'));
    await _settle(tester);
    expect(find.byType(NewRequestScreen), findsOneWidget);
  });

  testWidgets('enviar volta para a lista e mostra o aviso de sucesso', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openNew(tester);
    await tester.tap(find.text('Enviar solicitação'));
    await _settle(tester);
    expectReady();
    expect(find.text('Sucesso'), findsOneWidget);
    expect(find.text('Solicitação enviada.'), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar aviso'));
    await _settle(tester);
    expect(find.text('Solicitação enviada.'), findsNothing);
  });

  testWidgets('sair pela barra de baixo também libera o botão', (tester) async {
    final router = await openNew(tester);
    router.go('/requests');
    await _settle(tester);
    expectReady();
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}