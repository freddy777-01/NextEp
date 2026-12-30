import 'package:flutter/material.dart';

import '../../shell/presentation/widgets/placeholder_feature_view.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderFeatureView(
      title: 'Library',
      subtitle:
          'Filter tracked shows and movies by Watching, Completed, On Hold, or Dropped.',
      icon: Icons.video_library_outlined,
    );
  }
}
