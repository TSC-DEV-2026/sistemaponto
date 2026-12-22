import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// O que fica por cima da imagem da câmera: voltar, orientação e controles.
class CameraOverlay extends StatelessWidget {
  const CameraOverlay({
    required this.onBack,
    this.hint,
    this.hintIcon,
    this.bottom,
    super.key,
  });

  final VoidCallback onBack;
  final String? hint;
  final IconData? hintIcon;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final text = hint;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: onBack,
                  tooltip: 'Voltar',
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(48),
                    shape: const CircleBorder(),
                    backgroundColor: BrandColors.ink.withValues(alpha: 0.55),
                    foregroundColor: BrandColors.white,
                  ),
                  icon: const Icon(LucideIcons.arrowLeft, size: 24),
                ),
              ),
              if (text != null) ...[
                const SizedBox(height: 12),
                _Hint(text, icon: hintIcon),
              ],
              const Spacer(),
              ?bottom,
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text, {this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: BrandColors.ink.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: BrandColors.white),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: BrandColors.white,
                  fontSize: 16,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botão redondo de tirar foto, igual ao da câmera do celular.
class ShutterButton extends StatelessWidget {
  const ShutterButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Container(
            width: 80,
            height: 80,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: BrandColors.white, width: 4),
            ),
            child: Material(
              color: BrandColors.white,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: onPressed),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contorno de rosto no meio da câmera. Só orienta: não corta a foto.
class FaceGuide extends StatelessWidget {
  const FaceGuide({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: CustomPaint(size: Size.infinite, painter: _FaceGuidePainter()),
  );
}

class _FaceGuidePainter extends CustomPainter {
  const _FaceGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.shortestSide * 0.68;
    final oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.48),
      width: width,
      height: width * 1.32,
    );
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addOval(oval),
        Paint()..color = BrandColors.ink.withValues(alpha: 0.35),
      )
      ..drawOval(
        oval,
        Paint()
          ..color = BrandColors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
  }

  @override
  bool shouldRepaint(covariant _FaceGuidePainter oldDelegate) => false;
}

/// Fundo escuro com o giro, enquanto a câmera abre ou a foto é preparada.
class CameraWait extends StatelessWidget {
  const CameraWait(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: BrandColors.ink.withValues(alpha: 0.6),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: BrandColors.white),
            const SizedBox(height: 16),
            Text(
              message,
              style: const TextStyle(
                color: BrandColors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
