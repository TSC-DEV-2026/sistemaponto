import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../shared/providers/loader_provider.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../auth/providers/auth_provider.dart';
import '../presentation/screens/face_camera_screen.dart';
import '../presentation/screens/qr_punch_screen.dart';
import '../providers/employee_provider.dart';
import '../providers/screen_cache_provider.dart';
import 'clock_flow.dart';

/// Dispara o registro de ponto a partir do FAB (mesmo fluxo da antiga tela Registro).
class PunchLauncher {
  PunchLauncher(this.ref);

  final WidgetRef ref;

  /// Evita abrir o registro duas vezes com toques seguidos.
  static bool _resolving = false;

  Future<void> launch(BuildContext context) async {
    if (_resolving) {
      return;
    }
    _resolving = true;
    final Map<String, dynamic>? employee;
    try {
      employee = await _resolveEmployee();
    } on ApiException catch (error) {
      if (context.mounted) {
        toastError(error.message);
      }
      return;
    } finally {
      _resolving = false;
    }
    if (!context.mounted) {
      return;
    }
    if (employee == null) {
      toastWarning('Seu acesso ainda não está ligado a um funcionário.');
      return;
    }
    if (employee['situation'] == 'dismissed') {
      toastWarning('Funcionário desligado.');
      return;
    }
    final method = '${employee['clock_method'] ?? 'simple'}';
    final id = _employeeId(employee);
    if (method == 'qr') {
      await _openQr(context, id);
      return;
    }
    if (method == 'face') {
      await _openFace(context, id);
      return;
    }
    await _punchSimple(id);
  }

  Future<Map<String, dynamic>?> _resolveEmployee() async {
    final user = ref.read(authProvider).user;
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
    final known = ref.read(employeeSnapshotProvider);
    if (known.hasValue && known.value == null && !known.isReloading) {
      // Já se sabe que não há ficha: avisa na hora e confere de novo por trás.
      ref.invalidate(employeeSnapshotProvider);
      return null;
    }
    if (known.hasError && !known.isLoading) {
      ref.invalidate(employeeSnapshotProvider);
    }
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      return await ref.read(employeeSnapshotProvider.future);
    } finally {
      loader.state = false;
    }
  }

  Future<void> _punchSimple(int employeeId) {
    final client = ref.read(apiClientProvider);
    return _register(() async {
      await client.post('/api/v1/punches', {
        'employee_id': employeeId,
        'occurred_at': DateTime.now().toUtc().toIso8601String(),
        'note': null,
      });
      return const PunchResult(message: 'Marcação registrada.', ok: true);
    });
  }

  /// Envia com a tela coberta e sempre mostra o resultado, mesmo se a pessoa
  /// já mudou de tela.
  Future<void> _register(Future<PunchResult> Function() send) async {
    final cache = ref.read(screenCacheProvider);
    final message = ref.read(loaderMessageProvider.notifier);
    message.state = 'Registrando o ponto';
    PunchResult result;
    try {
      result = await send();
      cache.forgetPunches();
    } on ApiException catch (error) {
      result = PunchResult(message: error.message, ok: false);
    } catch (_) {
      result = const PunchResult(
        message: 'Não foi possível registrar o ponto. Tente de novo.',
        ok: false,
      );
    } finally {
      message.state = null;
    }
    _report(result);
  }

  Future<void> _openQr(BuildContext context, int employeeId) async {
    final result = await Navigator.of(context, rootNavigator: true)
        .push<PunchResult>(
          MaterialPageRoute(
            builder: (_) => QrPunchScreen(employeeId: employeeId),
          ),
        );
    if (result == null || !context.mounted) {
      return;
    }
    ref.read(screenCacheProvider).forgetPunches();
    _report(result);
  }

  Future<void> _openFace(BuildContext context, int employeeId) async {
    final path = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<String>(MaterialPageRoute(builder: (_) => const FaceCameraScreen()));
    if (path == null || !context.mounted) {
      return;
    }
    final flow = ClockFlow(ref.read(apiClientProvider));
    await _register(
      () => flow.punchFace(employeeId: employeeId, imagePath: path),
    );
  }
}

/// Guardada no aparelho ainda não é ponto registrado: avisa em laranja.
void _report(PunchResult result) {
  if (!result.ok) {
    toastError(result.message);
  } else if (result.stored) {
    toastWarning(result.message);
  } else {
    toastSuccess(result.message);
  }
}

int _employeeId(Map<String, dynamic> employee) {
  final id = employee['id'];
  if (id is int) {
    return id;
  }
  return (id as num).toInt();
}
