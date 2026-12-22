import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../data/clock_flow.dart';
import '../widgets/camera_overlay.dart';
import '../widgets/qr_fit_scanner.dart';
import '../widgets/qr_punch_review.dart';
import 'selfie_camera_screen.dart';

class QrPunchScreen extends ConsumerStatefulWidget {
  const QrPunchScreen({required this.employeeId, super.key});

  final int employeeId;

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
        toastError('A selfie não foi aceita.');
      }
    }
  }

  Future<void> _send() async {
    final content = _content;
    final qrImage = _qrImage;
    final selfie = _selfiePath;
    if (content == null || qrImage == null || selfie == null) {
      toastError('Fotografe o QR Code e a selfie.');
      return;
    }
    setState(() => _locked = true);
    try {
      await ClockFlow(ref.read(apiClientProvider)).punchQr(
        employeeId: widget.employeeId,
        content: content,
        qrImage: qrImage,
        selfie: await File(selfie).readAsBytes(),
      );
      if (mounted) {
        Navigator.of(context).pop(
          const PunchResult(message: 'Marcação por QR registrada.', ok: true),
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        Navigator.of(
          context,
        ).pop(PunchResult(message: error.message, ok: false));
      }
    } catch (_) {
      if (mounted) {
        Navigator.of(context).pop(
          const PunchResult(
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
