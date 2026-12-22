import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/features/app/presentation/widgets/camera_overlay.dart';
import 'package:sistemaponto/features/app/presentation/widgets/qr_punch_review.dart';

final _photo = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
);

void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(407, 904);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('ponto por QR pede a selfie antes de registrar', (tester) async {
    phone(tester);
    var selfies = 0;
    var sends = 0;
    Widget review({ImageProvider? selfie}) => MaterialApp(
      theme: appTheme(),
      home: QrPunchReview(
        onBack: () {},
        onSelfie: () async => selfies++,
        onSend: () async => sends++,
        selfie: selfie,
      ),
    );

    await tester.pumpWidget(review());
    expect(find.text('Registrar ponto'), findsNothing);
    await tester.tap(find.text('Tirar selfie'));
    await tester.pump();
    expect(selfies, 1);

    await tester.pumpWidget(review(selfie: _photo));
    await tester.pump();
    expect(find.bySemanticsLabel('Sua selfie'), findsOneWidget);
    await tester.ensureVisible(find.text('Registrar ponto'));
    await tester.tap(find.text('Registrar ponto'));
    await tester.pump();
    expect(sends, 1);
  });

  testWidgets('durante o envio não dá para sair nem trocar a selfie', (
    tester,
  ) async {
    phone(tester);
    var backs = 0;
    var selfies = 0;
    await tester.pumpWidget(
      MaterialApp(theme: appTheme(), home: const Text('antes')),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => QrPunchReview(
            onBack: () => backs++,
            onSelfie: () async => selfies++,
            onSend: () async {},
            selfie: _photo,
            sending: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Voltar'));
    await tester.tap(find.text('Tirar outra selfie'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(backs, 0);
    expect(selfies, 0);
    expect(find.byType(QrPunchReview), findsOneWidget);
  });

  testWidgets('câmera mostra a orientação e o botão bloqueado não dispara', (
    tester,
  ) async {
    phone(tester);
    var shots = 0;
    var backs = 0;
    Widget camera(VoidCallback? take) => MaterialApp(
      theme: appTheme(),
      home: Scaffold(
        body: CameraOverlay(
          onBack: () => backs++,
          hint: 'Encaixe o rosto no contorno',
          bottom: ShutterButton(label: 'Tirar selfie', onPressed: take),
        ),
      ),
    );
    await tester.pumpWidget(camera(null));
    expect(find.text('Encaixe o rosto no contorno'), findsOneWidget);
    await tester.tap(find.byType(ShutterButton));
    expect(shots, 0);

    await tester.pumpWidget(camera(() => shots++));
    await tester.tap(find.byType(ShutterButton));
    await tester.tap(find.byTooltip('Voltar'));
    expect(shots, 1);
    expect(backs, 1);
  });
}
