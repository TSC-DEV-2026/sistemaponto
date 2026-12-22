import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistemaponto_relogio/app/app.dart';
import 'package:sistemaponto_relogio/core/theme/app_theme.dart';
import 'package:sistemaponto_relogio/data/network/device_vault.dart';
import 'package:sistemaponto_relogio/features/device/presentation/screens/home_screen.dart';
import 'package:sistemaponto_relogio/features/device/presentation/screens/setup_screen.dart';
import 'package:sistemaponto_relogio/features/device/presentation/widgets/live_clock.dart';
import 'package:sistemaponto_relogio/features/device/presentation/widgets/punch_option.dart';
import 'package:sistemaponto_relogio/features/device/presentation/widgets/qr_punch_review.dart';
import 'package:sistemaponto_relogio/features/device/providers/device_provider.dart';
import 'package:sistemaponto_relogio/shared/widgets/punch_toast.dart';

class _FakeDevice extends DeviceController {
  @override
  DeviceState build() {
    return const DeviceState(
      ready: true,
      publicId: 'aparelho-1',
      grants: [DeviceGrant(tenantId: 1, key: 'chave')],
      face: true,
      qr: false,
    );
  }

  @override
  Future<void> sync() async {}
}

void _phone(WidgetTester tester, [Size size = const Size(407, 904)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _home() {
  return ProviderScope(
    overrides: [deviceProvider.overrideWith(_FakeDevice.new)],
    child: MaterialApp(theme: appTheme(), home: const Scaffold(body: HomeScreen())),
  );
}

void main() {
  test('data e hora por extenso', () {
    final at = DateTime(2026, 12, 22, 8, 5);
    expect(clockLabel(at), '08:05');
    expect(dayLabel(at), 'Terça-feira, 22 de dezembro');
  });

  testWidgets('o relógio anda sozinho', (tester) async {
    var at = DateTime(2026, 12, 22, 23, 59);
    await tester.pumpWidget(MaterialApp(theme: appTheme(), home: LiveClock(now: () => at)));
    expect(find.text('23:59'), findsOneWidget);
    at = DateTime(2026, 12, 23);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('Quarta-feira, 23 de dezembro'), findsOneWidget);
  });

  testWidgets('só o que a organização usa fica ligado', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_home());
    await tester.pump();
    final options = tester.widgetList<PunchOption>(find.byType(PunchOption)).toList();
    expect(options[0].onTap, isNotNull);
    expect(options[1].onTap, isNull);
    expect(find.text('Nenhuma organização deste aparelho usa QR Code'), findsOneWidget);
    expect(find.text('1 organização neste aparelho'), findsOneWidget);
  });

  testWidgets('o início cabe em tela pequena e deitada', (tester) async {
    for (final size in const [Size(320, 480), Size(904, 407)]) {
      _phone(tester, size);
      await tester.pumpWidget(_home());
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('trocar de aba não pinta branco por cima do fundo', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      ProviderScope(overrides: [deviceProvider.overrideWith(_FakeDevice.new)], child: const RelogioApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Organização'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    final white = find.ancestor(
      of: find.byType(SetupScreen),
      matching: find.byWidgetPredicate((widget) => widget is ColoredBox && widget.color == BrandColors.white),
    );
    expect(white, findsNothing);
  });

  testWidgets('a conferência do QR pede a selfie primeiro', (tester) async {
    _phone(tester);
    var selfies = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: QrPunchReview(onBack: () {}, onSelfie: () async => selfies++, onSend: () async {}),
      ),
    );
    expect(find.text('Registrar ponto'), findsNothing);
    await tester.tap(find.text('Tirar selfie'));
    await tester.pump();
    expect(selfies, 1);
  });

  testWidgets('ponto guardado no aparelho sai como aviso', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPunchToast(context, message: 'Guardada.', ok: true, stored: true),
              child: const Text('mostrar'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mostrar'));
    await tester.pump();
    expect(find.text('Aviso'), findsOneWidget);
    expect(find.text('Guardada.'), findsOneWidget);
  });
}