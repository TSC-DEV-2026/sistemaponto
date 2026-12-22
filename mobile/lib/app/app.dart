import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../features/app/data/punch_reminders.dart';
import '../features/auth/data/deep_links.dart';
import '../features/auth/providers/auth_provider.dart';
import '../shared/widgets/app_toast.dart';
import '../shared/widgets/global_loader.dart';
import 'router.dart';

class SistemapontoApp extends ConsumerStatefulWidget {
  const SistemapontoApp({super.key});

  @override
  ConsumerState<SistemapontoApp> createState() => _SistemapontoAppState();
}

class _SistemapontoAppState extends ConsumerState<SistemapontoApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DeepLinks.bind(ref.read(routerProvider));
    });
  }

  @override
  void dispose() {
    DeepLinks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (previous, next) {
      if (previous?.isAuthenticated == true && !next.isAuthenticated) {
        PunchReminders.instance.clear();
      }
    });
    ref.listen(routerProvider, (previous, next) {
      DeepLinks.bind(next);
    });
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'SistemaPonto',
      scaffoldMessengerKey: toastMessengerKey,
      theme: appTheme(),
      // Calendário e relógio em português, com 24 horas.
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
      builder: (context, child) =>
          GlobalLoader(child: child ?? const SizedBox.shrink()),
    );
  }
}
