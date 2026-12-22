import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';

/// Marca em fundo claro, com o relógio, como na entrada do app do funcionário.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [BrandColors.cta, BrandColors.markPanel],
              ),
              boxShadow: [BoxShadow(color: BrandColors.cta.withValues(alpha: 0.28), blurRadius: 14)],
            ),
            child: const Icon(LucideIcons.clock3, color: BrandColors.white, size: 22),
          ),
          const SizedBox(width: 10),
          Text.rich(
            TextSpan(
              text: 'Sistema',
              style: base,
              children: [
                TextSpan(text: 'Ponto', style: base?.copyWith(color: BrandColors.wordmark)),
                TextSpan(text: 'Rep', style: base?.copyWith(color: BrandColors.rep)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
