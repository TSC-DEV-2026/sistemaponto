import 'dart:io';

import 'package:camera/camera.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/punch_toast.dart';
import '../widgets/camera_overlay.dart';
import '../widgets/switch_camera_button.dart';

class SelfieCameraScreen extends StatefulWidget {
  const SelfieCameraScreen({super.key});

  @override
  State<SelfieCameraScreen> createState() => _SelfieCameraScreenState();
}

class _SelfieCameraScreenState extends State<SelfieCameraScreen> {
  CameraController? _controller;
  CameraLensDirection _direction = CameraLensDirection.front;
  bool _canSwitch = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _open(_direction);
  }

  Future<void> _open(CameraLensDirection direction) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final cameras = await availableCameras();
      if (!mounted) {
        return;
      }
      if (cameras.isEmpty) {
        _leave('Nenhuma câmera encontrada.');
        return;
      }
      final hasFront = cameras.any(
        (item) => item.lensDirection == CameraLensDirection.front,
      );
      final hasBack = cameras.any(
        (item) => item.lensDirection == CameraLensDirection.back,
      );
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == direction,
        orElse: () => cameras.first,
      );
      final previous = _controller;
      _controller = null;
      if (mounted) {
        setState(() {});
      }
      if (previous != null) {
        await previous.dispose();
      }
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _direction = camera.lensDirection;
        _canSwitch = hasFront && hasBack;
      });
    } catch (_) {
      if (mounted) {
        _leave('Não foi possível abrir a câmera.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _switchCamera() async {
    final next = _direction == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    await _open(next);
  }

  Future<void> _take() async {
    final controller = _controller;
    if (controller == null || _busy || !controller.value.isInitialized) {
      return;
    }
    setState(() => _busy = true);
    try {
      final shot = await controller.takePicture();
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/selfie_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(path).writeAsBytes(await shot.readAsBytes());
      if (mounted) {
        Navigator.of(context).pop(path);
      }
    } catch (_) {
      if (mounted) {
        _leave('A selfie não foi aceita.');
      }
    }
  }

  Widget _fullCamera(CameraController controller) {
    final ratio = controller.value.aspectRatio;
    if (ratio <= 0 || !ratio.isFinite) {
      return ColoredBox(
        color: BrandColors.ink,
        child: CameraPreview(controller),
      );
    }
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final displayed = portrait ? 1 / ratio : ratio;
    return ColoredBox(
      color: BrandColors.ink,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: displayed * 1000,
            height: 1000,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  void _leave(String message) {
    showPunchToast(context, message: message, ok: false);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final open = controller != null && controller.value.isInitialized;
    final ready = open && !_busy;
    return Scaffold(
      backgroundColor: BrandColors.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (open) ...[
            _fullCamera(controller),
            const FaceGuide(),
          ] else
            const CameraWait('Abrindo a câmera'),
          CameraOverlay(
            onBack: () => Navigator.of(context).pop(),
            hint: open ? 'Encaixe o rosto no contorno' : null,
            hintIcon: LucideIcons.scanFace,
            bottom: open
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 80),
                      ShutterButton(
                        label: 'Tirar selfie',
                        onPressed: ready ? _take : null,
                      ),
                      if (_canSwitch)
                        SwitchCameraButton(
                          onPressed: ready ? _switchCamera : null,
                        )
                      else
                        const SizedBox(width: 80),
                    ],
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
