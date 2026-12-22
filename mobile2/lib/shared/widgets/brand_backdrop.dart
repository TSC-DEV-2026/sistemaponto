import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Fundo da liberação do aparelho (papel, grade e brilhos), igual ao da entrada do app do funcionário.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: BrandColors.paper),
        const Positioned.fill(child: CustomPaint(painter: _DotGridPainter())),
        Positioned(
          top: -40,
          left: -20,
          right: -20,
          height: 220,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.1,
                colors: [
                  BrandColors.cta.withValues(alpha: 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -60,
          right: -40,
          child: IgnorePointer(
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    BrandColors.focus.withValues(alpha: 0.14),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  static ui.Picture? _picture;
  static Size? _pictureSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (_picture == null || _pictureSize != size) {
      final recorder = ui.PictureRecorder();
      final layer = Canvas(recorder);
      final paint = Paint()..color = BrandColors.cta.withValues(alpha: 0.10);
      const step = 16.0;
      for (var x = 0.0; x < size.width; x += step) {
        for (var y = 0.0; y < size.height; y += step) {
          layer.drawCircle(Offset(x, y), 1.0, paint);
        }
      }
      _picture?.dispose();
      _picture = recorder.endRecording();
      _pictureSize = size;
    }
    canvas.drawPicture(_picture!);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
