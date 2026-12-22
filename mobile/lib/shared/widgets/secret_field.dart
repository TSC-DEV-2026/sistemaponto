import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'form_fields.dart';

/// Campo de senha com o rótulo acima e o botão de mostrar.
class SecretField extends StatefulWidget {
  const SecretField({
    required this.controller,
    required this.label,
    required this.hint,
    this.action = TextInputAction.next,
    this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputAction action;
  final VoidCallback? onSubmitted;

  @override
  State<SecretField> createState() => _SecretFieldState();
}

class _SecretFieldState extends State<SecretField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );
    final submit = widget.onSubmitted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: FieldLabel(widget.label)),
        Semantics(
          label: widget.label,
          child: TextField(
            controller: widget.controller,
            obscureText: !_visible,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: widget.action,
            onSubmitted: submit == null ? null : (_) => submit(),
            style: const TextStyle(fontSize: 15, color: BrandColors.heading),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: const TextStyle(
                fontSize: 15,
                color: BrandColors.quiet,
              ),
              fillColor: BrandColors.panel,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              enabledBorder: border(BrandColors.stroke),
              focusedBorder: border(BrandColors.cta, 1.5),
              prefixIcon: const Icon(
                LucideIcons.lock,
                size: 18,
                color: BrandColors.cta,
              ),
              suffixIcon: IconButton(
                tooltip: _visible ? 'Ocultar senha' : 'Mostrar senha',
                onPressed: () => setState(() => _visible = !_visible),
                icon: Icon(
                  _visible ? LucideIcons.eyeOff : LucideIcons.eye,
                  size: 20,
                  color: BrandColors.quiet,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
