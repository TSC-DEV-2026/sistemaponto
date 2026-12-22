import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../features/app/data/clock_method.dart';
import '../../features/app/data/punch_launcher.dart';
import '../../features/app/providers/employee_provider.dart';
import '../../features/app/providers/home_section_provider.dart';
import '../../features/app/providers/screen_trail_provider.dart';
import 'brand_mark.dart';
import 'dock_nav_bar.dart';

class EmployeeShell extends ConsumerWidget {
  const EmployeeShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = GoRouterState.of(context).uri.path;
    final section = ref.watch(homeSectionProvider);
    final employee = ref.watch(employeeSnapshotProvider).valueOrNull;
    final method = '${employee?['clock_method'] ?? 'simple'}';
    final onHome = path == '/';
    final onRequests = path.startsWith('/requests');
    final hideDock = path.startsWith('/notices') ||
        path.startsWith('/account') ||
        path.startsWith('/change-password');

    // Nova solicitação abre por cima da lista e já volta sozinha.
    final trail = ref.watch(screenTrailProvider)
      ..visit(onRequests ? '/requests' : path, section);

    final shell = AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: BrandColors.panel,
        systemNavigationBarDividerColor: BrandColors.panel,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: BrandColors.paper,
        extendBody: true,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BrandMarkBanner(showAccount: true),
            Expanded(
              child: child,
            ),
          ],
        ),
        bottomNavigationBar: hideDock
            ? null
            : Material(
                type: MaterialType.transparency,
                elevation: 0,
                shadowColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                clipBehavior: Clip.none,
                child: DockNavBar(
                  leftItems: [
                    DockNavItem(
                      icon: LucideIcons.house,
                      label: 'Início',
                      selected: onHome && section == HomeSection.inicio,
                      onTap: () {
                        ref.read(homeSectionProvider.notifier).state =
                            HomeSection.inicio;
                        context.go('/');
                      },
                    ),
                    DockNavItem(
                      icon: LucideIcons.calendarDays,
                      label: 'Apuração',
                      selected: onHome && section == HomeSection.apuracao,
                      onTap: () {
                        ref.read(homeSectionProvider.notifier).state =
                            HomeSection.apuracao;
                        context.go('/');
                      },
                    ),
                  ],
                  rightItems: [
                    DockNavItem(
                      icon: LucideIcons.clock3,
                      label: 'Marcações',
                      selected: onHome && section == HomeSection.marcacoes,
                      onTap: () {
                        ref.read(homeSectionProvider.notifier).state =
                            HomeSection.marcacoes;
                        context.go('/');
                      },
                    ),
                    DockNavItem(
                      icon: LucideIcons.inbox,
                      label: 'Solicitações',
                      selected: onRequests,
                      onTap: () => context.go('/requests'),
                    ),
                  ],
                  fabIcon: clockMethodIcon(method),
                  fabLabel: clockMethodFabLabel(method),
                  onFabPressed: () => PunchLauncher(ref).launch(context),
                ),
              ),
      ),
    );
    return PopScope(
      canPop: !trail.canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          goBack(context, ref);
        }
      },
      child: shell,
    );
  }
}
