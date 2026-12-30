import 'package:flutter/material.dart';

import '../../shell/presentation/widgets/placeholder_feature_view.dart';

class UpNextScreen extends StatelessWidget {
  const UpNextScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderFeatureView(
      title: 'Up Next',
      subtitle:
          'Unwatched aired episodes, 1-tap check-offs, and season progress bars will live here.',
      icon: Icons.play_circle_outline_rounded,
    );
  }
}
