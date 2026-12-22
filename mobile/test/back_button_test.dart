import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/data/models/session_user.dart';
import 'package:sistemaponto/features/app/providers/employee_provider.dart';
import 'package:sistemaponto/features/app/providers/home_section_provider.dart';
import 'package:sistemaponto/features/app/providers/screen_trail_provider.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';
import 'package:sistemaponto/shared/widgets/account_avatar_menu.dart';
import 'package:sistemaponto/shared/widgets/employee_shell.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    ready: true,
    accessToken: 'teste',
    user: SessionUser(
      personId: 1,
      fullName: 'Pessoa Teste',
      email: 'pessoa@exemplo.com',
      emailVerified: true,
      tenants: [],
    ),
  );
}

void main() {
  late GoRouter router;
  late int exits;
  late bool? handlesBack;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    exits = 0;
    handlesBack = null;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exits++;
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          handlesBack = call.arguments as bool;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    GoRoute page(String path) => GoRoute(
      path: path,
      builder: (context, state) => Consumer(
        builder: (context, ref, _) => Column(
          children: [
            Text('tela $path'),
            TextButton(
              onPressed: () => goBack(context, ref),
              child: const Text('seta'),
            ),
          ],
        ),
      ),
    );
    router = GoRouter(
      routes: [
        ShellRoute(
          builder: (context, state, child) => EmployeeShell(child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Consumer(
                builder: (context, ref, _) =>
                    Text('tela ${ref.watch(homeSectionProvider).name}'),
              ),
            ),
            for (final path in [
              '/requests',
              '/requests/new',
              '/notices',
              '/account',
              '/account/notices',
            ])
              page(path),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          employeeSnapshotProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp.router(theme: appTheme(), routerConfig: router),
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  void expectScreen(String name) =>
      expect(find.text('tela $name'), findsOneWidget);

  testWidgets('volta aba por aba e só sai do app no Início', (tester) async {
    await open(tester);
    await tab(tester, 'Apuração');
    await tab(tester, 'Marcações');
    await tab(tester, 'Solicitações');
    // O Android só entrega o toque ao app se ele avisar que trata o voltar.
    expect(handlesBack, isTrue);

    await back(tester);
    expectScreen('marcacoes');
    await back(tester);
    expectScreen('apuracao');
    await back(tester);
    expectScreen('inicio');
    expect(exits, 0);
    expect(handlesBack, isFalse);

    await back(tester);
    expect(exits, 1);
  });

  testWidgets('ir e vir entre duas abas não prende a pessoa', (tester) async {
    await open(tester);
    for (var i = 0; i < 3; i++) {
      await tab(tester, 'Apuração');
      await tab(tester, 'Marcações');
    }
    await back(tester);
    expectScreen('apuracao');
    await back(tester);
    expectScreen('inicio');
  });

  testWidgets('a seta e o botão do celular seguem o mesmo caminho', (
    tester,
  ) async {
    await open(tester);
    await tab(tester, 'Solicitações');
    router.go('/account');
    await tester.pumpAndSettle();
    router.go('/account/notices');
    await tester.pumpAndSettle();

    await tester.tap(find.text('seta'));
    await tester.pumpAndSettle();
    expectScreen('/account');
    await back(tester);
    expectScreen('/requests');
    await back(tester);
    expectScreen('inicio');
    expect(exits, 0);
  });

  testWidgets('fecha a janela aberta antes de sair de Nova solicitação', (
    tester,
  ) async {
    await open(tester);
    await tab(tester, 'Solicitações');
    router.push('/requests/new');
    await tester.pumpAndSettle();
    showDialog<void>(
      context: tester.element(find.text('tela /requests/new')),
      builder: (context) => const Text('janela'),
    );
    await tester.pumpAndSettle();

    await back(tester);
    expect(find.text('janela'), findsNothing);
    expectScreen('/requests/new');
    await back(tester);
    expectScreen('/requests');
    await back(tester);
    expectScreen('inicio');
    expect(exits, 0);
  });

  testWidgets('com o menu do avatar aberto, voltar só fecha o menu', (
    tester,
  ) async {
    await open(tester);
    for (final name in ['inicio', 'apuracao']) {
      if (name == 'apuracao') await tab(tester, 'Apuração');
      await tester.tap(find.byType(AccountAvatarMenu));
      await tester.pumpAndSettle();
      expect(find.text('Conta'), findsOneWidget);
      expect(handlesBack, isTrue);

      await back(tester);
      expect(find.text('Conta'), findsNothing);
      expectScreen(name);
      expect(exits, 0);
    }
    await back(tester);
    expectScreen('inicio');
  });
}
