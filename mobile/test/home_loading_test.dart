import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/data/models/session_user.dart';
import 'package:sistemaponto/data/models/tenant.dart';
import 'package:sistemaponto/data/network/dio_client.dart';
import 'package:sistemaponto/data/network/token_store.dart';
import 'package:sistemaponto/features/app/presentation/screens/home_screen.dart';
import 'package:sistemaponto/features/app/presentation/widgets/loading_views.dart';
import 'package:sistemaponto/features/app/providers/employee_provider.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';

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

  @override
  Future<void> forgetEmployee() async {}
}

class _Client implements ApiClient {
  final answer = Completer<Map<String, dynamic>>();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.memberName == #get ? answer.future : null;
}

void main() {
  testWidgets('sem título na carga e aviso quando não há ficha', (
    tester,
  ) async {
    final client = _Client();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          tokenStoreProvider.overrideWithValue(_Store()),
          apiClientProvider.overrideWithValue(client),
          employeeSnapshotProvider.overrideWith(
            (ref) => Completer<Map<String, dynamic>?>().future,
          ),
        ],
        child: MaterialApp(
          theme: appTheme(),
          home: const Scaffold(body: HomeScreen()),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Início'), findsNothing);
    expect(find.byType(HomeSkeleton), findsOneWidget);

    client.answer.complete({'items': <dynamic>[], 'total': 0});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Sem ficha de funcionário'), findsOneWidget);
    expect(find.text('Início'), findsNothing);
  });
}
