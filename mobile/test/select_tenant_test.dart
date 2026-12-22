import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/errors/api_exception.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/data/models/session_user.dart';
import 'package:sistemaponto/data/models/tenant.dart';
import 'package:sistemaponto/features/app/presentation/screens/select_tenant_screen.dart';
import 'package:sistemaponto/features/auth/data/auth_service.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';
import 'package:sistemaponto/shared/widgets/app_toast.dart';

Tenant _tenant(int id, String name) => Tenant(
  id: id,
  name: name,
  slug: 'empresa-$id',
  trialStartedAt: '2026-12-01',
  trialEndsAt: '2026-12-31',
  employeeCapacity: 10,
);

class _Auth extends AuthNotifier {
  _Auth(this.tenants);

  final List<Tenant> tenants;
  int exits = 0;

  @override
  AuthState build() => AuthState(
    ready: true,
    accessToken: 'teste',
    user: SessionUser(
      personId: 1,
      fullName: 'Pessoa',
      email: 'pessoa@exemplo.com',
      emailVerified: true,
      tenants: tenants,
    ),
  );

  @override
  Future<void> logout() async => exits++;
}

class _Service implements AuthService {
  final chosen = <int>[];

  @override
  Future<IssuedSession> switchTenant(int tenantId) async {
    chosen.add(tenantId);
    throw const ApiException('Sem acesso a esta organização.');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Auth auth;
  late _Service service;

  Future<void> open(WidgetTester tester, List<Tenant> tenants) async {
    auth = _Auth(tenants);
    service = _Service();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(() => auth),
          authServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          scaffoldMessengerKey: toastMessengerKey,
          theme: appTheme(),
          home: const SelectTenantScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('toque escolhe a organização e a falha aparece no aviso', (
    tester,
  ) async {
    await open(tester, [_tenant(3, 'Padaria'), _tenant(7, 'Mercado')]);
    await tester.tap(find.text('Mercado'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(service.chosen, [7]);
    expect(find.text('Sem acesso a esta organização.'), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar aviso'));
    await tester.pumpAndSettle();
  });

  testWidgets('sem organização avisa e deixa sair', (tester) async {
    await open(tester, const []);
    expect(find.text('Nenhuma organização'), findsOneWidget);
    await tester.tap(find.text('Sair'));
    await tester.pump();
    expect(auth.exits, 1);
  });
}
