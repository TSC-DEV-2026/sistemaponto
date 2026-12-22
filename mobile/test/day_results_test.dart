import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/features/app/data/format.dart';
import 'package:sistemaponto/features/app/presentation/widgets/day_results.dart';
import 'package:sistemaponto/features/app/presentation/widgets/punch_days.dart';

Map<String, dynamic> _day(
  String date, {
  int worked = 0,
  int expected = 480,
  int extra = 0,
  int shortage = 0,
  int bank = 0,
  bool absence = false,
  bool incomplete = false,
}) => {
  'work_date': date,
  'worked_minutes': worked,
  'contracted_minutes': expected,
  'overtime_minutes': extra,
  'shortage_minutes': shortage,
  'bank_minutes': bank,
  'absence': absence,
  'incomplete': incomplete,
};

void main() {
  final now = DateTime(2026, 12, 8, 10);

  test('dia que ainda não chegou não aparece como falta', () {
    final days = pastDays([
      _day('2026-12-07', worked: 480),
      _day('2026-12-08'),
      _day('2026-12-09', absence: true, shortage: 480),
    ], now);
    expect(
      [for (final day in days) day['work_date']],
      ['2026-12-08', '2026-12-07'],
    );
  });

  test('etiqueta mostra um único resultado do dia', () {
    String? tag(Map<String, dynamic> day, {bool today = false}) =>
        dayTag(day, today: today)?.text;
    final missed = _day('2026-12-07', absence: true, shortage: 480);
    expect(tag(missed), 'Falta');
    expect(tag(missed, today: true), 'Hoje');
    expect(tag(_day('2026-12-07', incomplete: true)), 'Incompleto');
    expect(tag(_day('2026-12-07', extra: 32)), 'Extra 00:32');
    expect(tag(_day('2026-12-07', shortage: 19)), 'Faltou 00:19');
    expect(tag(_day('2026-12-07', bank: -19)), 'Banco -00:19');
    expect(tag(_day('2026-12-07', worked: 480)), isNull);
  });

  testWidgets('o débito de hoje fica fora do total do mês', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: MonthSummary(
            days: [
              _day('2026-12-08', worked: 60, shortage: 420),
              _day('2026-12-07', worked: 461, shortage: 19),
            ],
            now: now,
            usesBank: false,
          ),
        ),
      ),
    );
    expect(find.text('08:41'), findsOneWidget);
    expect(find.text('00:19'), findsOneWidget);
  });

  test('marcações ficam por dia, com horários em ordem', () {
    String at(int day, int hour) =>
        DateTime(2026, 12, day, hour).toUtc().toIso8601String();
    final days = punchesByDay([
      {'occurred_at': at(7, 17)},
      {'occurred_at': at(8, 8)},
      {'occurred_at': at(7, 8)},
    ]);
    expect([for (final item in days) item.day.day], [8, 7]);
    expect(
      [for (final punch in days.last.punches) showClock(punch['occurred_at'])],
      ['08:00', '17:00'],
    );
  });
}