import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Ligada ao MaterialApp: o aviso continua na tela quando ela troca.
final toastMessengerKey = GlobalKey<ScaffoldMessengerState>();

enum ToastKind { success, warning, error }

/// Verde: a ação deu certo.
void toastSuccess(String message) => _show(ToastKind.success, message);

/// Laranja: algo que a pessoa precisa saber, sem ser falha.
void toastWarning(String message) => _show(ToastKind.warning, message);

/// Vermelho: a ação não foi feita.
void toastError(String message) => _show(ToastKind.error, message);

void _show(ToastKind kind, String message) {
  final text = message.trim();
  final messenger = toastMessengerKey.currentState;
  if (text.isEmpty || messenger == null) {
    return;
  }
  messenger
    // Tira o anterior sem esperar a saída dele: o novo entra na hora.
    ..clearSnackBars()
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: kind == ToastKind.error ? 7 : 5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        // A folga de baixo tira o aviso do brilho do botão central.
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        clipBehavior: Clip.none,
        content: ToastCard(
          kind: kind,
          message: text,
          onClose: messenger.hideCurrentSnackBar,
        ),
      ),
    );
}

class ToastCard extends StatelessWidget {
  const ToastCard({
    required this.kind,
    required this.message,
    required this.onClose,
    super.key,
  });

  final ToastKind kind;
  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final (title, strong, foreground, soft) = switch (kind) {
      ToastKind.success => (
        'Sucesso',
        BrandColors.toastSuccess,
        BrandColors.toastSuccessText,
        BrandColors.toastSuccessSoft,
      ),
      ToastKind.warning => (
        'Aviso',
        BrandColors.toastWarning,
        BrandColors.toastWarningText,
        BrandColors.toastWarningSoft,
      ),
      ToastKind.error => (
        'Erro',
        BrandColors.toastError,
        BrandColors.toastErrorText,
        BrandColors.toastErrorSoft,
      ),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: strong),
        boxShadow: [
          BoxShadow(
            color: BrandColors.ink.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: strong),
            child: ExcludeSemantics(
              child: kind == ToastKind.warning
                  ? const Text(
                      '!',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 22,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.white,
                      ),
                    )
                  : Icon(
                      kind == ToastKind.success
                          ? LucideIcons.check
                          : LucideIcons.x,
                      size: 20,
                      color: BrandColors.white,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: BrandColors.heading,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Fechar aviso',
            onPressed: onClose,
            icon: const Icon(LucideIcons.x, size: 16, color: BrandColors.quiet),
          ),
        ],
      ),
    );
  }
}
