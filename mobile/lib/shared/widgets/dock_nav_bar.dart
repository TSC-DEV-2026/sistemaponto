import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

class DockNavItem {
  const DockNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
}

/// Dock flutuante com FAB encaixada: cápsula + berço
/// ([CircularNotchedRectangle] alinhado ao centro real da câmera).
class DockNavBar extends StatelessWidget {
  const DockNavBar({
    super.key,
    required this.leftItems,
    required this.rightItems,
    required this.fabIcon,
    required this.fabLabel,
    required this.onFabPressed,
    this.fabEnabled = true,
  });

  final List<DockNavItem> leftItems;
  final List<DockNavItem> rightItems;
  final IconData fabIcon;
  final String fabLabel;
  final VoidCallback? onFabPressed;
  final bool fabEnabled;

  static const double barHeight = 64;
  static const double fabSize = 56;
  /// Posição da câmera (maior = mais baixa / mais dentro da cápsula).
  static const double fabLift = 45;
  /// Folga (gutter) entre a bolinha e o branco do berço.
  static const double notchMargin = 8;
  /// Cantos do card branco (não mexe no berço da câmera).
  static const double corner = 16;
  /// Folga igual nas duas laterais da tela.
  static const double sideInset = 12;
  static const double floatGap = 0;
  static const double fabGap = 84;

  /// Folga inferior do conteúdo com `extendBody` (cápsula + respiro).
  static double contentBottomInset(BuildContext context) {
    final systemBottom = MediaQuery.paddingOf(context).bottom;
    return barHeight + (systemBottom > 0 ? systemBottom : 8) + 12;
  }

  /// Centro da FAB no sistema do painter (y=0 no topo da cápsula, para baixo).
  static double get fabCenterFromBarTop => fabLift - (fabSize / 2);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final systemBottom = media.padding.bottom;
    // Anula padding horizontal do sistema para a folga esquerda/direita ficar igual.
    final contentMedia = media.copyWith(
      padding: media.padding.copyWith(left: 0, right: 0),
    );

    final bottomGap = systemBottom > 0 ? systemBottom : 8.0;
    // Altura “oficial” só da cápsula + safe area. A FAB vaza para cima
    // (clip none) sem faixa cinza cobrindo a lista.
    final layoutHeight = barHeight + bottomGap + floatGap;

    return MediaQuery(
      data: contentMedia,
      child: SizedBox(
        height: layoutHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: bottomGap,
              child: const ColoredBox(color: BrandColors.panel),
            ),
            Positioned(
              left: sideInset,
              right: sideInset,
              bottom: bottomGap + floatGap,
              height: barHeight,
              child: const RepaintBoundary(
                child: CustomPaint(painter: _DockPainter()),
              ),
            ),
            Positioned(
              left: sideInset,
              right: sideInset,
              bottom: bottomGap + floatGap,
              height: barHeight,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        for (final item in leftItems)
                          Expanded(child: _DockTab(item: item)),
                      ],
                    ),
                  ),
                  const SizedBox(width: fabGap),
                  Expanded(
                    child: Row(
                      children: [
                        for (final item in rightItems)
                          Expanded(child: _DockTab(item: item)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: sideInset,
              right: sideInset,
              bottom: bottomGap + floatGap + barHeight - fabLift,
              height: fabSize,
              child: Center(
                child: _DockFab(
                  icon: fabIcon,
                  label: fabLabel,
                  enabled: fabEnabled,
                  onPressed: onFabPressed,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockTab extends StatelessWidget {
  const _DockTab({required this.item});

  final DockNavItem item;

  @override
  Widget build(BuildContext context) {
    final color = item.selected ? BrandColors.cta : BrandColors.quiet;
    return Semantics(
      button: true,
      selected: item.selected,
      label: item.label,
      child: InkWell(
        onTap: item.onTap,
        customBorder: const CircleBorder(),
        child: SizedBox.expand(
          // Mais folga embaixo que em cima → sobe o bloco e equilibra o visual.
          child: Column(
            children: [
              const Spacer(flex: 2),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.selected
                      ? BrandColors.cta.withValues(alpha: 0.12)
                      : Colors.transparent,
                ),
                child: AnimatedScale(
                  scale: item.selected ? 1.05 : 1,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: Icon(item.icon, size: 20, color: color),
                ),
              ),
              const SizedBox(height: 2),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                style: TextStyle(
                  fontSize: 10,
                  height: 1,
                  fontWeight: item.selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              const Spacer(flex: 3),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockFab extends StatelessWidget {
  const _DockFab({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final canTap = enabled && onPressed != null;
    return Semantics(
      button: true,
      enabled: canTap,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: canTap
              ? [
                  BoxShadow(
                    color: BrandColors.white.withValues(alpha: 0.70),
                    blurRadius: 18,
                    spreadRadius: 3,
                  ),
                  BoxShadow(
                    color: const Color(0xFFB8D4E0).withValues(alpha: 0.85),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: canTap ? BrandColors.cta : BrandColors.line,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          shadowColor: Colors.transparent,
          child: InkWell(
            onTap: canTap ? onPressed : null,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: DockNavBar.fabSize,
              height: DockNavBar.fabSize,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: Icon(
                  icon,
                  key: ValueKey(icon.codePoint),
                  color: BrandColors.white,
                  size: 30,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockPainter extends CustomPainter {
  const _DockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = _dockPath(size);
    // Só impede a sombra de vazar no vão da câmera (sem cortar a onda).
    final guestHole = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width / 2, DockNavBar.fabCenterFromBarTop),
          radius: (DockNavBar.fabSize / 2) + DockNavBar.notchMargin + 2,
        ),
      );

    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(const Rect.fromLTRB(-48, -48, 4000, 4000)),
        guestHole,
      ),
    );
    canvas.drawPath(
      path.shift(const Offset(0, 5)),
      Paint()
        ..color = BrandColors.ink.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14)
        ..isAntiAlias = true,
    );
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..color = BrandColors.white
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    // Borda completa, inclusive na onda do berço.
    canvas.drawPath(
      path,
      Paint()
        ..color = BrandColors.stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cápsula + berço alinhado ao centro real da câmera.
Path _dockPath(Size size) {
  final host = Offset.zero & size;
  final guest = Rect.fromCircle(
    center: Offset(size.width / 2, DockNavBar.fabCenterFromBarTop),
    radius: (DockNavBar.fabSize / 2) + DockNavBar.notchMargin,
  );

  final notched = const CircularNotchedRectangle().getOuterPath(host, guest);
  final rounded = Path()
    ..addRRect(
      RRect.fromRectAndRadius(host, const Radius.circular(DockNavBar.corner)),
    );

  return Path.combine(PathOperation.intersect, notched, rounded);
}
