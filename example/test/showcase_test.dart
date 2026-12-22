import 'package:agent_surface_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Showcase app supports Drop-In, Multi-Route, Partial Ejection, Headless L1, and Stress Lab',
    (tester) async {
      await tester.pumpWidget(const AgentSurfaceShowcaseApp());
      expect(find.text('BLR → DEL Flights'), findsOneWidget);

      // 1. Start flight search on Drop-In tab.
      await tester.tap(find.text('Find Best Flight'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Planning your BLR → DEL trip…'), findsWidgets);

      // 2. Push to Flight Detail route while agent is running -> pill stays alive!
      await tester.tap(find.text('IndiGo 6E-2134'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Passenger note or seat preference'), findsOneWidget);
      expect(find.text('Planning your BLR → DEL trip…'), findsWidgets);

      // Go back to root shell.
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // 3. Switch to Custom Studio mid-run -> same live controller!
      await tester.tap(find.text('Headless'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Custom Studio'), findsOneWidget);
      expect(find.text('RUNNING'), findsOneWidget);

      // Stop run cleanly.
      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text('CANCELLED'), findsOneWidget);

      // 4. Switch to Stress Lab.
      await tester.tap(find.text('Stress Lab'));
      await tester.pumpAndSettle();
      expect(find.text('LIVE REBUILD TELEMETRY'), findsOneWidget);
    },
  );
}
