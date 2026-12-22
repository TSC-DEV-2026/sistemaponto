import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistemaponto_relogio/core/errors/api_exception.dart';
import 'package:sistemaponto_relogio/core/theme/app_theme.dart';
import 'package:sistemaponto_relogio/core/utils/release_code.dart';
import 'package:sistemaponto_relogio/features/device/presentation/screens/setup_screen.dart';
import 'package:sistemaponto_relogio/features/device/providers/device_provider.dart';

class _FakeDevice extends DeviceController {
  _FakeDevice(this.sent, {this.error});

  final List<String> sent;
  final String? error;

  @override
  DeviceState build() {
    return const DeviceState(
      ready: true,
      publicId: 'fe680125-9d4c-472c-b065-7fea9e0bbeea',
      grants: [],
      face: false,
      qr: false,
    );
  }

  @override
  Future<void> enroll(String code) async {
    sent.add(code);
    if (error != null) {
      throw ApiException(error!, statusCode: 400);
    }
  }
}

Future<List<String>> _open(WidgetTester tester, {String? error}) async {
  tester.view.physicalSize = const Size(407, 904);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final sent = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [deviceProvider.overrideWith(() => _FakeDevice(sent, error: error))],
      child: MaterialApp(theme: appTheme(), home: const SetupScreen(adding: false)),
    ),
  );
  return sent;
}

void main() {
  TextEditingValue format(String text) {
    return const ReleaseCodeFormatter().formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)),
    );
  }

  test('o código fica em grupos de três e em maiúsculas', () {
    expect(format('h5xpm95s4').text, 'H5X PM9 5S4');
    expect(format('h5x-pm9 5s4zzz').text, 'H5X PM9 5S4');
    expect(format('h5xp').selection.end, 5);
  });

  test('apagar no meio mantém o cursor no lugar', () {
    const next = TextEditingValue(text: 'H5X P9 5S4', selection: TextSelection.collapsed(offset: 5));
    final value = const ReleaseCodeFormatter().formatEditUpdate(TextEditingValue.empty, next);
    expect(value.text, 'H5X P95 S4');
    expect(value.selection.end, 5);
  });

  testWidgets('código incompleto avisa e não vai para a API', (tester) async {
    final sent = await _open(tester);
    await tester.enterText(find.byType(TextField), 'H5X');
    await tester.tap(find.text('Liberar'));
    await tester.pump();
    expect(find.text('O código tem 9 letras e números.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('código completo vai sem os espaços', (tester) async {
    final sent = await _open(tester);
    await tester.enterText(find.byType(TextField), 'h5xpm95s4');
    await tester.tap(find.text('Liberar'));
    await tester.pump();
    expect(sent, ['H5XPM95S4']);
    expect(find.text('Aparelho liberado.'), findsOneWidget);
  });

  testWidgets('recusa da API aparece no aviso', (tester) async {
    await _open(tester, error: 'O código não foi aceito.');
    await tester.enterText(find.byType(TextField), 'H5XPM95S4');
    await tester.tap(find.text('Liberar'));
    await tester.pump();
    expect(find.text('O código não foi aceito.'), findsOneWidget);
  });
}
