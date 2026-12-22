import 'package:agent_surface/presets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _bareWidgetsApp(Widget child, {EdgeInsets viewInsets = EdgeInsets.zero}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 44, bottom: 34),
        viewInsets: viewInsets,
      ),
      child: child,
    ),
  );
}

void main() {
  group('Layer 1 Headless & Layer 2 Presets widget stress tests', () {
    testWidgets(
      'granular rebuilds: 50 streaming deltas do NOT rebuild AgentTimeline or AgentStatus',
      (tester) async {
        final controller = AgentRunController();
        addTearDown(controller.dispose);

        var timelineBuilds = 0;
        var statusBuilds = 0;
        var reasoningBuilds = 0;

        await tester.pumpWidget(
          _bareWidgetsApp(
            Column(
              children: <Widget>[
                AgentStatus.builder(
                  controller: controller,
                  builder: (context, state, _) {
                    statusBuilds++;
                    return Text(state.activeHeadline);
                  },
                ),
                AgentTimeline.builder(
                  controller: controller,
                  builder: (context, state, steps) {
                    timelineBuilds++;
                    return Column(
                      children: <Widget>[
                        for (final step in steps)
                          if (step is ReasoningStep)
                            ReasoningStream.builder(
                              step: step,
                              controller: controller,
                              initiallyExpanded: true,
                              builder: (context, r, _) {
                                reasoningBuilds++;
                                return Text(r.content);
                              },
                            ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );

        controller.startRun(headline: 'Thinking');
        controller.startReasoning(summary: 'Drafting');
        await tester.pump();

        // Snapshot build counts right before token storm.
        final baseTimeline = timelineBuilds;
        final baseStatus = statusBuilds;
        final baseReasoning = reasoningBuilds;

        for (var i = 0; i < 50; i++) {
          controller.appendReasoning('w$i ');
          await tester.pump();
        }

        expect(timelineBuilds, baseTimeline);
        expect(statusBuilds, baseStatus);
        expect(reasoningBuilds, greaterThanOrEqualTo(baseReasoning + 50));
        expect(find.textContaining('w49'), findsOneWidget);
      },
    );

    testWidgets(
      'AssistantHost + AssistantPill works in bare WidgetsApp (zero Material) and expands/stops/dismisses',
      (tester) async {
        final controller = AgentRunController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _bareWidgetsApp(
            AssistantHost(
              controller: controller,
              child: const ColoredBox(
                color: Color(0xFFF1F5F9),
                child: Center(child: Text('Host App Screen')),
              ),
            ),
          ),
        );

        // Idle: pill is hidden, host screen is visible.
        expect(find.text('Host App Screen'), findsOneWidget);
        expect(find.text('Comparing 4 flights…'), findsNothing);

        // Start a run with reasoning + tool call.
        controller.startRun(headline: 'Comparing 4 flights…');
        final rId = controller.startReasoning(summary: 'Checking preferences');
        controller.appendReasoning('Non-stop morning flights under ₹6,500.', id: rId);
        controller.startToolCall(
          name: 'search_indigo',
          label: 'Checking IndiGo fares…',
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Pill shows live headline.
        expect(find.text('Comparing 4 flights…'), findsWidgets);

        // Tap pill to expand sheet (use bounded pump since pulse dot animates while running).
        await tester.tap(find.text('Comparing 4 flights…').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Sheet displays timeline steps & Stop button.
        expect(find.text('Checking IndiGo fares…'), findsOneWidget);
        expect(find.text('Stop'), findsOneWidget);

        // Tap Stop -> cancels run cleanly and stops all animations/timers so pumpAndSettle succeeds!
        await tester.tap(find.text('Stop'));
        await tester.pumpAndSettle();
        expect(controller.state.status, AgentRunStatus.cancelled);
        expect(find.text('Stop'), findsNothing);

        // Collapse sheet via scrim tap (top of screen).
        await tester.tapAt(const Offset(195, 60));
        await tester.pumpAndSettle();

        // Reset hides pill cleanly.
        controller.reset();
        await tester.pumpAndSettle();
        expect(find.text('Comparing 4 flights…'), findsNothing);
      },
    );

    testWidgets(
      'AssistantPill handles open keyboard insets without overflow',
      (tester) async {
        final controller = AgentRunController();
        addTearDown(controller.dispose);
        controller.startRun(headline: 'Searching flights…');

        await tester.pumpWidget(
          _bareWidgetsApp(
            AssistantHost(
              controller: controller,
              child: const SizedBox.expand(),
            ),
            viewInsets: const EdgeInsets.only(bottom: 320),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(find.text('Searching flights…'), findsWidgets);
      },
    );

    testWidgets(
      'AgentStepTimeline supports per-step ejection while keeping default presets',
      (tester) async {
        final controller = AgentRunController();
        addTearDown(controller.dispose);

        controller.startRun();
        final rId = controller.startReasoning();
        controller.appendReasoning('Some thought', id: rId);
        controller.finishReasoning(id: rId);
        controller.startToolCall(name: 'indigo', label: 'IndiGo');

        await tester.pumpWidget(
          _bareWidgetsApp(
            AgentStepTimeline(
              controller: controller,
              stepBuilder: (context, step, index) {
                if (step is ToolCallStep) {
                  return Text('EJECTED_TOOL:${step.name}');
                }
                return null; // Keep default ReasoningAccordion.
              },
            ),
          ),
        );
        await tester.pump();

        expect(find.text('EJECTED_TOOL:indigo'), findsOneWidget);
        expect(find.textContaining('Thought for'), findsOneWidget);
      },
    );

    testWidgets(
      'hot-swapping controller cleanly detaches old controller and attaches new one',
      (tester) async {
        final c1 = AgentRunController();
        final c2 = AgentRunController();
        addTearDown(c1.dispose);
        addTearDown(c2.dispose);

        c1.startRun(headline: 'Controller 1');
        c2.startRun(headline: 'Controller 2');

        await tester.pumpWidget(
          _bareWidgetsApp(
            AgentStatus.builder(
              controller: c1,
              builder: (context, state, _) => Text(state.activeHeadline),
            ),
          ),
        );
        expect(find.text('Controller 1'), findsOneWidget);

        await tester.pumpWidget(
          _bareWidgetsApp(
            AgentStatus.builder(
              controller: c2,
              builder: (context, state, _) => Text(state.activeHeadline),
            ),
          ),
        );
        expect(find.text('Controller 2'), findsOneWidget);

        // Mutating old controller should not crash or affect the widget.
        c1.setHeadline('Old Update');
        await tester.pump();
        expect(find.text('Controller 2'), findsOneWidget);
      },
    );
  });
}
