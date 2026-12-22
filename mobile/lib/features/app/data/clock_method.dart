import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Ícone do FAB / cartão conforme o tipo de registro do funcionário.
IconData clockMethodIcon(String method) {
  switch (method) {
    case 'qr':
      return LucideIcons.qrCode;
    case 'face':
      return LucideIcons.scanFace;
    default:
      return LucideIcons.clock;
  }
}

String clockMethodFabLabel(String method) {
  switch (method) {
    case 'qr':
      return 'Registrar com QR';
    case 'face':
      return 'Registrar com o rosto';
    default:
      return 'Registrar ponto';
  }
}

String clockMethodHint(String method) {
  switch (method) {
    case 'qr':
      return 'Use o botão na barra. Método: QR Code.';
    case 'face':
      return 'Use o botão na barra. Método: reconhecimento facial.';
    default:
      return 'Use o botão na barra. Método: marcação simples.';
  }
}
