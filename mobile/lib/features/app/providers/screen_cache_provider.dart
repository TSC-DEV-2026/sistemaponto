import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../data/screen_cache.dart';

/// Trocar de pessoa ou de empresa começa uma memória vazia.
final screenCacheProvider = Provider<ScreenCache>((ref) {
  ref.watch(authProvider.select((auth) => auth.user?.personId));
  ref.watch(authProvider.select((auth) => auth.user?.activeTenant?.id));
  return ScreenCache();
});
