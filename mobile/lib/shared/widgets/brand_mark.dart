import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'account_avatar_menu.dart';

/// Cabeçalho da área logada: marca à esquerda e avatar à direita.
class BrandMarkBanner extends StatelessWidget {
  const BrandMarkBanner({super.key, this.showAccount = false});

  final bool showAccount;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: BrandColors.heading,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      fontSize: 18,
      height: 1.1,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BrandColors.white,
        border: const Border(
          bottom: BorderSide(color: BrandColors.stroke),
        ),
        boxShadow: [
          BoxShadow(
            color: BrandColors.ink.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 14, 10),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: showAccount ? Alignment.centerLeft : Alignment.center,
                  child: Text.rich(
                    TextSpan(
                      text: 'Sistema',
                      style: base,
                      children: [
                        TextSpan(
                          text: 'Ponto',
                          style: base?.copyWith(color: BrandColors.wordmark),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (showAccount) const AccountAvatarMenu(),
            ],
          ),
        ),
      ),
    );
  }
}
