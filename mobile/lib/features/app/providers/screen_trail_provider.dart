import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/providers/auth_provider.dart';
import 'home_section_provider.dart';

/// Uma tela visitada. A aba só existe na tela inicial.
typedef ScreenPlace = ({String path, HomeSection? section});

/// Caminho percorrido no app, para o voltar levar à tela anterior.
///
/// O Início é sempre a base: chegar nele limpa o caminho, e voltar dali sai do
/// app. Cada tela aparece uma vez só, para o voltar não ficar em círculos.
class ScreenTrail {
  static const ScreenPlace _home = (path: '/', section: HomeSection.inicio);

  final List<ScreenPlace> _places = [_home];
  ScreenPlace? _current;

  bool get canGoBack => _places.length > 1;

  void visit(String path, HomeSection section) {
    final place = (path: path, section: path == '/' ? section : null);
    if (place == _current) {
      return;
    }
    _current = place;
    if (place == _home) {
      _places
        ..clear()
        ..add(_home);
      return;
    }
    _places
      ..remove(place)
      ..add(place);
  }

  /// Tira a tela atual do caminho e devolve a anterior.
  ScreenPlace back() {
    if (canGoBack) {
      _places.removeLast();
    }
    return _places.last;
  }
}

/// Recomeça quando a pessoa ou a organização muda.
final screenTrailProvider = Provider<ScreenTrail>((ref) {
  ref.watch(
    authProvider.select(
      (auth) => (auth.user?.personId, auth.user?.activeTenant?.id),
    ),
  );
  return ScreenTrail();
});

/// Volta para a tela anterior. Usado pela seta e pelo botão do celular.
void goBack(BuildContext context, WidgetRef ref) {
  final place = ref.read(screenTrailProvider).back();
  final section = place.section;
  if (section != null) {
    ref.read(homeSectionProvider.notifier).state = section;
  }
  context.go(place.path);
}
