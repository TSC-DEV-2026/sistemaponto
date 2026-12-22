import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/release_code.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/brand_backdrop.dart';
import '../../../../shared/widgets/brand_mark.dart';
import '../../../../shared/widgets/punch_toast.dart';
import '../../providers/device_provider.dart';
import '../widgets/device_id_tile.dart';
import '../widgets/release_code_field.dart';

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({required this.adding, super.key});

  final bool adding;

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _code = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    final problem = releaseCodeProblem(_code.text);
    if (problem != null) {
      showPunchToast(context, message: problem, ok: false);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      await ref.read(deviceProvider.notifier).enroll(cleanReleaseCode(_code.text));
      if (!mounted) {
        return;
      }
      showPunchToast(context, message: widget.adding ? 'Organização adicionada.' : 'Aparelho liberado.', ok: true);
      if (widget.adding) {
        context.go('/');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showPunchToast(context, message: error.message, ok: false);
      }
    } finally {
      loader.state = false;
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = ref.watch(deviceProvider);
    final content = SafeArea(
      top: !widget.adding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight > 40 ? constraints.maxHeight - 40 : 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: _SetupCard(
                    adding: widget.adding,
                    companies: device.grants.length,
                    publicId: device.publicId,
                    code: _code,
                    busy: _busy,
                    onSubmit: device.ready ? _submit : null,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (widget.adding) {
      return content;
    }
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
            content,
          ],
        ),
      ),
    );
  }
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({
    required this.adding,
    required this.companies,
    required this.publicId,
    required this.code,
    required this.busy,
    required this.onSubmit,
  });

  final bool adding;
  final int companies;
  final String publicId;
  final TextEditingController code;
  final bool busy;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final linked = companies == 1 ? 'Já há 1 organização' : 'Já há $companies organizações';
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: BrandColors.focus.withValues(alpha: 0.45), width: 1.4),
        boxShadow: [
          BoxShadow(color: BrandColors.ink.withValues(alpha: 0.08), blurRadius: 40, offset: const Offset(0, 18)),
          BoxShadow(color: BrandColors.focus.withValues(alpha: 0.14), blurRadius: 28),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!adding) ...[const BrandMark(), const SizedBox(height: 26)],
          Text(
            adding ? 'Adicionar organização' : 'Liberar este aparelho',
            textAlign: TextAlign.center,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            adding
                ? '$linked neste aparelho. Gere o código no site da outra, em Aparelhos.'
                : 'Gere o código no site, em Aparelhos. Ele vale 10 minutos e uma vez só.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: BrandColors.quiet, height: 1.4),
          ),
          const SizedBox(height: 24),
          ReleaseCodeField(controller: code, enabled: !busy, onSubmitted: () => onSubmit?.call()),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : onSubmit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              disabledBackgroundColor: BrandColors.cta.withValues(alpha: 0.7),
              disabledForegroundColor: BrandColors.white,
            ),
            child: busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: BrandColors.white),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(adding ? 'Adicionar' : 'Liberar'),
                      const SizedBox(width: 8),
                      const Icon(LucideIcons.arrowRight, size: 18),
                    ],
                  ),
          ),
          if (publicId.isNotEmpty) ...[const SizedBox(height: 20), DeviceIdTile(publicId: publicId)],
        ],
      ),
    );
  }
}
