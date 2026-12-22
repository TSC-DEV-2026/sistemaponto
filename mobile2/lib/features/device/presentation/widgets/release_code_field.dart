import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/release_code.dart';

class ReleaseCodeField extends StatelessWidget {
  const ReleaseCodeField({required this.controller, required this.enabled, required this.onSubmitted, super.key});

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Código de liberação', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Semantics(
          label: 'Código de liberação',
          child: TextField(
            controller: controller,
            enabled: enabled,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.visiblePassword,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: const [ReleaseCodeFormatter()],
            onSubmitted: (_) => onSubmitted(),
            style: style,
            decoration: InputDecoration(
              hintText: '••• ••• •••',
              hintStyle: style?.copyWith(color: BrandColors.stroke),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: BrandColors.cta.withValues(alpha: 0.35)),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: BrandColors.stroke),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: BrandColors.focus, width: 1.8),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
