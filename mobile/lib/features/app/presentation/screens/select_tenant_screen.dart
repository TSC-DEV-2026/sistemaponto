import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/action_row.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/brand_mark.dart';
import '../../../../shared/widgets/notice_card.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../auth/providers/auth_provider.dart';

class SelectTenantScreen extends ConsumerWidget {
  const SelectTenantScreen({super.key});

  Future<void> _enter(WidgetRef ref, int tenantId) async {
    final loader = ref.read(loaderProvider.notifier);
    final auth = ref.read(authProvider.notifier);
    loader.state = true;
    try {
      final issued = await ref.read(authServiceProvider).switchTenant(tenantId);
      await auth.adopt(issued);
      toastSuccess('Organização escolhida.');
    } on ApiException catch (error) {
      toastError(error.message);
    } finally {
      loader.state = false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tenants = ref.watch(authProvider).user?.tenants ?? const [];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const BrandMarkBanner(),
            Expanded(
              child: SafeArea(
                top: false,
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const ScreenTitle('Escolher organização'),
                    if (tenants.isEmpty) ...[
                      const SizedBox(height: 20),
                      const Center(
                        child: NoticeCard(
                          icon: LucideIcons.building2,
                          title: 'Nenhuma organização',
                          message:
                              'Seu acesso ainda não está ligado a uma organização.',
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Dá para trocar depois em Minha conta.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: BrandColors.quiet,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ActionGroup(
                        children: [
                          for (final tenant in tenants)
                            ActionRow(
                              icon: LucideIcons.building2,
                              label: tenant.name,
                              detail: 'Toque para entrar',
                              trailing: LucideIcons.chevronRight,
                              onTap: () => _enter(ref, tenant.id),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 28),
                    LogoutButton(
                      onPressed: () => ref.read(authProvider.notifier).logout(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
