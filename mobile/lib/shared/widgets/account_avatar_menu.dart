import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../features/auth/providers/auth_provider.dart';

String accountInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return '?';
  }
  if (parts.length == 1) {
    final value = parts.first;
    return value.substring(0, value.length >= 2 ? 2 : 1).toUpperCase();
  }
  return ('${parts.first[0]}${parts.last[0]}').toUpperCase();
}

/// Avatar no canto superior com menu no estilo do site (avisos, conta, sair).
class AccountAvatarMenu extends ConsumerStatefulWidget {
  const AccountAvatarMenu({super.key});

  @override
  ConsumerState<AccountAvatarMenu> createState() => _AccountAvatarMenuState();
}

class _AccountAvatarMenuState extends ConsumerState<AccountAvatarMenu>
    with SingleTickerProviderStateMixin {
  final _layer = OverlayPortalController();
  final _link = LayerLink();
  late final AnimationController _anim;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
    _fade = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    _scale = Tween<double>(begin: 0.96, end: 1).animate(
      CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_layer.isShowing) {
      await _anim.reverse();
      _layer.hide();
      return;
    }
    _layer.show();
    await _anim.forward(from: 0);
  }

  Future<void> _closeThen(VoidCallback action) async {
    if (_layer.isShowing) {
      await _anim.reverse();
      _layer.hide();
    }
    action();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final name = user?.fullName ?? '';
    final mark = accountInitials(name);
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _layer,
        overlayChildBuilder: (context) {
          final menu = Stack(
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: _fade,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _closeThen(() {}),
                    child: ColoredBox(
                      color: BrandColors.ink.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
              CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomRight,
                followerAnchor: Alignment.topRight,
                offset: const Offset(4, 10),
                child: FadeTransition(
                  opacity: _fade,
                  child: ScaleTransition(
                    scale: _scale,
                    alignment: Alignment.topRight,
                    child: _AccountMenuCard(
                      name: name,
                      email: user?.email ?? '',
                      mark: mark,
                      onNotices: () => _closeThen(() => context.go('/notices')),
                      onAccount: () => _closeThen(() => context.go('/account')),
                      onLogoutAll: () => _closeThen(
                        () => ref.read(authProvider.notifier).logoutAll(),
                      ),
                      onLogout: () => _closeThen(
                        () => ref.read(authProvider.notifier).logout(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
          // O voltar do celular fecha o menu e não troca de tela.
          return BackButtonListener(
            onBackButtonPressed: () {
              _closeThen(() {});
              return Future.value(true);
            },
            // Avisa o Android que o app trata o voltar, inclusive no Início.
            child: PopScope(canPop: false, child: menu),
          );
        },
        child: Material(
          color: BrandColors.cta,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          child: InkWell(
            onTap: _toggle,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: Text(
                  mark,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: BrandColors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountMenuCard extends StatelessWidget {
  const _AccountMenuCard({
    required this.name,
    required this.email,
    required this.mark,
    required this.onNotices,
    required this.onAccount,
    required this.onLogoutAll,
    required this.onLogout,
  });

  final String name;
  final String email;
  final String mark;
  final VoidCallback onNotices;
  final VoidCallback onAccount;
  final VoidCallback onLogoutAll;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 270,
        decoration: BoxDecoration(
          color: BrandColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: BrandColors.stroke),
          boxShadow: [
            BoxShadow(
              color: BrandColors.ink.withValues(alpha: 0.10),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: BrandColors.ink.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: BrandColors.cta,
                      foregroundColor: BrandColors.white,
                      child: Text(
                        mark,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'Conta' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: BrandColors.heading,
                            ),
                          ),
                          if (email.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: BrandColors.quiet,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Divider(height: 1, color: BrandColors.stroke),
              ),
              const SizedBox(height: 4),
              _MenuTile(
                icon: LucideIcons.bell,
                label: 'Avisos',
                onTap: onNotices,
              ),
              _MenuTile(
                icon: LucideIcons.circleUser,
                label: 'Conta',
                onTap: onAccount,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Divider(height: 1, color: BrandColors.stroke),
              ),
              _MenuTile(
                icon: LucideIcons.logOut,
                label: 'Sair de todos os dispositivos',
                danger: true,
                onTap: onLogoutAll,
              ),
              _MenuTile(
                icon: LucideIcons.logOut,
                label: 'Sair',
                danger: true,
                onTap: onLogout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? BrandColors.danger : BrandColors.heading;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(icon, size: 17, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
