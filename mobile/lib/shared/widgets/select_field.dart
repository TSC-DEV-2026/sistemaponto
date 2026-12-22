import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Campo de escolha com rótulo acima. A lista abre logo abaixo do campo.
class SelectField extends StatefulWidget {
  const SelectField({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.allLabel,
    this.hint = 'Selecione',
    this.iconOf,
    super.key,
  });

  final String label;

  /// Texto da opção vazia, que não filtra nada. Sem ele, é campo de formulário.
  final String? allLabel;

  /// Texto do campo de formulário ainda sem escolha.
  final String hint;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;
  final IconData Function(String value)? iconOf;

  @override
  State<SelectField> createState() => _SelectFieldState();
}

class _SelectFieldState extends State<SelectField> {
  final _fieldKey = GlobalKey();
  bool _open = false;

  Future<void> _show() async {
    final field = _fieldKey.currentContext?.findRenderObject();
    final overlay = Navigator.of(
      context,
      rootNavigator: true,
    ).overlay?.context.findRenderObject();
    if (_open || field is! RenderBox || overlay is! RenderBox) {
      return;
    }
    final origin = field.localToGlobal(
      Offset(0, field.size.height + 8),
      ancestor: overlay,
    );
    final iconOf = widget.iconOf;
    final allLabel = widget.allLabel;
    setState(() => _open = true);
    final next = await showMenu<String>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        origin & Size(field.size.width, 0),
        Offset.zero & overlay.size,
      ),
      constraints: BoxConstraints.tightFor(width: field.size.width),
      color: BrandColors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: BrandColors.ink.withValues(alpha: 0.35),
      elevation: 10,
      menuPadding: const EdgeInsets.all(6),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: BrandColors.card),
      ),
      items: [
        if (allLabel != null)
          _Option(
            value: '',
            label: allLabel,
            icon: iconOf == null ? null : LucideIcons.layoutGrid,
            selected: widget.value.isEmpty,
          ),
        for (final option in widget.options.entries)
          _Option(
            value: option.key,
            label: option.value,
            icon: iconOf?.call(option.key),
            selected: option.key == widget.value,
          ),
      ],
    );
    if (!mounted) {
      return;
    }
    setState(() => _open = false);
    if (next != null && next != widget.value) {
      widget.onChanged(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filled = widget.value.isNotEmpty;
    // Só o filtro ligado fica destacado.
    final active = filled && widget.allLabel != null;
    final text = filled
        ? widget.options[widget.value] ?? widget.value
        : widget.allLabel ?? widget.hint;
    final waiting = !filled && widget.allLabel == null;
    final icon = filled ? widget.iconOf?.call(widget.value) : null;
    final marked = active || _open;
    const radius = BorderRadius.all(Radius.circular(16));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Text(
            widget.label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: BrandColors.heading,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          expanded: _open,
          label: '${widget.label}: $text',
          excludeSemantics: true,
          onTap: _show,
          child: Material(
            key: _fieldKey,
            color: active
                ? BrandColors.tint
                : widget.allLabel == null
                ? BrandColors.panel
                : BrandColors.white,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: marked
                    ? BrandColors.cta
                    : widget.allLabel == null
                    ? BrandColors.stroke
                    : BrandColors.control,
                width: marked ? 1.5 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: _show,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      if (icon != null && widget.allLabel == null) ...[
                        Icon(icon, size: 18, color: BrandColors.cta),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: active
                                ? BrandColors.cta
                                : waiting
                                ? BrandColors.quiet
                                : BrandColors.heading,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          LucideIcons.chevronDown,
                          size: 18,
                          color: marked ? BrandColors.cta : BrandColors.quiet,
                        ),
                      ),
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

/// Linha da lista com destaque arredondado.
class _Option extends PopupMenuEntry<String> {
  const _Option({
    required this.value,
    required this.label,
    required this.icon,
    required this.selected,
  });

  final String value;
  final String label;
  final IconData? icon;
  final bool selected;

  @override
  double get height => 48;

  @override
  bool represents(String? value) => value == this.value;

  @override
  State<_Option> createState() => _OptionState();
}

class _OptionState extends State<_Option> {
  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    const radius = BorderRadius.all(Radius.circular(12));
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? BrandColors.tint : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => Navigator.of(context).pop(widget.value),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: 18,
                      color: selected ? BrandColors.cta : BrandColors.quiet,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: selected ? BrandColors.cta : BrandColors.heading,
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      LucideIcons.check,
                      size: 16,
                      color: BrandColors.cta,
                    ),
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
