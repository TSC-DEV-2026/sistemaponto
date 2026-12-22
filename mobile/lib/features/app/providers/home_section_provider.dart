import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';

enum HomeSection {
  inicio,
  apuracao,
  marcacoes,
}

/// Aba aberta na tela inicial. Volta ao Início quando a pessoa sai ou entra.
final homeSectionProvider = StateProvider<HomeSection>((ref) {
  ref.watch(authProvider.select((auth) => auth.user?.personId));
  return HomeSection.inicio;
});
