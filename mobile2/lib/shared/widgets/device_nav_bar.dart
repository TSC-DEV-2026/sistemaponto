import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class DeviceNavItem {
  const DeviceNavItem({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
}

/// Barra de baixo em cápsula branca, como a do app do funcionário.
class DeviceNavBar extends StatelessWidget {
  const DeviceNavBar({required this.items, super.key});

  final List<DeviceNavItem> items;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Center(
          heightFactor: 1,
          child: Container(
            height: 64,
            constraints: const BoxConstraints(maxWidth: 480),
            decoration: BoxDecoration(
              color: BrandColors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: BrandColors.ink.withValues(alpha: 0.10), blurRadius: 20, offset: const Offset(0, 5)),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Row(children: [for (final item in items) Expanded(child: _Tab(item))]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab(this.item);

  final DeviceNavItem item;

  @override
  Widget build(BuildContext context) {
    final color = item.selected ? BrandColors.cta : BrandColors.quiet;
    return Semantics(
      button: true,
      selected: item.selected,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 52,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                color: BrandColors.cta.withValues(alpha: item.selected ? 0.12 : 0),
              ),
              child: Icon(item.icon, size: 20, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                height: 1.1,
                letterSpacing: 0,
                fontWeight: item.selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
