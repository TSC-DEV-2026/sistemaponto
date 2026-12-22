import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'surface_card.dart';

/// Cartão com linhas.
class ActionGroup extends StatelessWidget {
  const ActionGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (index, child) in children.indexed) ...[
              // A linha começa no texto, depois do ícone.
              if (index > 0) const Divider(height: 1, indent: 68),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// Linha com ícone, texto e apoio. Mostra o giro enquanto a ação não termina.
class ActionRow extends StatefulWidget {
  const ActionRow({
    required this.icon,
    required this.label,
    this.detail,
    this.trailing,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final IconData? trailing;
  final FutureOr<void> Function()? onTap;

  @override
  State<ActionRow> createState() => _ActionRowState();
}

class _ActionRowState extends State<ActionRow> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.onTap?.call();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final trailing = widget.trailing;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: widget.onTap == null ? null : _run,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconTile(widget.icon),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.heading,
                    ),
                  ),
                  if (detail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: BrandColors.quiet,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(left: 12),
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (trailing != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Icon(
                  trailing,
                  size: 18,
                  color: widget.onTap == null
                      ? BrandColors.cta
                      : BrandColors.quiet,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Sair, em vermelho e separado das outras ações.
class LogoutButton extends StatelessWidget {
  const LogoutButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: BrandColors.danger.withValues(alpha: 0.12),
        foregroundColor: BrandColors.dangerText,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: const Icon(LucideIcons.logOut, size: 18),
      label: const Text('Sair'),
    );
  }
}
