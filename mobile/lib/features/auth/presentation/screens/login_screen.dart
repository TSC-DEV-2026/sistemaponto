import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/cpf_formatter.dart';
import '../../../../core/utils/digits.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../providers/auth_provider.dart';
import '../widgets/auth_public_chrome.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _cpf = TextEditingController();
  final _password = TextEditingController();
  var _noticeShown = false;
  var _busy = false;
  var _passwordVisible = false;
  var _shake = false;

  @override
  void dispose() {
    _cpf.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_noticeShown) {
      return;
    }
    final notice = GoRouterState.of(context).uri.queryParameters['notice'];
    if ((notice ?? '').isEmpty) {
      return;
    }
    _noticeShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      toastSuccess(notice!);
    });
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    ref.read(loaderProvider.notifier).state = true;
    try {
      final issued = await ref
          .read(authServiceProvider)
          .login(onlyDigits(_cpf.text), _password.text);
      await ref.read(authProvider.notifier).adopt(issued);
      toastSuccess('Entrada realizada.');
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
          const AuthFieldLabel('CPF'),
          const SizedBox(height: 8),
          AuthGlowField(
            child: TextField(
              controller: _cpf,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [CpfInputFormatter()],
              cursorColor: BrandColors.cta,
              style: const TextStyle(color: BrandColors.heading, fontSize: 15),
              decoration: authInputDecoration(
                hintText: 'Digite seu CPF',
                prefixIcon: LucideIcons.userRound,
              ),
            ),
          ),
          const SizedBox(height: 18),
          const AuthFieldLabel('Senha'),
          const SizedBox(height: 8),
          AuthGlowField(
            child: TextField(
              controller: _password,
              obscureText: !_passwordVisible,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              cursorColor: BrandColors.cta,
              style: const TextStyle(color: BrandColors.heading, fontSize: 15),
              decoration: authInputDecoration(
                hintText: 'Digite sua senha',
                prefixIcon: LucideIcons.lock,
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _passwordVisible = !_passwordVisible);
                  },
                  tooltip: _passwordVisible ? 'Ocultar senha' : 'Mostrar senha',
                  icon: Icon(
                    _passwordVisible ? LucideIcons.eyeOff : LucideIcons.eye,
                    size: 18,
                    color: BrandColors.quiet,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          AuthTextAction(
            label: 'Esqueci minha senha',
            align: Alignment.centerRight,
            onPressed: () => context.go('/forgot-password'),
          ),
          const SizedBox(height: 18),
          AuthPrimaryButton(
            label: 'Entrar',
            busy: _busy,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
