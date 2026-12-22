import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../../shared/widgets/tag_pill.dart';
import '../../data/format.dart';

int _minutes(Map<String, dynamic> day, String key) {
  final value = day[key];
  return value is num ? value.toInt() : 0;
}

DateTime? _dateOf(Map<String, dynamic> day) =>
    DateTime.tryParse('${day['work_date']}');

/// Dias até hoje, do mais novo para o mais antigo. A API devolve o mês
/// inteiro, e um dia que ainda não chegou viria como falta.
List<Map<String, dynamic>> pastDays(
  List<Map<String, dynamic>> days,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  return [
    for (final day in days)
      if (_dateOf(day) case final date? when !date.isAfter(today)) day,
  ]..sort((a, b) => _dateOf(b)!.compareTo(_dateOf(a)!));
}

/// Etiqueta do dia. O dia de hoje ainda está aberto: não é falta nem débito.
({String text, TagTone tone})? dayTag(
  Map<String, dynamic> day, {
  required bool today,
}) {
  if (today) {
    return (text: 'Hoje', tone: TagTone.brand);
  }
  if (day['absence'] == true) {
    return (text: 'Falta', tone: TagTone.bad);
  }
  if (day['incomplete'] == true) {
    return (text: 'Incompleto', tone: TagTone.warn);
  }
  if (day['holiday'] == true) {
    return (text: 'Feriado', tone: TagTone.brand);
  }
  final bank = _minutes(day, 'bank_minutes');
  if (bank != 0) {
    return bank > 0
        ? (text: 'Banco +${showMinutes(bank)}', tone: TagTone.good)
        : (text: 'Banco ${showMinutes(bank)}', tone: TagTone.warn);
  }
  final extra = _minutes(day, 'overtime_minutes');
  if (extra > 0) {
    return (text: 'Extra ${showMinutes(extra)}', tone: TagTone.good);
  }
  final shortage = _minutes(day, 'shortage_minutes');
  if (shortage > 0) {
    return (text: 'Faltou ${showMinutes(shortage)}', tone: TagTone.warn);
  }
  return null;
}

/// Totais do mês até hoje.
class MonthSummary extends StatelessWidget {
  const MonthSummary({
    required this.days,
    required this.now,
    required this.usesBank,
    super.key,
  });

  /// Dias já filtrados por [pastDays].
  final List<Map<String, dynamic>> days;
  final DateTime now;
  final bool usesBank;

  @override
  Widget build(BuildContext context) {
    int total(String key, {bool withToday = true}) {
      var sum = 0;
      for (final day in days) {
        if (withToday || !DateUtils.isSameDay(_dateOf(day), now)) {
          sum += _minutes(day, key);
        }
      }
      return sum;
    }

    final tiles = [
      _Metric(
        icon: LucideIcons.clock3,
        label: 'Trabalhadas',
        value: total('worked_minutes'),
      ),
      _Metric(
        icon: LucideIcons.calendarClock,
        label: 'Previstas',
        value: total('contracted_minutes'),
      ),
      if (!usesBank) ...[
        _Metric(
          icon: LucideIcons.trendingUp,
          label: 'Extras',
          value: total('overtime_minutes'),
          color: BrandColors.successText,
        ),
        _Metric(
          icon: LucideIcons.trendingDown,
          label: 'Faltantes',
          value: total('shortage_minutes', withToday: false),
          color: BrandColors.dangerText,
        ),
      ],
    ];
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(monthTitle(now)),
          const SizedBox(height: 2),
          const Text(
            'Total de horas até hoje',
            style: TextStyle(fontSize: 13, color: BrandColors.quiet),
          ),
          for (var i = 0; i < tiles.length; i += 2) ...[
            SizedBox(height: i == 0 ? 14 : 10),
            Row(
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 10),
                Expanded(child: tiles[i + 1]),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    this.color = BrandColors.heading,
  });

  final IconData icon;
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BrandColors.panel,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: BrandColors.cta),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: BrandColors.quiet,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            showMinutes(value),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: value == 0 ? BrandColors.heading : color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Um cartão por semana, com um dia em cada linha.
class WeekCards extends StatelessWidget {
  const WeekCards({required this.days, required this.now, super.key});

  /// Dias já filtrados por [pastDays].
  final List<Map<String, dynamic>> days;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final weeks = <DateTime, List<Map<String, dynamic>>>{};
    for (final day in days) {
      final date = _dateOf(day)!;
      final monday = DateTime(date.year, date.month, date.day - date.weekday + 1);
      weeks.putIfAbsent(monday, () => []).add(day);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final week in weeks.values) ...[
          const SizedBox(height: 24),
          SectionLabel(spanTitle(_dateOf(week.last)!, _dateOf(week.first)!)),
          const SizedBox(height: 10),
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final (index, day) in week.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  _DayRow(
                    day: day,
                    date: _dateOf(day)!,
                    today: DateUtils.isSameDay(_dateOf(day), now),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.date, required this.today});

  final Map<String, dynamic> day;
  final DateTime date;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final worked = _minutes(day, 'worked_minutes');
    final expected = _minutes(day, 'contracted_minutes');
    final tag = dayTag(day, today: today);
    final idle = worked == 0 && expected == 0;
    final entry = showClock('${day['first_entry_at'] ?? ''}');
    final exit = showClock('${day['last_exit_at'] ?? ''}');
    final span = entry.isEmpty
        ? ''
        : exit.isEmpty
        ? 'Entrada às $entry'
        : '$entry às $exit';
    final delay = _minutes(day, 'delay_minutes');
    final night = _minutes(day, 'night_additional_minutes');
    final extra = _minutes(day, 'overtime_minutes');
    final warnings = day['warnings'];
    final notes = [
      if (delay > 0) 'Atraso de ${showMinutes(delay)}',
      // Sem etiqueta de extra, o valor aparece aqui.
      if (extra > 0 && !(tag?.text.startsWith('Extra') ?? false))
        'Horas extras ${showMinutes(extra)}',
      if (night > 0) 'Adicional noturno ${showMinutes(night)}',
      if (warnings is List)
        for (final item in warnings)
          if ('$item'.isNotEmpty && !(idle && item == 'Sem jornada prevista'))
            '$item',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Text(
                  '${date.day}'.padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    color: today ? BrandColors.cta : BrandColors.heading,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  shortWeekday(date),
                  style: const TextStyle(
                    fontSize: 12,
                    color: BrandColors.quiet,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (idle)
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Text(
                      'Sem horas previstas',
                      style: TextStyle(fontSize: 14, color: BrandColors.quiet),
                    ),
                  )
                else
                  Text.rich(
                    TextSpan(
                      text: showMinutes(worked),
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.heading,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      children: [
                        TextSpan(
                          text: '  de ${showMinutes(expected)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: BrandColors.quiet,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (span.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    span,
                    style: const TextStyle(
                      fontSize: 13,
                      color: BrandColors.quiet,
                    ),
                  ),
                ],
                for (final note in notes) ...[
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          LucideIcons.info,
                          size: 14,
                          color: BrandColors.cta,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          note,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: BrandColors.heading,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (tag != null) ...[
            const SizedBox(width: 8),
            TagPill(tag.text, tone: tag.tone),
          ],
        ],
      ),
    );
  }
}
