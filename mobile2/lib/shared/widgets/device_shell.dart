import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import 'brand_backdrop.dart';
import 'brand_mark.dart';
import 'device_nav_bar.dart';

class DeviceShell extends StatelessWidget {
  const DeviceShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onOrganization = GoRouterState.of(context).uri.path.startsWith('/organization');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: BrandColors.paper,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const RepaintBoundary(child: BrandBackdrop()),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SafeArea(
                  bottom: false,
                  child: Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, 8), child: Center(child: BrandMark())),
                ),
                Expanded(child: child),
              ],
            ),
          ],
        ),
        bottomNavigationBar: DeviceNavBar(
          items: [
            DeviceNavItem(
              icon: LucideIcons.house,
              label: 'Início',
              selected: !onOrganization,
              onTap: () => context.go('/'),
            ),
            DeviceNavItem(
              icon: LucideIcons.building2,
              label: 'Organização',
              selected: onOrganization,
              onTap: () => context.go('/organization'),
            ),
          ],
        ),
      ),
    );
  }
}
