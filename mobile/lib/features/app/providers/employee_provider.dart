import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../data/page_items.dart';
import '../data/screen_queries.dart';
import 'screen_cache_provider.dart';

/// Snapshot do funcionário ligado ao acesso (cache + API).
final employeeSnapshotProvider =
    FutureProvider<Map<String, dynamic>?>((ref) async {
  final user = ref.watch(authProvider).user;
  final personId = user?.personId;
  final tenantId = user?.activeTenant?.id;
  if (personId == null || tenantId == null) {
    return null;
  }

  final store = ref.read(tokenStoreProvider);
  final cached = await store.readEmployee(tenantId);
  if (cached != null) {
    return cached;
  }

  final client = ref.read(apiClientProvider);
  // Falha de rede sobe como erro. Nulo quer dizer só "sem ficha".
  final people = await ref
      .read(screenCacheProvider)
      .refresh(client, '/api/v1/employees', query: ownEmployeeQuery(personId));
  final rows = pageItems(people);
  if (rows.isEmpty) {
    return null;
  }
  final employee = rows.first;
  await store.saveEmployee(tenantId, employee);
  return employee;
});
