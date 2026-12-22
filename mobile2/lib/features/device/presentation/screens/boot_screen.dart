import 'package:flutter/material.dart';

import '../../../../shared/widgets/brand_backdrop.dart';
import '../../../../shared/widgets/brand_mark.dart';

class BootScreen extends StatelessWidget {
  const BootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          BrandBackdrop(),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(),
                SizedBox(height: 28),
                SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
