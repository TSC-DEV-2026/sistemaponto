import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../providers/auth_provider.dart';
import '../widgets/auth_public_chrome.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _busy = false;
  var _shake = false;
  var _passwordVisible = false;
  var _confirmVisible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final token = GoRouterState.of(context).uri.queryParameters['token'];
    if (token != null && _token.text.isEmpty) {
      _token.text = token;
    }
  }

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _shake = true);
      toastError('A confirmação não confere.');
      return;
    }
    setState(() => _busy = true);
    ref.read(loaderProvider.notifier).state = true;
    try {
      await ref
          .read(authServiceProvider)
          .resetPassword(_token.text.trim(), _password.text);
      if (mounted) {
        context.go('/login?notice=Senha redefinida.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _shake = true);
        toastError(error.message);
      }
    } finally {
      ref.read(loaderProvider.notifier).state = false;
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPublicShell(
      shake: _shake,
      onShakeEnd: () => setState(() => _shake = false),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthBrandMark(),
          const SizedBox(height: 28),
          const AuthFieldLabel('Token'),
          const SizedBox(height: 8),
          AuthGlowField(
            child: TextField(
              controller: _token,
              textInputAction: TextInputAction.next,
              cursorColor: BrandColors.cta,
              style: const TextStyle(color: BrandColors.heading, fontSize: 15),
              decoration: authInputDecoration(
                hintText: 'Cole o token recebido',
                prefixIcon: LucideIcons.keyRound,
              ),
            ),
          ),
          const SizedBox(height: 18),
          const AuthFieldLabel('Nova senha'),
          const SizedBox(height: 8),
          AuthGlowField(
            child: TextField(
              controller: _password,
              obscureText: !_passwordVisible,
              textInputAction: TextInputAction.next,
              cursorColor: BrandColors.cta,
              style: const TextStyle(color: BrandColors.heading, fontSize: 15),
              decoration: authInputDecoration(
                hintText: 'Digite a nova senha',
                prefixIcon: LucideIcons.lock,
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _passwordVisible = !_passwordVisible);
                  },
                  tooltip:
                      _passwordVisible ? 'Ocultar senha' : 'Mostrar senha',
                  icon: Icon(
                    _passwordVisible ? LucideIcons.eyeOff : LucideIcons.eye,
                    size: 18,
                    color: BrandColors.quiet,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const AuthFieldLabel('Confirmação'),
          const SizedBox(height: 8),
          AuthGlowField(
            child: TextField(
              controller: _confirm,
              obscureText: !_confirmVisible,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              cursorColor: BrandColors.cta,
              style: const TextStyle(color: BrandColors.heading, fontSize: 15),
              decoration: authInputDecoration(
                hintText: 'Repita a nova senha',
                prefixIcon: LucideIcons.lock,
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _confirmVisible = !_confirmVisible);
                  },
                  tooltip: _confirmVisible ? 'Ocultar senha' : 'Mostrar senha',
                  icon: Icon(
                    _confirmVisible ? LucideIcons.eyeOff : LucideIcons.eye,
                    size: 18,
                    color: BrandColors.quiet,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          AuthPrimaryButton(
            label: 'Salvar',
            busy: _busy,
            onPressed: _submit,
          ),
          const SizedBox(height: 12),
          AuthTextAction(
            label: 'Voltar ao login',
            onPressed: () => context.go('/login'),
          ),
        ],
      ),
    );
  }
}
