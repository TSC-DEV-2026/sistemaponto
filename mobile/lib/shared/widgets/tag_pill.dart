import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

enum TagTone { neutral, brand, good, warn, bad }

/// Etiqueta curta e arredondada.
class TagPill extends StatelessWidget {
  const TagPill(this.text, {this.tone = TagTone.neutral, super.key});

  final String text;
  final TagTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      TagTone.neutral => (BrandColors.panel, BrandColors.heading),
      TagTone.brand => (BrandColors.tint, BrandColors.cta),
      TagTone.good => (
        BrandColors.success.withValues(alpha: 0.12),
        BrandColors.successText,
      ),
      TagTone.warn => (
        BrandColors.warn.withValues(alpha: 0.22),
        BrandColors.onWarn,
      ),
      TagTone.bad => (
        BrandColors.danger.withValues(alpha: 0.12),
        BrandColors.dangerText,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
