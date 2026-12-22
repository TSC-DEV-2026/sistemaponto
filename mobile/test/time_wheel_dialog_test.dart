import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/shared/widgets/time_wheel_dialog.dart';

void main() {
  Future<List<TimeOfDay?>> open(WidgetTester tester, TimeOfDay initial) async {
    final results = <TimeOfDay?>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  results.add(await pickTime(context, initial: initial)),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('rolar muda a hora e o minuto, inclusive na volta do zero', (
    tester,
  ) async {
    final results = await open(tester, const TimeOfDay(hour: 8, minute: 0));
    final wheels = find.byType(ListWheelScrollView);
    await tester.timedDrag(
      wheels.first,
      const Offset(0, -52),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    await tester.timedDrag(
      wheels.last,
      const Offset(0, 52),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(results, [const TimeOfDay(hour: 9, minute: 59)]);
  });

  testWidgets('cancelar não devolve horário', (tester) async {
    final results = await open(tester, const TimeOfDay(hour: 8, minute: 0));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });
}