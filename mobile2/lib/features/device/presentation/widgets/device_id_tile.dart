import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/punch_toast.dart';

/// É por este identificador que o aparelho aparece na lista do site.
class DeviceIdTile extends StatelessWidget {
  const DeviceIdTile({required this.publicId, super.key});

  final String publicId;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: publicId));
    if (context.mounted) {
      showPunchToast(context, message: 'Identificador copiado.', ok: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      decoration: BoxDecoration(color: BrandColors.panel, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          const Icon(LucideIcons.smartphone, size: 18, color: BrandColors.cta),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Identificador do aparelho', style: text.bodySmall),
                const SizedBox(height: 2),
                Text(publicId, style: text.bodySmall?.copyWith(color: BrandColors.heading, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _copy(context),
            tooltip: 'Copiar identificador',
            icon: const Icon(LucideIcons.copy, size: 18, color: BrandColors.quiet),
          ),
        ],
      ),
    );
  }
}
