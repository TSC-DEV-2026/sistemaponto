import '../../../data/network/dio_client.dart';

/// Últimas respostas da sessão, só na memória. A tela mostra a que já tem e
/// atualiza por trás. Consultas iguais ao mesmo tempo viram uma só.
class ScreenCache {
  final _pages = <String, Map<String, dynamic>>{};
  final _running = <String, Future<Map<String, dynamic>>>{};

  /// As outras abas já foram adiantadas nesta sessão.
  bool warmed = false;

  static String _key(String path, Map<String, dynamic>? query) {
    final parts = [
      for (final item in (query ?? const <String, dynamic>{}).entries)
        '${item.key}=${item.value}',
    ]..sort();
    return '$path?${parts.join('&')}';
  }

  Map<String, dynamic>? read(String path, {Map<String, dynamic>? query}) =>
      _pages[_key(path, query)];

  Future<Map<String, dynamic>> refresh(
    ApiClient client,
    String path, {
    Map<String, dynamic>? query,
  }) {
    final key = _key(path, query);
    final running = _running[key];
    if (running != null) {
      return running;
    }
    late final Future<Map<String, dynamic>> run;
    run = client
        .get(path, query: query)
        .then((page) {
          if (identical(_running[key], run)) {
            _pages[key] = page;
          }
          return page;
        })
        .whenComplete(() {
          if (identical(_running[key], run)) {
            _running.remove(key);
          }
        });
    _running[key] = run;
    return run;
  }

  /// Guarda o que a tela já sabe depois de gravar, sem buscar de novo.
  void store(
    String path,
    Map<String, dynamic> page, {
    Map<String, dynamic>? query,
  }) {
    final key = _key(path, query);
    _running.remove(key);
    _pages[key] = page;
  }

  /// Descarta o que ficou velho depois de gravar algo no servidor.
  void forget(String path) {
    _pages.removeWhere((key, _) => key.startsWith('$path?'));
    _running.removeWhere((key, _) => key.startsWith('$path?'));
  }

  void forgetPunches() {
    forget('/api/v1/punches');
    forget('/api/v1/calculations');
    forget('/api/v1/hour-bank');
  }
}
