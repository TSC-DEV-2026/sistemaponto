import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/brand_backdrop.dart';

/// Casca visual das telas públicas (login, esqueci senha, reset).
class AuthPublicShell extends StatefulWidget {
  const AuthPublicShell({
    required this.child,
    this.shake = false,
    this.onShakeEnd,
    super.key,
  });

  final Widget child;
  final bool shake;
  final VoidCallback? onShakeEnd;

  @override
  State<AuthPublicShell> createState() => _AuthPublicShellState();
}

class _AuthPublicShellState extends State<AuthPublicShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardIn = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.12, 0.9, curve: Curves.easeOutCubic),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: BrandColors.paper,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: BrandColors.paper,
        resizeToAvoidBottomInset: true,
        body: Stack(
          fit: StackFit.expand,
          children: [
            MediaQuery.removeViewInsets(
              removeBottom: true,
              context: context,
              child: const RepaintBoundary(child: BrandBackdrop()),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 56,
                      ),
                      child: Align(
                        alignment: Alignment.center,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: FadeTransition(
                            opacity: cardIn,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.05),
                                end: Offset.zero,
                              ).animate(cardIn),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                  begin: 0,
                                  end: widget.shake ? 1 : 0,
                                ),
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                onEnd: () {
                                  if (widget.shake) {
                                    widget.onShakeEnd?.call();
                                  }
                                },
                                builder: (context, t, staged) {
                                  final dx =
                                      math.sin(t * math.pi * 4) * 7 * (1 - t);
                                  return Transform.translate(
                                    offset: Offset(dx, 0),
                                    child: staged,
                                  );
                                },
                                child: _AuthCard(child: widget.child),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -36,
          right: -36,
          top: -36,
          bottom: -36,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    BrandColors.focus.withValues(alpha: 0.16),
                    BrandColors.cta.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: BrandColors.ink.withValues(alpha: 0.08),
                blurRadius: 40,
                offset: const Offset(0, 18),
              ),
              BoxShadow(
                color: BrandColors.focus.withValues(alpha: 0.14),
                blurRadius: 28,
              ),
              BoxShadow(
                color: BrandColors.cta.withValues(alpha: 0.08),
                blurRadius: 32,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: BrandColors.white.withValues(alpha: 0.96),
              border: Border.all(
                color: BrandColors.focus.withValues(alpha: 0.45),
                width: 1.4,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [BrandColors.cta, BrandColors.markPanel],
            ),
            boxShadow: [
              BoxShadow(
                color: BrandColors.cta.withValues(alpha: 0.28),
                blurRadius: 14,
              ),
            ],
          ),
          child: const Icon(
            LucideIcons.clock3,
            color: BrandColors.white,
            size: 22,
          ),
        ),
        const SizedBox(width: 10),
        Text.rich(
          TextSpan(
            text: 'Sistema',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: BrandColors.heading,
            ),
            children: const [
              TextSpan(
                text: 'Ponto',
                style: TextStyle(color: BrandColors.wordmark),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: BrandColors.heading,
      ),
    );
  }
}

class AuthGlowField extends StatefulWidget {
  const AuthGlowField({required this.child, super.key});

  final Widget child;

  @override
  State<AuthGlowField> createState() => _AuthGlowFieldState();
}

class _AuthGlowFieldState extends State<AuthGlowField> {
  var _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (value) => setState(() => _focused = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: _focused ? BrandColors.tint : BrandColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _focused
                ? BrandColors.focus
                : BrandColors.cta.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: BrandColors.focus.withValues(alpha: _focused ? 0.22 : 0.10),
              blurRadius: _focused ? 18 : 10,
            ),
            BoxShadow(
              color: BrandColors.ink.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

InputDecoration authInputDecoration({
  required String hintText,
  IconData? prefixIcon,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    filled: true,
    fillColor: Colors.transparent,
    hintText: hintText,
    hintStyle: const TextStyle(
      color: BrandColors.placeholder,
      fontSize: 14,
    ),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 18, color: BrandColors.quiet),
    suffixIcon: suffixIcon,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    contentPadding: const EdgeInsets.symmetric(vertical: 14),
  );
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    required this.label,
    required this.busy,
    required this.onPressed,
    this.icon = LucideIcons.arrowRight,
    super.key,
  });

  final String label;
  final bool busy;
  final Future<void> Function() onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: busy ? 'Carregando' : label,
      child: Material(
        color: BrandColors.cta,
        borderRadius: BorderRadius.circular(10),
        elevation: 0,
        shadowColor: Colors.transparent,
        child: InkWell(
          onTap: busy ? null : () => onPressed(),
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: BrandColors.cta,
              boxShadow: [
                BoxShadow(
                  color: BrandColors.cta.withValues(alpha: 0.26),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: BrandColors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            color: BrandColors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(icon, size: 18, color: BrandColors.white),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthTextAction extends StatelessWidget {
  const AuthTextAction({
    required this.label,
    required this.onPressed,
    this.align = Alignment.center,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final Alignment align;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: align,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: BrandColors.cta,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
