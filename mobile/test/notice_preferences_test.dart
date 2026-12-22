import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/errors/api_exception.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/data/network/dio_client.dart';
import 'package:sistemaponto/features/app/presentation/screens/notice_preferences_screen.dart';
import 'package:sistemaponto/features/app/presentation/screens/notices_screen.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';
import 'package:sistemaponto/shared/widgets/app_toast.dart';

class _Client implements ApiClient {
  final sent = <Map<String, dynamic>>[];
  final answers = <Completer<Map<String, dynamic>>>[];
  var gets = 0;

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    gets++;
    return {
      'items': [
        if (path.endsWith('notice-preferences'))
          {
            'id': 1,
            'kind': 'request_approved',
            'enabled': true,
            'channel': 'both',
          }
        else
          {
            'id': 7,
            'body': 'Sua solicitação foi aprovada.',
            'created_at': '2026-12-21T13:16:00Z',
            'read_at': null,
          },
      ],
      'total': 0,
    };
  }

  Future<Map<String, dynamic>> _write(Map<String, dynamic> body) {
    sent.add(body);
    answers.add(Completer());
    return answers.last.future;
  }

  @override
  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) =>
      _write(body);

  @override
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool withDpop = false,
  }) => _write(body);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<_Client> open(
    WidgetTester tester, [
    Widget screen = const NoticePreferencesScreen(),
  ]) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = _Client();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(client)],
        child: MaterialApp(
          scaffoldMessengerKey: toastMessengerKey,
          theme: appTheme(),
          home: Scaffold(body: screen),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return client;
  }

  bool on(WidgetTester tester) =>
      tester.widget<Switch>(find.byType(Switch).first).value;

  Future<void> toggle(WidgetTester tester) async {
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('muda no toque, antes da resposta, e não busca tudo de novo', (
    tester,
  ) async {
    final client = await open(tester);
    final gets = client.gets;
    expect(on(tester), isTrue);
    await toggle(tester);
    expect(on(tester), isFalse);
    expect(client.sent, hasLength(1));
    await settle(tester);
    expect(find.text('Aviso desligado.'), findsOneWidget);

    client.answers.single.complete({});
    await settle(tester);
    expect(on(tester), isFalse);
    expect(client.gets, gets);
  });

  testWidgets('se não gravar, volta como estava e mostra o erro', (
    tester,
  ) async {
    final client = await open(tester);
    await toggle(tester);
    client.answers.single.completeError(const ApiException('Sem conexão.'));
    await settle(tester);
    expect(on(tester), isTrue);
    expect(find.text('Sem conexão.'), findsOneWidget);
    expect(find.text('Aviso desligado.'), findsNothing);
  });

  testWidgets('marcar como lido muda e avisa na hora, e volta se falhar', (
    tester,
  ) async {
    final client = await open(tester, const NoticesScreen());
    await tester.tap(find.text('Marcar como lido'));
    await settle(tester);
    expect(find.text('Marcar como lido'), findsNothing);
    expect(find.text('Aviso marcado como lido.'), findsOneWidget);

    client.answers.single.completeError(const ApiException('Sem conexão.'));
    await settle(tester);
    expect(find.text('Marcar como lido'), findsOneWidget);
    expect(find.text('Sem conexão.'), findsOneWidget);
    expect(find.text('Aviso marcado como lido.'), findsNothing);
  });

  testWidgets('toques seguidos vão um por vez e fica a última escolha', (
    tester,
  ) async {
    final client = await open(tester);
    await toggle(tester);
    await toggle(tester);
    await toggle(tester);
    await toggle(tester);
    expect(on(tester), isTrue);
    expect(client.sent, hasLength(1));

    client.answers.first.complete({});
    await tester.pump();
    expect(client.sent.map((body) => body['enabled']), [false, true]);
    client.answers.last.complete({});
    await settle(tester);
    expect(on(tester), isTrue);
    expect(client.sent, hasLength(2));
  });

  testWidgets('trocar por onde recebe também muda na hora', (tester) async {
    final client = await open(tester);
    await tester.tap(find.text('Sistema e e-mail').first);
    await settle(tester);
    await tester.tap(find.text('Só por e-mail').last);
    await settle(tester);
    expect(find.text('Só por e-mail'), findsOneWidget);
    expect(client.sent.single['channel'], 'email');
    expect(find.text('Preferência salva.'), findsOneWidget);
    client.answers.single.complete({});
    await settle(tester);
  });
}
