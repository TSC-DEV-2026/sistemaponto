import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/account_avatar_menu.dart';
import '../../../../shared/widgets/action_row.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/dock_nav_bar.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../providers/screen_trail_provider.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  Future<void> _switchTenant(WidgetRef ref, int tenantId) async {
    final loader = ref.read(loaderProvider.notifier);
    final auth = ref.read(authProvider.notifier);
    loader.state = true;
    try {
      final issued = await ref.read(authServiceProvider).switchTenant(tenantId);
      await auth.adopt(issued);
      toastSuccess('Organização trocada.');
    } on ApiException catch (error) {
      toastError(error.message);
    } finally {
      loader.state = false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final active = user?.activeTenant;
    final tenants = user?.tenants ?? const [];
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          DockNavBar.contentBottomInset(context),
        ),
        children: [
          ScreenHeader('Minha conta', onBack: () => goBack(context, ref)),
          const SizedBox(height: 8),
          _ProfileCard(
            name: user?.fullName ?? 'Não informado',
            email: user?.email ?? 'Não informado',
            confirmed: user?.emailVerified == true,
          ),
          const SizedBox(height: 28),
          SectionLabel(tenants.length > 1 ? 'Organizações' : 'Organização'),
          const SizedBox(height: 12),
          ActionGroup(
            children: [
              if (tenants.length > 1)
                for (final tenant in tenants)
                  ActionRow(
                    icon: LucideIcons.building2,
                    label: tenant.name,
                    detail: tenant.id == active?.id
                        ? 'Em uso agora'
                        : 'Toque para trocar',
                    trailing: tenant.id == active?.id
                        ? LucideIcons.circleCheck
                        : LucideIcons.chevronRight,
                    onTap: tenant.id == active?.id
                        ? null
                        : () => _switchTenant(ref, tenant.id),
                  )
              else
                ActionRow(
                  icon: LucideIcons.building2,
                  label: active?.name ?? 'Não informado',
                ),
            ],
          ),
          const SizedBox(height: 28),
          const SectionLabel('Preferências'),
          const SizedBox(height: 12),
          ActionGroup(
            children: [
              ActionRow(
                icon: LucideIcons.bellRing,
                label: 'Avisos que recebo',
                detail: 'Escolha quais avisos e por onde',
                trailing: LucideIcons.chevronRight,
                onTap: () => context.go('/account/notices'),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const SectionLabel('Segurança'),
          const SizedBox(height: 12),
          ActionGroup(
            children: [
              ActionRow(
                icon: LucideIcons.keyRound,
                label: 'Trocar senha',
                detail: 'Crie uma nova senha de acesso',
                trailing: LucideIcons.chevronRight,
                onTap: () => context.go('/change-password'),
              ),
              ActionRow(
                icon: LucideIcons.monitorSmartphone,
                label: 'Sair de todos os dispositivos',
                detail: 'Encerra o acesso em todos eles',
                trailing: LucideIcons.chevronRight,
                onTap: () => ref.read(authProvider.notifier).logoutAll(),
              ),
            ],
          ),
          const SizedBox(height: 28),
          LogoutButton(
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }
}

/// Cartão azul com quem está usando o app.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.email,
    required this.confirmed,
  });

  final String name;
  final String email;
  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandColors.cta, BrandColors.markPanel],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: BrandColors.markPanel.withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: BrandColors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: BrandColors.wordmarkOnDark,
                width: 3,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            ),
            child: ExcludeSemantics(
              child: Text(
                accountInitials(name),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: BrandColors.cta,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: BrandColors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            email,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.35,
              color: BrandColors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 16),
          _EmailStatus(confirmed),
        ],
      ),
    );
  }
}

class _EmailStatus extends StatelessWidget {
  const _EmailStatus(this.confirmed);

  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    final color = confirmed ? BrandColors.white : BrandColors.onWarn;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: confirmed
            ? BrandColors.white.withValues(alpha: 0.16)
            : BrandColors.warn,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            confirmed ? LucideIcons.badgeCheck : LucideIcons.circleAlert,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              confirmed ? 'E-mail confirmado' : 'E-mail não confirmado',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
