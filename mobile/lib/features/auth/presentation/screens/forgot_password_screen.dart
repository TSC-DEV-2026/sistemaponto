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

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  var _busy = false;
  var _shake = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    ref.read(loaderProvider.notifier).state = true;
    try {
      final message =
          await ref.read(authServiceProvider).forgotPassword(_email.text.trim());
      if (mounted) {
        toastSuccess(message);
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
          const AuthFieldLabel('E-mail'),
          const SizedBox(height: 8),
          AuthGlowField(
            child: TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              onSubmitted: (_) => _submit(),
              cursorColor: BrandColors.cta,
              style: const TextStyle(color: BrandColors.heading, fontSize: 15),
              decoration: authInputDecoration(
                hintText: 'Digite seu e-mail',
                prefixIcon: LucideIcons.mail,
              ),
            ),
          ),
          const SizedBox(height: 18),
          AuthPrimaryButton(
            label: 'Enviar',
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
