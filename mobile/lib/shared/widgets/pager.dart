import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Página atual, anterior e próxima.
class Pager extends StatelessWidget {
  const Pager({
    required this.page,
    required this.total,
    required this.limit,
    required this.onPage,
    super.key,
  });

  final int page;
  final int total;
  final int limit;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final pages = (total / limit).ceil();
    return Row(
      children: [
        IconButton(
          tooltip: 'Anterior',
          onPressed: page <= 1 ? null : () => onPage(page - 1),
          icon: const Icon(LucideIcons.chevronLeft),
        ),
        Expanded(
          child: Text(
            'Página $page de $pages ($total itens)',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: BrandColors.quiet),
          ),
        ),
        IconButton(
          tooltip: 'Próxima',
          onPressed: page >= pages ? null : () => onPage(page + 1),
          icon: const Icon(LucideIcons.chevronRight),
        ),
      ],
    );
  }
}
