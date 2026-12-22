import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/busy_button.dart';
import '../../../../shared/widgets/dock_nav_bar.dart';
import '../../../../shared/widgets/secret_field.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../providers/screen_trail_provider.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  /// Mesmo limite do autenticador.
  bool get _sized => _next.text.length >= 8 && _next.text.length <= 72;
  bool get _matches => _next.text.isNotEmpty && _next.text == _confirm.text;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_current.text.isEmpty) {
      toastError('Digite a senha atual.');
      return;
    }
    if (!_sized) {
      toastError('A nova senha deve ter de 8 a 72 caracteres.');
      return;
    }
    if (!_matches) {
      toastError('A confirmação não confere.');
      return;
    }
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      await ref
          .read(authServiceProvider)
          .changePassword(_current.text, _next.text);
      toastSuccess('Senha alterada.');
      if (mounted) {
        FocusScope.of(context).unfocus();
        _current.clear();
        _next.clear();
        _confirm.clear();
      }
    } on ApiException catch (error) {
      toastError(error.message);
    } finally {
      loader.state = false;
    }
  }

  @override
  Widget build(BuildContext context) {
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
          ScreenHeader('Trocar senha', onBack: () => goBack(context, ref)),
          const SizedBox(height: 8),
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            child: SecretField(
              controller: _current,
              label: 'Senha atual',
              hint: 'Digite a senha atual',
            ),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SecretField(
                  controller: _next,
                  label: 'Nova senha',
                  hint: 'Digite a nova senha',
                ),
                const SizedBox(height: 18),
                SecretField(
                  controller: _confirm,
                  label: 'Confirmação',
                  hint: 'Repita a nova senha',
                  action: TextInputAction.done,
                ),
                const SizedBox(height: 18),
                ListenableBuilder(
                  listenable: Listenable.merge([_next, _confirm]),
                  builder: (context, _) => Column(
                    children: [
                      _Rule('De 8 a 72 caracteres', met: _sized),
                      const SizedBox(height: 8),
                      _Rule('As duas senhas são iguais', met: _matches),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          BusyButton(
            onPressed: _submit,
            icon: LucideIcons.check,
            label: 'Salvar senha',
          ),
        ],
      ),
    );
  }
}

/// Regra da senha, marcada enquanto a pessoa digita.
class _Rule extends StatelessWidget {
  const _Rule(this.text, {required this.met});

  final String text;
  final bool met;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$text: ${met ? 'atendida' : 'pendente'}',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(
            met ? LucideIcons.circleCheck : LucideIcons.circle,
            size: 18,
            color: met ? BrandColors.success : BrandColors.control,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: met ? FontWeight.w600 : FontWeight.w400,
                color: met ? BrandColors.successText : BrandColors.quiet,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
