import 'package:flutter_riverpod/flutter_riverpod.dart';

final loaderProvider = StateProvider<bool>((ref) => false);

/// Com texto, cobre a tela e explica a espera. Vale para o registro de ponto.
final loaderMessageProvider = StateProvider<String?>((ref) => null);
