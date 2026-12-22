import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/data/models/session_user.dart';
import 'package:sistemaponto/data/models/tenant.dart';
import 'package:sistemaponto/data/network/dio_client.dart';
import 'package:sistemaponto/data/network/token_store.dart';
import 'package:sistemaponto/features/app/data/screen_cache.dart';
import 'package:sistemaponto/features/app/presentation/screens/requests_screen.dart';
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

class _Client implements ApiClient {
  final calls = <Completer<Map<String, dynamic>>>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #get) {
      return null;
    }
    final call = Completer<Map<String, dynamic>>();
    calls.add(call);
    return call.future;
  }
}

void main() {
  test('consultas iguais ao mesmo tempo viram uma só', () async {
    final cache = ScreenCache();
    final client = _Client();
    final first = cache.refresh(client, '/a', query: {'x': 1, 'y': 2});
    final second = cache.refresh(client, '/a', query: {'y': 2, 'x': 1});
    expect(client.calls, hasLength(1));
    client.calls.single.complete({'total': 3});
    expect(await first, {'total': 3});
    expect(await second, {'total': 3});
    expect(cache.read('/a', query: {'x': 1, 'y': 2}), {'total': 3});
  });

  test('resposta pedida antes de gravar não volta para a memória', () async {
    final cache = ScreenCache();
    final client = _Client();
    final old = cache.refresh(client, '/a');
    cache.forget('/a');
    final fresh = cache.refresh(client, '/a');
    expect(client.calls, hasLength(2));
    client.calls[1].complete({'total': 2});
    await fresh;
    client.calls[0].complete({'total': 1});
    await old;
    expect(cache.read('/a'), {'total': 2});
  });

  test('falha não apaga o que já estava guardado', () async {
    final cache = ScreenCache();
    final client = _Client();
    final first = cache.refresh(client, '/a');
    client.calls[0].complete({'total': 1});
    await first;
    final second = cache.refresh(client, '/a');
    client.calls[1].completeError(StateError('sem rede'));
    await expectLater(second, throwsStateError);
    expect(cache.read('/a'), {'total': 1});
  });

  testWidgets('volta para Solicitações sem esperar de novo', (tester) async {
    final client = _Client();
    final open = ValueNotifier(true);
    addTearDown(open.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          tokenStoreProvider.overrideWithValue(TokenStore()),
          apiClientProvider.overrideWithValue(client),
          employeeSnapshotProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: open,
              builder: (context, value, _) =>
                  value ? const RequestsScreen() : const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(RequestsSkeleton), findsOneWidget);
    expect(find.text('Nenhuma solicitação'), findsNothing);

    client.calls.single.complete({'items': <dynamic>[], 'total': 0});
    await tester.pump();
    await tester.pump();
    expect(find.byType(RequestsSkeleton), findsNothing);
    expect(find.text('Nenhuma solicitação'), findsOneWidget);

    open.value = false;
    await tester.pump();
    open.value = true;
    await tester.pump();
    await tester.pump();
    expect(client.calls, hasLength(2));
    expect(find.byType(RequestsSkeleton), findsNothing);
    expect(find.text('Nenhuma solicitação'), findsOneWidget);
  });
}
