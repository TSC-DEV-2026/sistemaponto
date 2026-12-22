import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../../shared/widgets/tag_pill.dart';
import '../../data/format.dart';

/// Marcações agrupadas por dia: dia mais novo primeiro, horários em ordem.
List<({DateTime day, List<Map<String, dynamic>> punches})> punchesByDay(
  List<Map<String, dynamic>> punches,
) {
  final days = <DateTime, List<Map<String, dynamic>>>{};
  for (final punch in punches) {
    final when = DateTime.tryParse('${punch['occurred_at']}')?.toLocal();
    if (when != null) {
      days
          .putIfAbsent(DateTime(when.year, when.month, when.day), () => [])
          .add(punch);
    }
  }
  DateTime at(Map<String, dynamic> punch) =>
      DateTime.parse('${punch['occurred_at']}');
  return [
    for (final MapEntry(:key, :value) in days.entries)
      (day: key, punches: value..sort((a, b) => at(a).compareTo(at(b)))),
  ]..sort((a, b) => b.day.compareTo(a.day));
}

/// Um dia com todas as marcações.
class PunchDayCard extends StatelessWidget {
  const PunchDayCard({required this.day, required this.punches, super.key});

  final DateTime day;
  final List<Map<String, dynamic>> punches;

  @override
  Widget build(BuildContext context) {
    final valid = punches.where((punch) => punch['valid'] != false).toList();
    final old = punches.where((punch) => punch['valid'] == false).toList();
    final relative = showRelativeDay(day.toIso8601String());
    final near = relative == 'Hoje' || relative == 'Ontem';
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: SectionLabel(dayTitle(day))),
              if (near) ...[
                const SizedBox(width: 8),
                TagPill(relative, tone: TagTone.brand),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (valid.isEmpty)
            const Text(
              'Nenhuma marcação válida.',
              style: TextStyle(fontSize: 14, color: BrandColors.quiet),
            )
          else
            _PunchGrid(punches: valid),
          if (old.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Não valem mais',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: BrandColors.quiet,
              ),
            ),
            const SizedBox(height: 8),
            _PunchGrid(punches: old, old: true),
          ],
        ],
      ),
    );
  }
}

class _PunchGrid extends StatelessWidget {
  const _PunchGrid({required this.punches, this.old = false});

  final List<Map<String, dynamic>> punches;
  final bool old;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final punch in punches)
              SizedBox(width: width, child: _PunchTile(punch: punch, old: old)),
          ],
        );
      },
    );
  }
}

class _PunchTile extends StatelessWidget {
  const _PunchTile({required this.punch, required this.old});

  final Map<String, dynamic> punch;
  final bool old;

  @override
  Widget build(BuildContext context) {
    final source = '${punch['source'] ?? ''}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: old ? BrandColors.white : BrandColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: old ? BrandColors.card : BrandColors.panel),
      ),
      child: Row(
        children: [
          Icon(
            punchSourceIcon(source),
            size: 18,
            color: old ? BrandColors.quiet : BrandColors.cta,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showClock('${punch['occurred_at']}'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: old ? BrandColors.quiet : BrandColors.heading,
                    decoration: old ? TextDecoration.lineThrough : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  punchSourceLabel[source] ?? 'Marcação',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: BrandColors.quiet,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData punchSourceIcon(String source) => switch (source) {
  'face' => LucideIcons.scanFace,
  'qr' => LucideIcons.qrCode,
  'employee' => LucideIcons.smartphone,
  'admin' || 'manual' => LucideIcons.pencil,
  'approved_request' => LucideIcons.inbox,
  'afd' => LucideIcons.fileText,
  _ => LucideIcons.clock3,
};
