import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/core/widgets/nextep_motion.dart';
import 'package:nextep/core/widgets/nextep_shimmer.dart';
import 'package:nextep/features/shell/presentation/app_shell_screen.dart';

void main() {
  testWidgets(
      'NextEpPressScale compresses on press, bounces back on release, and forwards taps',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: NextEpPressScale(
              pressedScale: 0.92,
              child: ElevatedButton(
                onPressed: () => tapped = true,
                child: const Text('Tap Me'),
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.text('Tap Me')));
    await tester.pump(const Duration(milliseconds: 50));
    final pressedScale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(pressedScale.scale, 0.92);

    await gesture.up();
    await tester.pumpAndSettle();
    final releasedScale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(releasedScale.scale, 1.0);
    expect(tapped, isTrue);
  });

  testWidgets('NextEpAnimatedProgressBar and NextEpFadeSlideIn animate cleanly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: NextEpFadeSlideIn(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: NextEpAnimatedProgressBar(value: 0.65),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.value, closeTo(0.65, 0.01));
  });

  testWidgets(
      'ElasticBottomNavBar stretches pill mid-flight and settles on tapped menu',
      (tester) async {
    var selected = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: ElasticBottomNavBar(
              selectedIndex: selected,
              onDestinationSelected: (i) => setState(() => selected = i),
            ),
          ),
        ),
      ),
    );

    final initialPill = tester.widget<Positioned>(find.byType(Positioned).first);
    expect(initialPill.width, 64.0);

    // Tap Explore (index 2) and inspect mid-flight elastic stretch.
    await tester.tap(find.text('Explore'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));

    final midFlightPill =
        tester.widget<Positioned>(find.byType(Positioned).first);
    expect(midFlightPill.width!, greaterThan(64.0));
    expect(midFlightPill.left!, greaterThan(initialPill.left!));

    // Settle cleanly on Explore back to resting 64dp pill width.
    await tester.pumpAndSettle();
    final settledPill =
        tester.widget<Positioned>(find.byType(Positioned).first);
    expect(settledPill.width, closeTo(64.0, 0.5));
    expect(settledPill.left!, greaterThan(initialPill.left!));
    expect(selected, 2);
  });

  testWidgets(
      'MediaDetailShimmerSkeleton and SeasonEpisodesShimmerSkeleton render smoothly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: MediaDetailShimmerSkeleton()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(NextEpShimmerBox), findsWidgets);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: SeasonEpisodesShimmerSkeleton()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(NextEpShimmerBox), findsWidgets);
  });
}
