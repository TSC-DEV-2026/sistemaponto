import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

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

String clockLabel(DateTime at) => '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

String dayLabel(DateTime at) => '${_weekdays[at.weekday - 1]}, ${at.day} de ${_months[at.month - 1]}';

/// Hora do aparelho, a mesma que vai na marcação.
class LiveClock extends StatefulWidget {
  const LiveClock({this.now = DateTime.now, super.key});

  final DateTime Function() now;

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  late DateTime _at = widget.now();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final next = widget.now();
      if (clockLabel(next) != clockLabel(_at) || next.day != _at.day) {
        setState(() => _at = next);
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          clockLabel(_at),
          style: text.displayLarge?.copyWith(
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            color: BrandColors.heading,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(dayLabel(_at), style: text.bodyLarge?.copyWith(color: BrandColors.quiet)),
      ],
    );
  }
}
