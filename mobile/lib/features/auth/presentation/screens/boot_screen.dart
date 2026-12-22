import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../widgets/auth_public_chrome.dart';

class BootScreen extends StatelessWidget {
  const BootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthPublicShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AuthBrandMark(),
          SizedBox(height: 28),
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: BrandColors.cta,
            ),
          ),
        ],
      ),
    );
  }
}
