import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/punch_toast.dart';
import '../../providers/device_provider.dart';
import '../widgets/live_clock.dart';
import '../widgets/punch_option.dart';
import 'face_camera_screen.dart';
import 'qr_punch_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  var _sending = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_prepare);
  }

  Future<void> _prepare() async {
    if (!mounted) {
      return;
    }
    // Guardado antes: a pessoa pode trocar de aba durante a carga.
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      await ref.read(deviceProvider.notifier).sync();
    } finally {
      loader.state = false;
    }
  }

  Future<void> _face() async {
    final path = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<String>(MaterialPageRoute(builder: (_) => const FaceCameraScreen()));
    if (path == null || !mounted) {
      return;
    }
    setState(() => _sending = true);
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      final result = await ref.read(deviceFlowProvider).punchFace(path);
      if (!mounted) {
        return;
      }
      showPunchToast(context, message: result.message, ok: result.ok, stored: result.stored);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showPunchToast(context, message: error.message, ok: false);
      if (error.statusCode == 401) {
        await ref.read(deviceProvider.notifier).release();
      }
    } catch (_) {
      if (mounted) {
        showPunchToast(context, message: 'Não foi possível registrar o ponto. Tente de novo.', ok: false);
      }
    } finally {
      loader.state = false;
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _qr() async {
    final result = await Navigator.of(
      context,
      rootNavigator: true,
    ).push<QrPunchResult>(MaterialPageRoute(builder: (_) => const QrPunchScreen()));
    if (result == null || !mounted) {
      return;
    }
    showPunchToast(context, message: result.message, ok: result.ok);
    if (!result.ok && result.released) {
      await ref.read(deviceProvider.notifier).release();
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = ref.watch(deviceProvider);
    final text = Theme.of(context).textTheme;
    final companies = device.grants.length;
    final linked = companies == 1 ? '1 organização neste aparelho' : '$companies organizações neste aparelho';
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight > 40 ? constraints.maxHeight - 40 : 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const LiveClock(),
                    const SizedBox(height: 32),
                    Text(
                      'Registrar ponto',
                      textAlign: TextAlign.center,
                      style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 16),
                    PunchOption(
                      icon: LucideIcons.scanFace,
                      label: 'Reconhecimento facial',
                      detail: device.face
                          ? 'Olhe para a câmera e pisque'
                          : 'Nenhuma organização deste aparelho usa o rosto',
                      onTap: device.face && !_sending ? _face : null,
                      busy: _sending,
                    ),
                    const SizedBox(height: 12),
                    PunchOption(
                      icon: LucideIcons.qrCode,
                      label: 'QR Code',
                      detail: device.qr
                          ? 'Mostre o seu código e tire uma selfie'
                          : 'Nenhuma organização deste aparelho usa QR Code',
                      onTap: device.qr && !_sending ? _qr : null,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(LucideIcons.building2, size: 16, color: BrandColors.quiet),
                        const SizedBox(width: 8),
                        Flexible(child: Text(linked, style: text.bodySmall)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
