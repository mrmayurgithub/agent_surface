import 'package:agent_surface_example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Showcase app supports Presets, Custom steps, Headless, and Stress test',
    (tester) async {
      await tester.pumpWidget(const AgentSurfaceShowcaseApp());
      expect(find.widgetWithText(AppBar, 'Presets'), findsOneWidget);
      expect(find.text('Custom steps'), findsOneWidget);
      expect(find.text('Headless'), findsOneWidget);
      expect(find.text('Stress test'), findsOneWidget);

      // 1. Start flight search on Presets tab.
      await tester.tap(find.text('Find Best Flight'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Planning your BLR → DEL trip…'), findsWidgets);

      // 2. Push to Flight Detail route while agent is running -> pill stays mounted!
      await tester.ensureVisible(find.text('IndiGo'));
      await tester.pump();
      await tester.tap(find.text('IndiGo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Passenger note or seat preference'), findsOneWidget);
      expect(find.text('Planning your BLR → DEL trip…'), findsWidgets);

      // Go back to root shell.
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // 3. Switch to Headless mid-run -> same controller!
      await tester.tap(find.text('Headless'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.widgetWithText(AppBar, 'Headless'), findsOneWidget);
      expect(find.text('RUNNING'), findsOneWidget);

      // Stop the run.
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text('CANCELLED'), findsOneWidget);

      // 4. Switch to Stress test.
      await tester.tap(find.text('Stress test'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Stress test'), findsOneWidget);
      expect(find.text('REBUILD COUNTS'), findsOneWidget);
      expect(find.text('Reset'), findsOneWidget);

      // 5. Switch to Custom steps.
      await tester.tap(find.text('Custom steps'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Custom steps'), findsOneWidget);
      expect(find.text('Airline fare assistant'), findsOneWidget);
    },
  );

  testWidgets('All four tabs fit a 360px viewport at 1.4x font scale', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const AgentSurfaceShowcaseApp());
    await tester.tap(find.text('Stress test'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1.4x font scale'));
    await tester.pumpAndSettle();
    expect(find.text('1.4x font scale'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Presets'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Custom steps'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Custom steps'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Headless'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Headless'), findsOneWidget);
    await tester.tap(find.text('Run'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('RUNNING'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('CANCELLED'), findsOneWidget);

    await tester.tap(find.text('Stress test'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Stress test'), findsOneWidget);
    expect(find.text('REBUILD COUNTS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
