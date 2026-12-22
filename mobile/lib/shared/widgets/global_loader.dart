import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../providers/loader_provider.dart';

class GlobalLoader extends ConsumerWidget {
  const GlobalLoader({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(loaderProvider);
    final message = ref.watch(loaderMessageProvider);
    return Stack(
      children: [
        child,
        if (message != null)
          Positioned.fill(child: _BlockingMessage(message))
        else if (loading)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(minHeight: 3),
          ),
      ],
    );
  }
}

/// Cobre a tela durante uma espera que a pessoa não pode perder de vista.
class _BlockingMessage extends StatelessWidget {
  const _BlockingMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BrandColors.ink.withValues(alpha: 0.55),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(32),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: BrandColors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: BrandColors.cta),
                const SizedBox(height: 20),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.heading,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Não feche o app. Pode levar alguns segundos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: BrandColors.quiet,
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
