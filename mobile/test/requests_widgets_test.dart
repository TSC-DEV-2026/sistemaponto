import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/features/app/data/format.dart';
import 'package:sistemaponto/features/app/presentation/widgets/request_card.dart';
import 'package:sistemaponto/shared/widgets/select_field.dart';

Widget _host(Widget child) => MaterialApp(
  theme: appTheme(),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: child,
    ),
  ),
);

/// A fonte de teste é bem mais larga que a real. Usa a largura do aparelho.
void _narrow(WidgetTester tester) {
  tester.view.physicalSize = const Size(407, 904);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('filtro abre a lista no campo, escolhe e fecha sem mudar', (tester) async {
    _narrow(tester);
    final chosen = <String>[];
    await tester.pumpWidget(
      _host(
        SelectField(
          label: 'Tipo',
          allLabel: 'Todos',
          value: '',
          options: requestKindLabel,
          onChanged: chosen.add,
        ),
      ),
    );

    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Atestado')).dy,
      greaterThan(tester.getBottomLeft(find.byType(SelectField)).dy),
    );
    await tester.tapAt(const Offset(5, 890));
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);

    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atestado'));
    await tester.pumpAndSettle();
    expect(chosen, ['certificate']);
  });

  testWidgets('cartão separa os horários e cabe em tela estreita', (
    tester,
  ) async {
    _narrow(tester);
    String at(int hour) => DateTime(2026, 12, 1, hour).toIso8601String();
    await tester.pumpWidget(
      _host(
        RequestCard(
          onCancel: () async {},
          showEmployee: true,
          request: {
            'kind': 'adjustment',
            'status': 'pending',
            'full_name': 'Maria Aparecida dos Santos Oliveira',
            'starts_on': '2026-12-01',
            'ends_on': '2026-12-01',
            'punches': [at(8), at(12), at(13), at(17)],
            'note': 'Esqueci de registrar.',
            'decision_note': null,
          },
        ),
      ),
    );

    for (final text in ['08:00', '12:00', '13:00', '17:00']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.text('Funcionário'), findsOneWidget);
    expect(find.text('Cancelar solicitação'), findsOneWidget);

    final lineLeft = tester.getTopLeft(find.byType(Divider).first).dx;
    expect(tester.getTopLeft(find.byType(Wrap)).dx, lineLeft);
    expect(tester.getTopLeft(find.text('Esqueci de registrar.')).dx, lineLeft);

    final cancel = tester.getCenter(find.text('Cancelar solicitação')).dy;
    final line = tester.getCenter(find.byType(Divider).last).dy;
    final bottom = tester.getBottomLeft(find.byType(RequestCard)).dy;
    expect(cancel - line, moreOrLessEquals(bottom - cancel, epsilon: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('abono de algumas horas mostra o período do dia', (tester) async {
    await tester.pumpWidget(
      _host(
        RequestCard(
          onCancel: () async {},
          request: {
            'kind': 'allowance',
            'status': 'approved',
            'starts_on': '2026-12-01',
            'ends_on': '2026-12-01',
            'starts_at': DateTime(2026, 12, 1, 8).toIso8601String(),
            'ends_at': DateTime(2026, 12, 1, 12).toIso8601String(),
          },
        ),
      ),
    );
    expect(find.text('08:00 às 12:00'), findsOneWidget);
  });
}
