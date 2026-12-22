import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// Botão redondo de virar a câmera, igual ao da câmera do celular.
class SwitchCameraButton extends StatelessWidget {
  const SwitchCameraButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: IconButton(
        onPressed: onPressed,
        tooltip: 'Virar câmera',
        style: IconButton.styleFrom(
          fixedSize: const Size.square(64),
          shape: const CircleBorder(),
          backgroundColor: BrandColors.ink.withValues(alpha: 0.55),
          disabledBackgroundColor: BrandColors.ink.withValues(alpha: 0.35),
          foregroundColor: BrandColors.white,
          disabledForegroundColor: BrandColors.white.withValues(alpha: 0.5),
        ),
        icon: const Icon(LucideIcons.refreshCw, size: 30),
      ),
    );
  }
}
