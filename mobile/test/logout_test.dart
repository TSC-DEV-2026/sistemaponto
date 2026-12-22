import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistemaponto/data/network/dio_client.dart';
import 'package:sistemaponto/data/network/token_store.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';

class _Store extends TokenStore {
  @override
  Future<void> load() async {}

  @override
  Future<void> clear() async {
    epoch++;
    access = null;
    refresh = null;
  }
}

class _Client implements ApiClient {
  final revoked = <String>[];

  @override
  Future<void> revokeSession(String access) {
    revoked.add(access);
    // O servidor nunca responde.
    return Completer<void>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sair não espera o servidor e encerra a sessão que saiu', () async {
    final store = _Store();
    final client = _Client();
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(client),
      ],
    );
    addTearDown(container.dispose);
    final auth = container.read(authProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    store.access = 'sessao-antiga';
    store.refresh = 'renovacao';

    await auth.logout().timeout(const Duration(seconds: 1));

    expect(container.read(authProvider).isAuthenticated, isFalse);
    expect(store.access, isNull);
    expect(client.revoked, ['sessao-antiga']);
  });
}
