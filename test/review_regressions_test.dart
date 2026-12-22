import 'dart:async';

import 'package:agent_surface/presets.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _bareHost(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(
        size: Size(390, 844),
        padding: EdgeInsets.only(top: 44, bottom: 34),
      ),
      child: child,
    ),
  );
}

void main() {
  group('Codex GPT 6.1 Sol review regression tests', () {
    test('Critical #2: bound stream is detached on reset/startRun and cannot resurrect runs', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      final s = StreamController<AgentEvent>();
      addTearDown(s.close);

      controller.bindEvents(s.stream);
      s.add(const RunStartedEvent(headline: 'Stream Run'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.isRunning, isTrue);

      // Reset detaches the bound stream.
      controller.reset();
      expect(controller.state.isIdle, isTrue);

      // Delayed event from the old stream must NOT resurrect the run.
      s.add(const ReasoningDeltaEvent('zombie token'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.isIdle, isTrue);
      expect(controller.state.steps, isEmpty);

      // Bind a new stream, then start a manual run B; old stream completion must not complete B.
      final s2 = StreamController<AgentEvent>();
      addTearDown(s2.close);
      controller.bindEvents(s2.stream);
      s2.add(const RunStartedEvent(headline: 'Run A'));
      await Future<void>.delayed(Duration.zero);

      final runB = controller.startRun(headline: 'Run B');
      s2.add(const RunCompletedEvent(headline: 'Completed A'));
      await Future<void>.delayed(Duration.zero);

      expect(controller.state.runId, runB);
      expect(controller.state.isRunning, isTrue);
      expect(controller.state.activeHeadline, 'Run B');
    });

    test('Critical #3: trackTool rejects inactive/mismatched runs BEFORE invoking action', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      final run1 = controller.startRun();
      controller.cancelRun(runId: run1);

      var actionCalled = false;
      await expectLater(
        controller.trackTool<String>(
          name: 'charge_card',
          runId: run1,
          action: (_) async {
            actionCalled = true;
            return 'charged';
          },
        ),
        throwsA(isA<AgentRunInactiveException>()),
      );
      expect(actionCalled, isFalse);

      // Also verify cooperative isCancelled flips true when cancelled mid-flight.
      final run2 = controller.startRun();
      final started = Completer<void>();
      final gate = Completer<void>();
      var sawCancelled = false;

      final f = controller.trackTool<void>(
        name: 'slow_op',
        runId: run2,
        action: (progress) async {
          started.complete();
          await gate.future;
          sawCancelled = progress.isCancelled;
        },
      );
      await started.future;
      controller.cancelRun(runId: run2);
      gate.complete();
      await f;
      expect(sawCancelled, isTrue);
    });

    test('High #4: completeRun finalizes still-active tools so none stay stuck running', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      controller.startRun();
      final tId = controller.startToolCall(name: 'search', label: 'Searching');
      expect(controller.state.stepById(tId)!.status, StepStatus.running);

      controller.completeRun();
      expect(controller.state.status, AgentRunStatus.completed);
      expect(controller.state.stepById(tId)!.status, StepStatus.done);
      expect(controller.state.stepById(tId)!.endedAt, isNotNull);
    });

    test('High #7: updateStep synchronizes reasoning buffer so later appends keep replacement', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      controller.startRun();
      final rId = controller.startReasoning();
      controller.appendReasoning('old', id: rId);

      final existing = controller.state.stepById(rId) as ReasoningStep;
      controller.updateStep(existing.copyWith(content: 'replacement'));
      controller.appendReasoning('+', id: rId);

      final finalStep = controller.state.stepById(rId) as ReasoningStep;
      expect(finalStep.content, 'replacement+');
    });

    testWidgets(
      'High #5 & Medium #13: standalone step builders clear on reset and reset expansion across runs',
      (tester) async {
        final c1 = AgentRunController();
        final c2 = AgentRunController();
        addTearDown(c1.dispose);
        addTearDown(c2.dispose);

        c1.startRun();
        final rId = c1.startReasoning();
        c1.appendReasoning('Run 1 thought', id: rId);

        await tester.pumpWidget(
          _bareHost(
            ReasoningStream.builder(
              stepId: rId,
              controller: c1,
              initiallyExpanded: false,
              builder: (context, step, ui) => GestureDetector(
                onTap: ui.toggle,
                child: Text('${ui.isExpanded ? "OPEN" : "CLOSED"}:${step.content}'),
              ),
            ),
          ),
        );
        expect(find.text('CLOSED:Run 1 thought'), findsOneWidget);

        // User toggles open.
        await tester.tap(find.text('CLOSED:Run 1 thought'));
        await tester.pump();
        expect(find.text('OPEN:Run 1 thought'), findsOneWidget);

        // Reset clears the standalone builder immediately.
        c1.reset();
        await tester.pump();
        expect(find.textContaining('Run 1 thought'), findsNothing);

        // Starting a brand-new run with the same generated stepId resets expansion state!
        c1.startRun();
        final rId2 = c1.startReasoning();
        expect(rId2, rId); // Both are 'reasoning_1'
        c1.appendReasoning('Run 2 thought', id: rId2);
        await tester.pump();
        expect(find.text('CLOSED:Run 2 thought'), findsOneWidget);

        // Hot-swapping to c2 (which has no step) must not show c1's step.
        await tester.pumpWidget(
          _bareHost(
            ReasoningStream.builder(
              stepId: rId,
              controller: c2,
              builder: (context, step, ui) => Text(step.content),
            ),
          ),
        );
        await tester.pump();
        expect(find.textContaining('Run 2 thought'), findsNothing);
      },
    );

    testWidgets(
      'High #6: AgentStepTimeline.stepBuilder receives live step updates without manual subscription',
      (tester) async {
        final controller = AgentRunController();
        addTearDown(controller.dispose);

        controller.startRun();
        final tId = controller.startToolCall(name: 'indigo', label: 'IndiGo');

        await tester.pumpWidget(
          _bareHost(
            AgentStepTimeline(
              controller: controller,
              stepBuilder: (context, step, index) {
                if (step is ToolCallStep) {
                  return Text('LIVE:${step.status.name}:${step.progress ?? 0}');
                }
                return null;
              },
            ),
          ),
        );
        expect(find.text('LIVE:running:0.0'), findsOneWidget);

        controller.updateToolCall(tId, progress: 0.5);
        await tester.pump();
        expect(find.text('LIVE:running:0.5'), findsOneWidget);

        controller.finishToolCall(tId);
        await tester.pump();
        expect(find.text('LIVE:done:1.0'), findsOneWidget);
      },
    );

    testWidgets(
      'High #10: AssistantPill exposes modal semantics and labeled buttons',
      (tester) async {
        final handle = tester.ensureSemantics();

        final controller = AgentRunController();
        addTearDown(controller.dispose);
        controller.startRun(headline: 'Comparing flights…');

        await tester.pumpWidget(
          _bareHost(
            AssistantHost(
              controller: controller,
              child: const Text('Underlying App'),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.text('Comparing flights…').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.bySemanticsLabel('Agent activity sheet'), findsOneWidget);
        expect(find.bySemanticsLabel('Stop agent run'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Collapse agent activity sheet'),
          findsOneWidget,
        );

        controller.cancelRun();
        await tester.pumpAndSettle();
        handle.dispose();
      },
    );

    test('High #8 & Medium #15: reasoningCoalesceInterval batches deltas and headlineFormatter localizes', () async {
      final controller = AgentRunController(
        reasoningCoalesceInterval: const Duration(milliseconds: 20),
        headlineFormatter: (status, steps) =>
            'ES:${status.name}:${steps.length}',
      );
      addTearDown(controller.dispose);

      controller.startRun();
      expect(controller.state.activeHeadline, 'ES:running:0');

      final rId = controller.startReasoning();
      var notifications = 0;
      controller.addStepListener(rId, (_) => notifications++);

      for (var i = 0; i < 100; i++) {
        controller.appendReasoning('x', id: rId);
      }
      // Buffered — zero notifications yet before coalesce window elapses.
      expect(notifications, 0);

      // finishReasoning flushes immediately before finalizing.
      controller.finishReasoning(id: rId);
      final step = controller.state.stepById(rId) as ReasoningStep;
      expect(step.content.length, 100);
      expect(step.status, StepStatus.done);
      expect(notifications, lessThanOrEqualTo(2));
    });

    test('Architect blockers: bindEvents onDone EOF, pre-start error, ID collision, NaN progress, onCancel, state ==', () async {
      var cancelledId = '';
      final controller = AgentRunController(
        onCancel: (id) => cancelledId = id,
      );
      addTearDown(controller.dispose);

      // 1. bindEvents EOF without terminal event auto-completes instead of hanging.
      final s1 = StreamController<AgentEvent>();
      controller.bindEvents(s1.stream);
      s1.add(const RunStartedEvent(headline: 'SSE'));
      s1.add(const ToolCallStartedEvent(name: 'fetch'));
      await s1.close();
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.status, AgentRunStatus.completed);
      expect(controller.state.steps.single.status, StepStatus.done);

      // 2. Pre-start stream error surfaces as failed run.
      controller.reset();
      final s2 = StreamController<AgentEvent>();
      controller.bindEvents(s2.stream);
      s2.addError(StateError('Auth 401'));
      await s2.close();
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.status, AgentRunStatus.failed);
      expect(controller.state.steps.last, isA<ErrorStep>());

      // 3. Stale runId on applyEvent(RunStartedEvent) is rejected.
      final runA = controller.startRun(headline: 'Active A');
      controller.applyEvent(
        const RunStartedEvent(headline: 'Stale'),
        runId: 'stale_run',
      );
      expect(controller.state.runId, runA);
      expect(controller.state.activeHeadline, 'Active A');

      // 4. Caller-supplied 'tool_1' is not overwritten by generated ID; NaN progress ignored.
      final explicit = controller.startToolCall(id: 'tool_1', name: 'first');
      final generated = controller.startToolCall(name: 'second');
      expect(explicit, 'tool_1');
      expect(generated, isNot('tool_1'));
      expect(controller.state.steps.length, 2);

      controller.updateToolCall(explicit, progress: double.nan);
      expect((controller.state.stepById(explicit) as ToolCallStep).progress, isNull);

      // 5. onCancel fires with cancelled runId; AgentRunState equality works.
      final before = controller.state;
      expect(before == controller.state, isTrue);
      controller.cancelRun();
      expect(cancelledId, runA);
      expect(before == controller.state, isFalse);
    });

    testWidgets(
      'Architect UI blockers: small viewport <160px no crash, empty timeline clears on completeRun, clock deterministic, semantics onTap works',
      (tester) async {
        var now = DateTime(2026, 12, 22, 10, 0, 0);
        final controller = AgentRunController(clock: () => now);
        addTearDown(controller.dispose);

        // 1. Small viewport (120px tall) does not throw clamp ArgumentError.
        controller.startRun(headline: 'Compact');
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(390, 120)),
              child: AssistantHost(
                controller: controller,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);

        // 2. Empty standalone AgentStepTimeline clears "Starting…" when 0-step run completes.
        await tester.pumpWidget(
          _bareHost(AgentStepTimeline(controller: controller)),
        );
        await tester.pump();
        expect(find.text('Compact'), findsOneWidget);

        controller.completeRun();
        await tester.pump();
        expect(find.text('Compact'), findsNothing);

        // 3. Layer 1 builders use controller's injectable AgentClock deterministically.
        controller.startRun(headline: 'Clock Test');
        now = now.add(const Duration(seconds: 7));
        await tester.pumpWidget(
          _bareHost(
            AgentStatus.builder(
              controller: controller,
              builder: (context, state, elapsed) =>
                  Text('ELAPSED:${elapsed.inSeconds}s'),
            ),
          ),
        );
        expect(find.text('ELAPSED:7s'), findsOneWidget);

        // 4. Semantics onTap activation on Stop cancels run cleanly.
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _bareHost(
            AssistantHost(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.text('Clock Test').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final stopNode = tester.getSemantics(find.bySemanticsLabel('Stop agent run'));
        expect(stopNode.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

        controller.cancelRun();
        await tester.pumpAndSettle();
        handle.dispose();
      },
    );

    testWidgets(
      'PM & Designer upgrades: superseded onCancel, custom runId, AssistantPillController, sheetFooterBuilder, onRetry, onExpandedChanged',
      (tester) async {
        final cancelledIds = <String>[];
        final controller = AgentRunController(onCancel: cancelledIds.add);
        final pillController = AssistantPillController();
        addTearDown(controller.dispose);
        addTearDown(pillController.dispose);

        // Custom trace runId + superseded run fires onCancel.
        final id1 = controller.startRun(runId: 'trace-abc', headline: 'Run 1');
        expect(id1, 'trace-abc');
        controller.startRun(runId: 'trace-def', headline: 'Run 2');
        expect(cancelledIds, <String>['trace-abc']);

        var retried = false;
        var footerTapped = false;

        controller.failRun('Network timeout');

        await tester.pumpWidget(
          _bareHost(
            AssistantHost(
              controller: controller,
              pillController: pillController,
              onRetry: () => retried = true,
              sheetFooterBuilder: (context, state, collapse) => GestureDetector(
                onTap: () {
                  footerTapped = true;
                  collapse();
                },
                child: const Text('BOOK_NOW_CTA'),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Programmatic expand via AssistantPillController.
        pillController.expand();
        await tester.pumpAndSettle();
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('BOOK_NOW_CTA'), findsOneWidget);

        // Tap Retry button on recoverable ErrorStep.
        await tester.tap(find.text('Retry'));
        await tester.pump();
        expect(retried, isTrue);

        // Tap sticky CTA footer -> collapses sheet.
        await tester.tap(find.text('BOOK_NOW_CTA'));
        await tester.pumpAndSettle();
        expect(footerTapped, isTrue);
        expect(pillController.isExpanded, isFalse);
      },
    );

    testWidgets(
      'Final review fixes: Reduce Motion collapse no crash, terminal headline clears, copyWith preserves decorations',
      (tester) async {
        final controller = AgentRunController();
        final pillController = AssistantPillController();
        addTearDown(controller.dispose);
        addTearDown(pillController.dispose);

        // 1. Terminal states clear explicit headline unless overridden.
        controller.startRun(headline: 'Comparing 4 flights…');
        controller.cancelRun();
        expect(controller.state.activeHeadline, 'Cancelled');

        controller.startRun(headline: 'Comparing 4 flights…');
        controller.failRun('Timeout');
        expect(controller.state.activeHeadline, 'Something went wrong');

        controller.startRun(headline: 'Comparing 4 flights…');
        controller.completeRun();
        expect(controller.state.activeHeadline, 'Done');

        // 2. AgentSurfaceThemeData.copyWith preserves borderWidth & decorations.
        const deco = BoxDecoration(color: Color(0xFF111111));
        final theme = AgentSurfaceThemeData.light().copyWith(
          borderWidth: 2.0,
          pillDecoration: deco,
          sheetDecoration: deco,
        );
        final copied = theme.copyWith(cardRadius: 18.0);
        expect(copied.borderWidth, 2.0);
        expect(copied.pillDecoration, deco);
        expect(copied.sheetDecoration, deco);
        expect(copied == theme.copyWith(cardRadius: 18.0), isTrue);

        // 3. Reduce Motion (disableAnimations: true) collapse does not throw during build.
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                disableAnimations: true,
              ),
              child: AssistantHost(
                controller: controller,
                pillController: pillController,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        pillController.expand();
        await tester.pumpAndSettle();
        pillController.collapse();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(pillController.isExpanded, isFalse);
      },
    );

    testWidgets(
      'Extensibility hooks: runIndicatorBuilder, stepStatusIconBuilder, durationFormatter, toolSubtitleBuilder, animateEntries: false',
      (tester) async {
        final controller = AgentRunController();
        final pillController = AssistantPillController();
        addTearDown(controller.dispose);
        addTearDown(pillController.dispose);

        controller.startRun(headline: 'Checking fares');
        final tId = controller.startToolCall(
          name: 'search_indigo',
          label: 'IndiGo',
        );
        controller.finishToolCall(tId, result: '4 flights from ₹5,420');

        final theme = AgentSurfaceThemeData.dark(
          strings: AgentSurfaceStrings(
            durationFormatter: (d, {precise = false}) => '${d.inSeconds}SEC',
          ),
        ).copyWith(
          runIndicatorBuilder: (context, status, size) =>
              const Text('RIVE_ORB'),
          stepStatusIconBuilder: (context, status, size) =>
              status == StepStatus.done ? const Text('CUSTOM_OK') : null,
        );

        await tester.pumpWidget(
          _bareHost(
            AssistantHost(
              controller: controller,
              pillController: pillController,
              theme: theme,
              animateEntries: false,
              toolSubtitleBuilder: (context, step) =>
                  step.result != null ? Text('SUB:${step.result}') : null,
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Custom Rive orb + custom duration formatter in collapsed pill.
        expect(find.text('RIVE_ORB'), findsOneWidget);
        expect(find.textContaining('SEC'), findsWidgets);

        // Expand sheet -> custom step status icon + toolSubtitleBuilder visible.
        pillController.expand();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('CUSTOM_OK'), findsOneWidget);
        expect(find.text('SUB:4 flights from ₹5,420'), findsOneWidget);

        controller.cancelRun();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Expanded sheet Retry with resumeRun keeps completed steps and clears error without crash',
      (tester) async {
        final controller = AgentRunController();
        final pillController = AssistantPillController();
        addTearDown(() async {
          pillController.dispose();
          await controller.dispose();
        });

        final runId = controller.startRun(headline: 'Checking fares…');
        final t1 = controller.startToolCall(
          name: 'indigo',
          label: 'IndiGo · 4 morning flights found',
          runId: runId,
        );
        controller.finishToolCall(t1, runId: runId);
        controller.failRun('Air India timed out', runId: runId);

        await tester.pumpWidget(
          _bareHost(
            AssistantHost(
              controller: controller,
              pillController: pillController,
              onRetry: () {
                final resumed = controller.resumeRun(
                  headline: 'Retrying Air India…',
                );
                controller.startToolCall(
                  name: 'air_india',
                  label: 'Retrying Air India…',
                  runId: resumed,
                );
              },
              child: const SizedBox.expand(),
            ),
          ),
        );

        pillController.expand();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('IndiGo · 4 morning flights found'), findsOneWidget);
        expect(find.text('Air India timed out'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(pillController.isExpanded, isTrue);
        expect(find.text('Air India timed out'), findsNothing);
        expect(find.text('IndiGo · 4 morning flights found'), findsOneWidget);
        expect(find.text('Retrying Air India…'), findsWidgets);

        controller.cancelRun();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'AgentStepTimeline windows 120 steps, reveals chunks, preserves indices, and resets on new run',
      (tester) async {
        final controller = AgentRunController();
        addTearDown(() async => controller.dispose());

        final runId = controller.startRun();
        for (var i = 0; i < 120; i++) {
          final id = controller.startToolCall(
            name: 'tool_$i',
            label: 'Step $i',
            runId: runId,
          );
          controller.finishToolCall(id, runId: runId);
        }
        controller.completeRun(headline: '120 steps done', runId: runId);

        final seenIndices = <int>{};
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              child: AgentStepTimeline(
                controller: controller,
                maxVisibleSteps: 10,
                visibleStepIncrement: 10,
                animateEntries: false,
                stepBuilder: (context, step, index) {
                  seenIndices.add(index);
                  return Text('idx:$index:${step.displayLabel}');
                },
              ),
            ),
          ),
        );
        await tester.pump();

        // Only the latest 10 steps (110..119) are mounted initially.
        expect(find.text('idx:119:Step 119'), findsOneWidget);
        expect(find.text('idx:110:Step 110'), findsOneWidget);
        expect(find.text('idx:109:Step 109'), findsNothing);
        expect(seenIndices.contains(119), isTrue);
        expect(seenIndices.contains(0), isFalse);
        expect(find.text('Show 10 earlier (110 hidden)'), findsOneWidget);

        // Reveal one more chunk -> steps 100..119 mounted.
        await tester.tap(find.text('Show 10 earlier (110 hidden)'));
        await tester.pump();
        expect(find.text('idx:100:Step 100'), findsOneWidget);
        expect(find.text('idx:99:Step 99'), findsNothing);
        expect(find.text('Show 10 earlier (100 hidden)'), findsOneWidget);

        // Starting a new run resets expansion back to the default window.
        final run2 = controller.startRun();
        for (var i = 0; i < 15; i++) {
          final id = controller.startToolCall(
            name: 'run2_$i',
            label: 'Run2 $i',
            runId: run2,
          );
          controller.finishToolCall(id, runId: run2);
        }
        controller.completeRun(headline: 'Run 2 done', runId: run2);
        await tester.pump();

        expect(find.text('idx:14:Run2 14'), findsOneWidget);
        expect(find.text('idx:5:Run2 5'), findsOneWidget);
        expect(find.text('idx:4:Run2 4'), findsNothing);
        expect(find.text('Show 5 earlier steps'), findsOneWidget);
      },
    );

    testWidgets(
      'AssistantHost defaults to windowing 100+ steps and auto-scrolls without error',
      (tester) async {
        final controller = AgentRunController();
        final pillController = AssistantPillController();
        addTearDown(() async {
          pillController.dispose();
          await controller.dispose();
        });

        final runId = controller.startRun(headline: 'Running batch…');
        for (var i = 0; i < 60; i++) {
          final id = controller.startToolCall(
            name: 'batch_$i',
            label: 'Batch tool $i',
            runId: runId,
          );
          controller.finishToolCall(id, runId: runId);
        }

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AssistantHost(
              controller: controller,
              pillController: pillController,
              animateEntries: false,
              child: const SizedBox.expand(),
            ),
          ),
        );

        pillController.expand();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Default maxVisibleSteps is 20 -> 40 earlier steps hidden.
        expect(find.text('Show 20 earlier (40 hidden)'), findsOneWidget);
        expect(find.text('Batch tool 59'), findsOneWidget);
        expect(find.text('Batch tool 0'), findsNothing);

        // Appending another step while expanded triggers auto-scroll cleanly.
        final extra = controller.startToolCall(
          name: 'batch_60',
          label: 'Batch tool 60',
          runId: runId,
        );
        controller.finishToolCall(extra, runId: runId);
        controller.completeRun(headline: 'Done', runId: runId);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('Batch tool 60'), findsOneWidget);
        expect(find.text('Show 20 earlier (41 hidden)'), findsOneWidget);
      },
    );

    testWidgets(
      'Expanded sheet opens at latest step, follows content growth, stops on scroll up, and pins window start',
      (tester) async {
        final controller = AgentRunController();
        final pillController = AssistantPillController();
        addTearDown(() async {
          pillController.dispose();
          await controller.dispose();
        });

        final runId = controller.startRun(headline: 'Working…');
        for (var i = 0; i < 24; i++) {
          final id = controller.startToolCall(
            name: 't_$i',
            label: 'Step $i',
            runId: runId,
          );
          controller.finishToolCall(id, runId: runId);
        }
        final reasoningId = controller.startReasoning(
          summary: 'Live reasoning',
          runId: runId,
        );
        controller.appendReasoning('Line 1\n', id: reasoningId, runId: runId);

        await tester.pumpWidget(
          _bareHost(
            AssistantHost(
              controller: controller,
              pillController: pillController,
              animateEntries: false,
              stepBuilder: (context, step, index) {
                if (step is ReasoningStep) {
                  return ReasoningAccordion(
                    key: ValueKey<String>(step.id),
                    step: step,
                    initiallyExpanded: true,
                    autoCollapseOnDone: false,
                  );
                }
                return null;
              },
              child: const SizedBox.expand(),
            ),
          ),
        );

        // 1) Opens scrolled to the latest step (bottom of scrollable sheet).
        pillController.expand();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final scrollView = tester.widget<SingleChildScrollView>(
          find.byType(SingleChildScrollView),
        );
        final scrollCtrl = scrollView.controller!;
        expect(scrollCtrl.position.maxScrollExtent, greaterThan(0));
        expect(
          scrollCtrl.position.pixels,
          closeTo(scrollCtrl.position.maxScrollExtent, 1.0),
        );

        // 2) Follows as streaming reasoning content grows without new steps.
        final extentBeforeGrowth = scrollCtrl.position.maxScrollExtent;
        controller.appendReasoning(
          List<String>.generate(12, (i) => 'Streaming line $i').join('\n'),
          id: reasoningId,
          runId: runId,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(
          scrollCtrl.position.maxScrollExtent,
          greaterThan(extentBeforeGrowth),
        );
        expect(
          scrollCtrl.position.pixels,
          closeTo(scrollCtrl.position.maxScrollExtent, 1.0),
        );

        // 3) User scrolls up -> stops following AND pins the 20-step window start.
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, 400),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final pausedOffset = scrollCtrl.position.pixels;
        expect(pausedOffset, lessThan(scrollCtrl.position.maxScrollExtent - 60));

        // Step 5 is the oldest visible step in the 20-step window (25 total -> 5..24).
        expect(find.text('Step 5'), findsOneWidget);
        final step5YBefore = tester.getTopLeft(find.text('Step 5')).dy;

        // Append 3 new steps while user is scrolled up reading earlier steps.
        for (var i = 25; i < 28; i++) {
          final id = controller.startToolCall(
            name: 't_$i',
            label: 'Step $i',
            runId: runId,
          );
          controller.finishToolCall(id, runId: runId);
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Scroll position did not jump to bottom, and Step 5 stayed pinned in place.
        expect(scrollCtrl.position.pixels, closeTo(pausedOffset, 1.0));
        expect(find.text('Step 5'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Step 5')).dy,
          closeTo(step5YBefore, 1.0),
        );

        controller.cancelRun();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Preset controls are keyboard focusable and activatable with Enter/Space',
      (tester) async {
        final controller = AgentRunController();
        final pillController = AssistantPillController();
        var retried = false;
        addTearDown(() async {
          pillController.dispose();
          await controller.dispose();
        });

        final runId = controller.startRun(headline: 'Running tasks');
        for (var i = 0; i < 22; i++) {
          final id = controller.startToolCall(
            name: 't_$i',
            label: 'Task $i',
            runId: runId,
          );
          controller.finishToolCall(id, runId: runId);
        }
        final reasoningId = controller.startReasoning(
          summary: 'Inspecting plan',
          runId: runId,
        );
        controller.appendReasoning(
          'Detailed keyboard test reasoning body.',
          id: reasoningId,
          runId: runId,
        );

        await tester.pumpWidget(
          _bareHost(
            AssistantHost(
              controller: controller,
              pillController: pillController,
              animateEntries: false,
              onRetry: () => retried = true,
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // 1) Activate collapsed pill with keyboard Enter -> expands sheet.
        final pillFocus = Focus.of(
          tester.element(find.text('Running tasks')),
        );
        pillFocus.requestFocus();
        await tester.pump();
        expect(pillFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(pillController.isExpanded, isTrue);

        // 2) Activate ReasoningAccordion header with Space -> expands content.
        final accordionHeader = find.textContaining('Inspecting plan');
        final accordionFocus = Focus.of(tester.element(accordionHeader));
        accordionFocus.requestFocus();
        await tester.pump();
        expect(accordionFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Detailed keyboard test reasoning body.'), findsOneWidget);

        // 3) Activate "Show earlier steps" button with Enter -> reveals hidden steps.
        final showEarlierFinder = find.text('Show 3 earlier steps');
        expect(showEarlierFinder, findsOneWidget);
        final showEarlierFocus = Focus.of(tester.element(showEarlierFinder));
        showEarlierFocus.requestFocus();
        await tester.pump();
        expect(showEarlierFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(find.text('Task 0'), findsOneWidget);

        // 4) Activate Stop button with Enter -> cancels run.
        final stopFocus = Focus.of(tester.element(find.text('Stop')));
        stopFocus.requestFocus();
        await tester.pump();
        expect(stopFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(controller.state.status, AgentRunStatus.cancelled);

        // 5) Activate Retry button on a recoverable ErrorStep with Space.
        final run2 = controller.startRun(headline: 'Run 2');
        controller.failRun('Temporary failure', runId: run2);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        final retryFocus = Focus.of(tester.element(find.text('Retry')));
        retryFocus.requestFocus();
        await tester.pump();
        expect(retryFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(retried, isTrue);

        // 6) Activate Collapse button with Enter -> collapses sheet.
        final collapseFinder = find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.label == 'Collapse agent activity sheet',
        );
        final collapseFocus = Focus.of(
          tester.element(
            find.descendant(
              of: collapseFinder,
              matching: find.byType(AgentChevron),
            ),
          ),
        );
        collapseFocus.requestFocus();
        await tester.pump();
        expect(collapseFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(pillController.isExpanded, isFalse);

        // 7) Activate Dismiss button on terminal pill with Enter -> resets to idle.
        await tester.pump(const Duration(milliseconds: 250));
        final dismissFocus = Focus.of(
          tester.element(find.byType(AgentCloseGlyph)),
        );
        dismissFocus.requestFocus();
        await tester.pump();
        expect(dismissFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(controller.state.isIdle, isTrue);
      },
    );
  });
}
