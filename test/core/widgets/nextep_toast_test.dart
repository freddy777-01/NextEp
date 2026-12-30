import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextep/core/theme/app_theme.dart';
import 'package:nextep/core/widgets/nextep_toast.dart';

void main() {
  testWidgets('NextEpToast animates in and auto-dismisses after duration', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => NextEpToast.show(
                context,
                message: 'Marked Severance S01E01 watched',
                actionLabel: 'Undo',
                onAction: () {},
                duration: const Duration(seconds: 2),
              ),
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Marked Severance S01E01 watched'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    // Advance past the 2-second display duration + exit animation.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Marked Severance S01E01 watched'), findsNothing);
  });

  testWidgets('NextEpToast invokes Undo action and dismisses', (tester) async {
    var undone = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => NextEpToast.show(
                context,
                message: 'Marked Movie watched',
                actionLabel: 'Undo',
                onAction: () => undone = true,
                duration: const Duration(seconds: 5),
              ),
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(undone, isTrue);
    expect(find.text('Marked Movie watched'), findsNothing);
  });
}
