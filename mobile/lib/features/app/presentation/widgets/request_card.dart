import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/busy_button.dart';
import '../../data/format.dart';

/// Cartão de uma solicitação: tipo, situação, período e detalhes.
class RequestCard extends StatelessWidget {
  const RequestCard({
    required this.request,
    required this.onCancel,
    this.showEmployee = false,
    super.key,
  });

  final Map<String, dynamic> request;
  final Future<void> Function() onCancel;
  final bool showEmployee;

  @override
  Widget build(BuildContext context) {
    final kind = '${request['kind']}';
    final status = '${request['status']}';
    final pending = status == 'pending';
    final note = '${request['note'] ?? ''}'.trim();
    final decision = '${request['decision_note'] ?? ''}'.trim();
    final photo = request['photo_url'];
    final employee = '${request['full_name'] ?? ''}'.trim();
    final startsOn = showDay('${request['starts_on'] ?? ''}');
    final endsOn = showDay('${request['ends_on'] ?? ''}');
    final punches = request['punches'];
    // A data do cabeçalho já vale para os horários do mesmo dia.
    final moments = <String>[
      if (punches is List)
        for (final value in punches) _momentText('$value', startsOn),
    ].where((value) => value.isNotEmpty).toList();
    final from = showClock('${request['starts_at'] ?? ''}');
    final until = showClock('${request['ends_at'] ?? ''}');
    final hours = from.isNotEmpty && until.isNotEmpty ? '$from às $until' : '';
    final period = [
      startsOn,
      if (endsOn != startsOn) endsOn,
    ].where((value) => value.isNotEmpty).join(' a ');

    final hasPhoto = photo is String && photo.isNotEmpty;
    final hasDetails =
        (showEmployee && employee.isNotEmpty) ||
        moments.isNotEmpty ||
        hours.isNotEmpty ||
        note.isNotEmpty ||
        decision.isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandColors.card),
        boxShadow: [
          BoxShadow(
            color: BrandColors.ink.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(18, 18, 18, pending ? 16 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: BrandColors.cta.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(requestKindIcon(kind), color: BrandColors.cta, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            requestKindLabel[kind] ?? kind,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: BrandColors.heading,
                            ),
                          ),
                          if (period.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              period,
                              style: const TextStyle(
                                fontSize: 14,
                                color: BrandColors.quiet,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(status: status),
                  ],
                ),
                if (hasDetails) ...[
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                ],
                if (showEmployee && employee.isNotEmpty)
                  _Detail(
                    icon: LucideIcons.userRound,
                    label: 'Funcionário',
                    child: _DetailText(employee, strong: true),
                  ),
                if (moments.isNotEmpty)
                  _Detail(
                    icon: LucideIcons.clock3,
                    label: moments.length == 1 ? 'Horário' : 'Horários',
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [for (final moment in moments) _TimeTag(moment)],
                      ),
                    ),
                  ),
                if (hours.isNotEmpty)
                  _Detail(
                    icon: LucideIcons.clock3,
                    label: 'Período do dia',
                    child: _DetailText(hours, strong: true),
                  ),
                if (note.isNotEmpty)
                  _Detail(
                    icon: LucideIcons.messageSquare,
                    label: 'Observação',
                    child: _DetailText(note),
                  ),
                if (decision.isNotEmpty)
                  _Detail(
                    icon: LucideIcons.messageSquareReply,
                    label: 'Resposta',
                    child: _DetailText(decision),
                  ),
                if (hasPhoto) ...[
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      photo,
                      height: 140,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Text(
                        'A foto do atestado não pôde ser exibida.',
                        style: TextStyle(fontSize: 13, color: BrandColors.quiet),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (pending) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Divider(height: 1),
            ),
            // Mesma folga em cima e embaixo. O texto termina na linha da etiqueta.
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
              child: Align(
                alignment: Alignment.centerRight,
                child: BusyButton(
                  kind: BusyButtonKind.text,
                  onPressed: onCancel,
                  label: 'Cancelar solicitação',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A data do cabeçalho já vale para o horário do mesmo dia.
String _momentText(String value, String startsOn) {
  final local = DateTime.tryParse(value)?.toLocal();
  final sameDay = local != null && showDay(dayStamp(local)) == startsOn;
  return sameDay ? showClock(value) : showWhen(value);
}

IconData requestKindIcon(String kind) {
  switch (kind) {
    case 'adjustment':
      return LucideIcons.clock3;
    case 'allowance':
      return LucideIcons.badgeCheck;
    case 'certificate':
      return LucideIcons.fileText;
    case 'leave':
      return LucideIcons.calendarOff;
    case 'vacation':
      return LucideIcons.sun;
    default:
      return LucideIcons.inbox;
  }
}

IconData requestStatusIcon(String status) => switch (status) {
  'pending' => LucideIcons.hourglass,
  'approved' => LucideIcons.circleCheck,
  'rejected' => LucideIcons.circleX,
  _ => LucideIcons.ban,
};

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      'pending' => (
        BrandColors.warn.withValues(alpha: 0.22),
        BrandColors.onWarn,
      ),
      'approved' => (
        BrandColors.success.withValues(alpha: 0.12),
        BrandColors.successText,
      ),
      'rejected' => (
        BrandColors.danger.withValues(alpha: 0.12),
        BrandColors.dangerText,
      ),
      _ => (BrandColors.panel, BrandColors.heading),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(requestStatusIcon(status), size: 13, color: foreground),
          const SizedBox(width: 4),
          Text(
            requestStatusLabel[status] ?? status,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ícone e rótulo em cima; o valor embaixo, desde o começo da linha.
class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.label, required this.child});

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: BrandColors.cta),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: BrandColors.quiet,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _DetailText extends StatelessWidget {
  const _DetailText(this.text, {this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 15,
        height: 1.4,
        fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
        color: BrandColors.heading,
      ),
    );
  }
}

class _TimeTag extends StatelessWidget {
  const _TimeTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: BrandColors.panel,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: BrandColors.heading,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
