import 'package:flutter/material.dart';

import '../../shell/presentation/widgets/placeholder_feature_view.dart';

class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderFeatureView(
      title: 'Calendar',
      subtitle:
          'Upcoming episode air dates grouped by day — available offline from your local cache.',
      icon: Icons.calendar_month_outlined,
    );
  }
}
