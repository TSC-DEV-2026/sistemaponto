import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

const _radius = BorderRadius.all(Radius.circular(16));

/// Rótulo que fica acima do campo.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {this.optional = false, super.key});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text.rich(
      TextSpan(
        text: text,
        children: [
          if (optional)
            const TextSpan(
              text: ' (opcional)',
              style: TextStyle(
                fontWeight: FontWeight.w400,
                color: BrandColors.quiet,
              ),
            ),
        ],
      ),
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: BrandColors.heading,
      ),
    ),
  );
}

/// Campo que abre um seletor, como data e hora.
class PickField extends StatelessWidget {
  const PickField({
    required this.label,
    required this.text,
    required this.icon,
    required this.onTap,
    super.key,
  });

  final String label;
  final String text;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: FieldLabel(label)),
        Semantics(
          button: true,
          label: '$label: $text',
          excludeSemantics: true,
          onTap: onTap,
          child: Material(
            color: BrandColors.panel,
            shape: const RoundedRectangleBorder(
              borderRadius: _radius,
              side: BorderSide(color: BrandColors.stroke),
            ),
            child: InkWell(
              borderRadius: _radius,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          text,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: BrandColors.heading,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(icon, size: 18, color: BrandColors.cta),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Campo de texto com o rótulo acima.
class LabeledTextField extends StatelessWidget {
  const LabeledTextField({
    required this.label,
    required this.controller,
    this.hint,
    this.optional = false,
    this.maxLines = 1,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool optional;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: _radius,
          borderSide: BorderSide(color: color, width: width),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: FieldLabel(label, optional: optional)),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            minLines: maxLines,
            maxLines: maxLines,
            style: const TextStyle(fontSize: 15, color: BrandColors.heading),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                fontSize: 15,
                color: BrandColors.quiet,
              ),
              fillColor: BrandColors.panel,
              contentPadding: const EdgeInsets.all(14),
              enabledBorder: border(BrandColors.stroke),
              focusedBorder: border(BrandColors.cta, 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
