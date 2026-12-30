import 'package:flutter/material.dart';

import '../../shell/presentation/widgets/placeholder_feature_view.dart';

class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderFeatureView(
      title: 'Discover',
      subtitle:
          'Search TV shows and movies, inspect seasons, and add favorites to your local library.',
      icon: Icons.explore_outlined,
    );
  }
}
