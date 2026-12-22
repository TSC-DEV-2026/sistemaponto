import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Cartão branco padrão das telas.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandColors.card),
        boxShadow: [
          BoxShadow(
            color: BrandColors.ink.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Título da tela.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
      color: BrandColors.heading,
    ),
  );
}

/// Topo das telas internas: seta e título na mesma linha.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader(this.text, {required this.onBack, super.key});

  final String text;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // A seta encosta na borda dos cartões; a área de toque segue grande.
        IconButton(
          tooltip: 'Voltar',
          onPressed: onBack,
          alignment: Alignment.centerLeft,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 38, height: 48),
          style: IconButton.styleFrom(
            foregroundColor: BrandColors.heading,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
          ),
          icon: const Icon(LucideIcons.arrowLeft, size: 24),
        ),
        Expanded(child: ScreenTitle(text)),
      ],
    );
  }
}

/// Título de um grupo de cartões ou de campos.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: BrandColors.heading,
    ),
  );
}

/// Quadrado claro com ícone, usado no começo dos cartões.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {this.size = 40, super.key});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: BrandColors.cta.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: BrandColors.cta, size: size / 2),
  );
}
