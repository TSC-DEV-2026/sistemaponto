import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Marca no estilo da sidebar do site: fundo escuro, "Sistema" branco, "Ponto" claro, "Rep" dourado.
class BrandMarkBanner extends StatelessWidget {
  const BrandMarkBanner({this.centered = false, super.key});

  final bool centered;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: BrandColors.white,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
    );
    return ColoredBox(
      color: BrandColors.markPanel,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Align(
            alignment: centered ? Alignment.center : Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                text: 'Sistema',
                style: base,
                children: [
                  TextSpan(text: 'Ponto', style: base?.copyWith(color: BrandColors.wordmarkOnDark)),
                  TextSpan(text: 'Rep', style: base?.copyWith(color: BrandColors.rep)),
                ],
              ),
              textAlign: centered ? TextAlign.center : TextAlign.start,
            ),
          ),
        ),
      ),
    );
  }
}
