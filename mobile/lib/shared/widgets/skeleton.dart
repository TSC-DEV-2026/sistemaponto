import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Brilho que passa pelas barras enquanto o conteúdo carrega.
class SkeletonShimmer extends StatefulWidget {
  const SkeletonShimmer({required this.child, super.key});

  final Widget child;

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim
        ..stop()
        ..value = 0;
    } else if (!_anim.isAnimating) {
      _anim.repeat();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _anim,
          child: widget.child,
          builder: (context, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) => LinearGradient(
              begin: const Alignment(-1, -0.2),
              end: const Alignment(1, 0.2),
              colors: const [
                BrandColors.card,
                BrandColors.paper,
                BrandColors.card,
              ],
              stops: const [0.3, 0.5, 0.7],
              transform: _Slide(_anim.value),
            ).createShader(bounds),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.progress);

  final double progress;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (progress * 2 - 1), 0, 0);
}

/// Barra no lugar de um texto. [factor] é a fração da largura disponível.
class SkeletonBar extends StatelessWidget {
  const SkeletonBar({
    this.width,
    this.factor,
    this.height = 12,
    this.radius = 6,
    super.key,
  });

  final double? width;
  final double? factor;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: BrandColors.card,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    final share = factor;
    return share == null
        ? bar
        : FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share,
            child: bar,
          );
  }
}

/// Cartão branco com o brilho só no conteúdo.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandColors.card),
      ),
      child: SkeletonShimmer(child: child),
    );
  }
}
