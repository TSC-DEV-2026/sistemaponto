import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'surface_card.dart';

/// Abre o seletor de horário no meio da tela. Nulo quando a pessoa cancela.
Future<TimeOfDay?> pickTime(
  BuildContext context, {
  required TimeOfDay initial,
  String title = 'Escolha o horário',
}) => showDialog<TimeOfDay>(
  context: context,
  builder: (context) => TimeWheelDialog(initial: initial, title: title),
);

class TimeWheelDialog extends StatefulWidget {
  const TimeWheelDialog({
    required this.initial,
    required this.title,
    super.key,
  });

  final TimeOfDay initial;
  final String title;

  @override
  State<TimeWheelDialog> createState() => _TimeWheelDialogState();
}

class _TimeWheelDialogState extends State<TimeWheelDialog> {
  late int _hour = widget.initial.hour;
  late int _minute = widget.initial.minute;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: BrandColors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(32),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const IconTile(LucideIcons.clock3),
                  const SizedBox(width: 12),
                  Expanded(child: SectionLabel(widget.title)),
                ],
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(child: _WheelLabel('Hora')),
                  SizedBox(width: 24),
                  Expanded(child: _WheelLabel('Minuto')),
                ],
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: _Wheel.extent * 3,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: _Wheel.extent,
                      decoration: BoxDecoration(
                        color: BrandColors.tint,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _Wheel(
                            label: 'Hora',
                            count: 24,
                            value: _hour,
                            onChanged: (value) => setState(() => _hour = value),
                          ),
                        ),
                        const SizedBox(
                          width: 24,
                          child: ExcludeSemantics(
                            child: Text(
                              ':',
                              textAlign: TextAlign.center,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontSize: 28,
                                height: 1,
                                fontWeight: FontWeight.w700,
                                color: BrandColors.cta,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: _Wheel(
                            label: 'Minuto',
                            count: 60,
                            value: _minute,
                            onChanged: (value) =>
                                setState(() => _minute = value),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Navigator.of(
                        context,
                      ).pop(TimeOfDay(hour: _hour, minute: _minute)),
                      child: const Text('Confirmar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WheelLabel extends StatelessWidget {
  const _WheelLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 13, color: BrandColors.quiet),
    ),
  );
}

/// Números que rolam sem fim. O do meio é o escolhido.
class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.label,
    required this.count,
    required this.value,
    required this.onChanged,
  });

  static const extent = 52.0;

  final String label;
  final int count;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final _scroll = FixedExtentScrollController(initialItem: widget.value);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _text(int value) => '${value % widget.count}'.padLeft(2, '0');

  void _step(int by) => _scroll.jumpToItem(_scroll.selectedItem + by);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      value: _text(widget.value),
      increasedValue: _text(widget.value + 1),
      decreasedValue: _text(widget.value - 1),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: ExcludeSemantics(
        child: ListWheelScrollView.useDelegate(
          controller: _scroll,
          itemExtent: _Wheel.extent,
          physics: const FixedExtentScrollPhysics(),
          diameterRatio: 2.2,
          onSelectedItemChanged: (index) {
            HapticFeedback.selectionClick();
            widget.onChanged(index % widget.count);
          },
          childDelegate: ListWheelChildLoopingListDelegate(
            children: [
              for (var i = 0; i < widget.count; i++)
                Center(
                  child: Text(
                    _text(i),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: i == widget.value ? 30 : 22,
                      fontWeight: i == widget.value
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: i == widget.value
                          ? BrandColors.cta
                          : BrandColors.placeholder,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
