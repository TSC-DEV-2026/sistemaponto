import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/punch_toast.dart';
import '../../providers/device_provider.dart';
import '../widgets/camera_overlay.dart';
import '../widgets/qr_fit_scanner.dart';
import '../widgets/qr_punch_review.dart';
import 'selfie_camera_screen.dart';

class QrPunchResult {
  const QrPunchResult({
    required this.message,
    required this.ok,
    this.released = false,
  });

  final String message;
  final bool ok;
  final bool released;
}

class QrPunchScreen extends ConsumerStatefulWidget {
  const QrPunchScreen({super.key});

  @override
  ConsumerState<QrPunchScreen> createState() => _QrPunchScreenState();
}

class _QrPunchScreenState extends ConsumerState<QrPunchScreen> {
  final _scanner = MobileScannerController(returnImage: true);
  String? _content;
  Uint8List? _qrImage;
  String? _selfiePath;
  bool _locked = false;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _freeCamera() async {
    try {
      await _scanner.stop();
    } catch (_) {}
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_locked || _content != null) {
      return;
    }
    final code = capture.barcodes
        .map((item) => item.rawValue)
        .whereType<String>()
        .firstWhere((item) => item.trim().isNotEmpty, orElse: () => '');
    final image = capture.image;
    if (code.isEmpty || image == null) {
      return;
    }
    await _freeCamera();
    if (!mounted) {
      return;
    }
    setState(() {
      _content = code.trim();
      _qrImage = image;
    });
  }

  Future<void> _takeSelfie() async {
    try {
      await _freeCamera();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!mounted) {
        return;
      }
      final path = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const SelfieCameraScreen()),
      );
      if (path != null && mounted) {
        setState(() => _selfiePath = path);
      }
    } catch (_) {
      if (mounted) {
        showPunchToast(context, message: 'A selfie não foi aceita.', ok: false);
      }
    }
  }

  Future<void> _send() async {
    final content = _content;
    final qrImage = _qrImage;
    final selfie = _selfiePath;
    if (content == null || qrImage == null || selfie == null) {
      showPunchToast(context, message: 'Fotografe o QR Code e a selfie.', ok: false);
      return;
    }
    setState(() => _locked = true);
    try {
      await ref
          .read(deviceFlowProvider)
          .punchQr(
            content: content,
            qrImage: qrImage,
            selfie: await File(selfie).readAsBytes(),
          );
      if (mounted) {
        Navigator.of(context).pop(
          const QrPunchResult(message: 'Marcação por QR registrada.', ok: true),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        Navigator.of(context).pop(
          QrPunchResult(
            message: error.message,
            ok: false,
            released: error.statusCode == 401,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        Navigator.of(context).pop(
          const QrPunchResult(
            message: 'Não foi possível registrar o ponto. Tente de novo.',
            ok: false,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_content == null) {
      return Scaffold(
        backgroundColor: BrandColors.ink,
        body: Stack(
          fit: StackFit.expand,
          children: [
            QrFitScanner(controller: _scanner, onDetect: _onDetect),
            CameraOverlay(
              onBack: () => Navigator.of(context).pop(),
              hint: 'Encaixe o QR Code no quadrado',
              hintIcon: LucideIcons.qrCode,
            ),
          ],
        ),
      );
    }
    final selfie = _selfiePath;
    return QrPunchReview(
      onBack: () => Navigator.of(context).pop(),
      onSelfie: _takeSelfie,
      onSend: _send,
      selfie: selfie == null ? null : FileImage(File(selfie)),
      sending: _locked,
    );
  }
}
