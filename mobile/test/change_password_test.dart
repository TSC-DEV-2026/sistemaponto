import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sistemaponto/core/theme/app_theme.dart';
import 'package:sistemaponto/features/app/presentation/screens/change_password_screen.dart';
import 'package:sistemaponto/features/auth/data/auth_service.dart';
import 'package:sistemaponto/features/auth/providers/auth_provider.dart';
import 'package:sistemaponto/shared/widgets/app_toast.dart';

class _Service implements AuthService {
  final calls = <List<dynamic>>[];

  @override
  Future<void> changePassword(String current, String next) async =>
      calls.add([current, next]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('marca as regras, recusa o que falta e salva', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _Service();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          scaffoldMessengerKey: toastMessengerKey,
          theme: appTheme(),
          home: const Scaffold(body: ChangePasswordScreen()),
        ),
      ),
    );

    Future<void> save(String expected) async {
      await tester.tap(find.text('Salvar senha'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(expected), findsOneWidget);
    }

    final fields = find.byType(TextField);
    await save('Digite a senha atual.');
    await tester.enterText(fields.at(0), 'antiga');
    await tester.enterText(fields.at(1), 'curta');
    await save('A nova senha deve ter de 8 a 72 caracteres.');
    expect(find.byIcon(LucideIcons.circleCheck), findsNothing);

    await tester.enterText(fields.at(1), 'senha-nova');
    await tester.pump();
    expect(find.byIcon(LucideIcons.circleCheck), findsOneWidget);
    await save('A confirmação não confere.');
    expect(service.calls, isEmpty);

    await tester.enterText(fields.at(2), 'senha-nova');
    await tester.pump();
    expect(find.byIcon(LucideIcons.circleCheck), findsNWidgets(2));
    await save('Senha alterada.');
    expect(service.calls, [
      ['antiga', 'senha-nova'],
    ]);
    expect(find.byIcon(LucideIcons.circleCheck), findsNothing);
  });
}
