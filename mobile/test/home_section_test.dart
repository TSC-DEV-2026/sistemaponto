import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistemaponto/data/models/session_user.dart';
import 'package:sistemaponto/features/app/providers/home_section_provider.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(ready: true);

  void enter(int personId, {String token = 'teste'}) {
    state = AuthState(
      ready: true,
      accessToken: token,
      user: SessionUser(
        personId: personId,
        fullName: 'Pessoa',
        email: 'pessoa@exemplo.com',
        emailVerified: true,
        tenants: const [],
      ),
    );
  }

  void leave() => state = const AuthState(ready: true);
}

void main() {
  test('cada login começa no Início', () {
    final auth = _Auth();
    final container = ProviderContainer(
      overrides: [authProvider.overrideWith(() => auth)],
    );
    addTearDown(container.dispose);
    HomeSection current() => container.read(homeSectionProvider);
    void open(HomeSection section) =>
        container.read(homeSectionProvider.notifier).state = section;

    container.read(authProvider);
    auth.enter(1);
    open(HomeSection.marcacoes);

    // A sessão renovada da mesma pessoa não tira ninguém da aba.
    auth.enter(1, token: 'renovado');
    expect(current(), HomeSection.marcacoes);

    // A mesma pessoa sai e entra de novo.
    auth.leave();
    auth.enter(1);
    expect(current(), HomeSection.inicio);

    // Outra pessoa entra no mesmo aparelho.
    open(HomeSection.apuracao);
    auth.leave();
    auth.enter(5);
    expect(current(), HomeSection.inicio);
  });
}
