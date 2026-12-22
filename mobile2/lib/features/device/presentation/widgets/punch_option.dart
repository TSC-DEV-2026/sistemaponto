import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';

/// Cartão grande de um jeito de registrar o ponto. Sem [onTap], fica apagado.
class PunchOption extends StatelessWidget {
  const PunchOption({
    required this.icon,
    required this.label,
    required this.detail,
    required this.onTap,
    this.busy = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final on = onTap != null || busy;
    final foreground = on ? BrandColors.white : BrandColors.quiet;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: on
              ? [BoxShadow(color: BrandColors.cta.withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 8))]
              : null,
        ),
        child: Material(
          color: on ? BrandColors.cta : BrandColors.panel,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: on ? BorderSide.none : const BorderSide(color: BrandColors.stroke),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: foreground.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: busy
                        ? SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.4, color: foreground),
                          )
                        : Icon(icon, size: 28, color: foreground),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: foreground),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          busy ? 'Registrando o ponto' : detail,
                          style: text.bodySmall?.copyWith(
                            height: 1.3,
                            color: on ? foreground.withValues(alpha: 0.86) : BrandColors.quiet,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (on && !busy) ...[
                    const SizedBox(width: 8),
                    Icon(LucideIcons.chevronRight, size: 22, color: foreground),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
