String dayStamp(DateTime day) {
  final month = day.month.toString().padLeft(2, '0');
  final date = day.day.toString().padLeft(2, '0');
  return '${day.year}-$month-$date';
}

DateTime monthStart(DateTime day) => DateTime(day.year, day.month, 1);

DateTime monthEnd(DateTime day) => DateTime(day.year, day.month + 1, 0);

String stampAt(DateTime day, int hour, int minute) {
  final local = DateTime(day.year, day.month, day.day, hour, minute);
  return local.toUtc().toIso8601String();
}

String showDay(String? value) {
  final text = (value ?? '').trim();
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
  if (match != null) {
    return '${match.group(3)}/${match.group(2)}/${match.group(1)}';
  }
  final parsed = DateTime.tryParse(text);
  if (parsed == null) {
    return '';
  }
  final local = parsed.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final date = local.day.toString().padLeft(2, '0');
  return '$date/$month/${local.year}';
}

String showWhen(String? iso) {
  final parsed = DateTime.tryParse(iso ?? '');
  if (parsed == null) {
    return '';
  }
  final local = parsed.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  final clock = '$hour:$minute';
  final day = DateTime(local.year, local.month, local.day);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) {
    return 'Hoje $clock';
  }
  if (day == today.subtract(const Duration(days: 1))) {
    return 'Ontem $clock';
  }
  return '${showDay(iso)} $clock';
}

String showClock(String? iso) {
  final parsed = DateTime.tryParse(iso ?? '');
  if (parsed == null) {
    return '';
  }
  final local = parsed.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String showRelativeDay(String? iso) {
  final parsed = DateTime.tryParse(iso ?? '');
  if (parsed == null) {
    return '';
  }
  final local = parsed.toLocal();
  final day = DateTime(local.year, local.month, local.day);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) {
    return 'Hoje';
  }
  if (day == today.subtract(const Duration(days: 1))) {
    return 'Ontem';
  }
  return showDay(iso);
}

String punchDetailLabel(Object? source) {
  switch ('$source') {
    case 'face':
      return 'Reconhecimento facial';
    case 'qr':
      return 'QR Code';
    case 'employee':
      return 'Marcação pelo app';
    case 'admin':
    case 'manual':
      return 'Marcação manual';
    case 'approved_request':
      return 'Solicitação aprovada';
    case 'afd':
      return 'Arquivo AFD';
    default:
      return punchSourceLabel['$source'] ?? 'Marcação';
  }
}

const _weekdays = [
  'Segunda-feira',
  'Terça-feira',
  'Quarta-feira',
  'Quinta-feira',
  'Sexta-feira',
  'Sábado',
  'Domingo',
];

const _months = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// "Seg", "Ter", "Sáb"…
String shortWeekday(DateTime day) => _weekdays[day.weekday - 1].substring(0, 3);

/// "Dezembro de 2026".
String monthTitle(DateTime day) {
  final name = _months[day.month - 1];
  return '${name[0].toUpperCase()}${name.substring(1)} de ${day.year}';
}

/// "Terça-feira, 8 de dezembro". O ano só aparece quando não é o atual.
String dayTitle(DateTime day) {
  final year = day.year == DateTime.now().year ? '' : ' de ${day.year}';
  return '${_weekdays[day.weekday - 1]}, ${day.day} de ${_months[day.month - 1]}$year';
}

/// "7 a 13 de dezembro", para dias do mesmo mês.
String spanTitle(DateTime first, DateTime last) {
  final month = _months[last.month - 1];
  return first.day == last.day
      ? '${last.day} de $month'
      : '${first.day} a ${last.day} de $month';
}

String showMinutes(Object? value) {
  final minutes = value is int ? value : int.tryParse('$value') ?? 0;
  final sign = minutes < 0 ? '-' : '';
  final absolute = minutes.abs();
  final hours = (absolute ~/ 60).toString().padLeft(2, '0');
  final rest = (absolute % 60).toString().padLeft(2, '0');
  return '$sign$hours:$rest';
}

const requestKindLabel = {
  'adjustment': 'Correção',
  'allowance': 'Abono',
  'certificate': 'Atestado',
  'leave': 'Afastamento',
  'vacation': 'Férias',
};

const requestStatusLabel = {
  'pending': 'Pendente',
  'approved': 'Aprovada',
  'rejected': 'Recusada',
  'cancelled': 'Cancelada',
};

const punchSourceLabel = {
  'employee': 'Botão',
  'admin': 'Manual',
  'manual': 'Manual',
  'approved_request': 'Solicitação',
  'afd': 'Arquivo',
  'qr': 'QR Code',
  'face': 'Rosto',
};

const employeeNoticeTitle = {
  'request_approved': 'Solicitação aprovada',
  'request_rejected': 'Solicitação recusada',
  'request_cancelled': 'Solicitação cancelada',
  'incomplete_punch': 'Marcações incompletas',
};

const employeeNoticeLabel = {
  'request_approved': 'Sua solicitação foi aprovada.',
  'request_rejected': 'Sua solicitação foi recusada.',
  'request_cancelled': 'Sua solicitação foi cancelada.',
  'incomplete_punch': 'Há um dia com quantidade ímpar de marcações.',
};
