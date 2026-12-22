import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/errors/api_exception.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/data/models/session_user.dart';
import 'package:sistemaponto/data/models/tenant.dart';
import 'package:sistemaponto/data/network/dio_client.dart';
import 'package:sistemaponto/data/network/token_store.dart';
import 'package:sistemaponto/features/app/data/punch_launcher.dart';
import 'package:sistemaponto/features/app/providers/employee_provider.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';
import 'package:sistemaponto/shared/widgets/app_toast.dart';
import 'package:sistemaponto/shared/widgets/global_loader.dart';

const _missing = 'Seu acesso ainda não está ligado a um funcionário.';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    ready: true,
    accessToken: 'teste',
    user: SessionUser(
      personId: 1,
      fullName: 'Pessoa',
      email: 'pessoa@exemplo.com',
      emailVerified: true,
      activeTenant: Tenant(
        id: 1,
        name: 'Empresa',
        slug: 'empresa',
        trialStartedAt: '2026-12-01',
        trialEndsAt: '2026-12-31',
        employeeCapacity: 10,
      ),
      tenants: [],
    ),
  );
}

class _Store extends TokenStore {
  @override
  Future<Map<String, dynamic>?> readEmployee(int tenantId) async => null;
}

class _Client implements ApiClient {
  _Client(this.answer);

  final Future<Map<String, dynamic>> answer;

  @override
  dynamic noSuchMethod(Invocation invocation) => answer;
}

Widget _host(
  Future<Map<String, dynamic>?> Function() fetch, {
  Future<Map<String, dynamic>>? answer,
}) => ProviderScope(
  overrides: [
    if (answer != null) apiClientProvider.overrideWithValue(_Client(answer)),
    authProvider.overrideWith(_Auth.new),
    tokenStoreProvider.overrideWithValue(_Store()),
    employeeSnapshotProvider.overrideWith((ref) => fetch()),
  ],
  child: MaterialApp(
    scaffoldMessengerKey: toastMessengerKey,
    theme: appTheme(),
    builder: (context, child) => GlobalLoader(child: child!),
    home: Scaffold(
      body: Consumer(
        builder: (context, ref, _) {
          ref.watch(employeeSnapshotProvider);
          return TextButton(
            onPressed: () => PunchLauncher(ref).launch(context),
            child: const Text('Registrar'),
          );
        },
      ),
    ),
  ),
);

void main() {
  testWidgets('sem ficha conhecida, avisa sem esperar o servidor', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      _host(() {
        calls++;
        // A primeira resposta chega. A conferência seguinte nunca termina.
        return calls == 1
            ? Future.value()
            : Completer<Map<String, dynamic>?>().future;
      }),
    );
    await tester.pump();

    await tester.tap(find.text('Registrar'));
    await tester.pump();
    await tester.pump();
    expect(find.text(_missing), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('falha de rede mostra o erro, não a falta de ficha', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(() async => throw const ApiException('Sem conexão.')),
    );
    await tester.pump();

    await tester.tap(find.text('Registrar'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Sem conexão.'), findsOneWidget);
    expect(find.text(_missing), findsNothing);
  });

  for (final (name, error, title, message) in [
    ('sucesso', null, 'Sucesso', 'Marcação registrada.'),
    (
      'recusa da API',
      const ApiException('Período fechado', statusCode: 409),
      'Erro',
      'Período fechado',
    ),
    (
      'falha inesperada',
      StateError('falha'),
      'Erro',
      'Não foi possível registrar o ponto. Tente de novo.',
    ),
  ]) {
    testWidgets('registrar cobre a tela e mostra o resultado: $name', (
      tester,
    ) async {
      final answer = Completer<Map<String, dynamic>>();
      await tester.pumpWidget(
        _host(
          () async => {
            'id': 1,
            'situation': 'active',
            'clock_method': 'simple',
          },
          answer: answer.future,
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Registrar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('Registrando o ponto'), findsOneWidget);

      if (error == null) {
        answer.complete({});
      } else {
        answer.completeError(error);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Registrando o ponto'), findsNothing);
      expect(find.text(title), findsOneWidget);
      expect(find.text(message), findsOneWidget);
    });
  }
}
