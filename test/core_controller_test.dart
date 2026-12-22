import 'dart:async';

import 'package:agent_surface/core.dart';
import 'package:flutter_test/flutter_test.dart';

final class _CustomOfferStep extends AgentStep {
  const _CustomOfferStep({
    required super.id,
    required super.status,
    required super.startedAt,
    super.endedAt,
    required this.offerTitle,
  });

  final String offerTitle;

  @override
  String get displayLabel => offerTitle;

  @override
  _CustomOfferStep markCancelled(DateTime endedAt) {
    if (isTerminal) return this;
    return _CustomOfferStep(
      id: id,
      status: StepStatus.cancelled,
      startedAt: startedAt,
      endedAt: endedAt,
      offerTitle: offerTitle,
    );
  }
}

void main() {
  group('AgentRunController (Layer 0 stress tests)', () {
    test('500 rapid reasoning tokens do NOT trigger structure or status rebuilds', () async {
      var now = DateTime(2026, 12, 21, 10, 0, 0);
      final controller = AgentRunController(clock: () => now);
      addTearDown(controller.dispose);

      var structureCalls = 0;
      var statusCalls = 0;
      var stepCalls = 0;

      controller.addStructureListener(() => structureCalls++);
      controller.addStatusListener(() => statusCalls++);

      controller.startRun();
      final reasoningId = controller.startReasoning(summary: 'Thinking');
      controller.addStepListener(reasoningId, (_) => stepCalls++);

      // Reset counters after initial startRun + startReasoning.
      structureCalls = 0;
      statusCalls = 0;
      stepCalls = 0;

      for (var i = 0; i < 500; i++) {
        controller.appendReasoning('tok$i ');
      }

      expect(structureCalls, 0);
      expect(statusCalls, 0);
      expect(stepCalls, 500);

      final step = controller.state.stepById(reasoningId) as ReasoningStep;
      expect(step.content.startsWith('tok0 tok1 '), isTrue);
      expect(step.content.endsWith('tok499 '), isTrue);

      now = now.add(const Duration(seconds: 4));
      controller.completeRun();

      final finished = controller.state.stepById(reasoningId) as ReasoningStep;
      expect(finished.status, StepStatus.done);
      expect(finished.elapsedAt(now), const Duration(seconds: 4));
    });

    test('smart auto-headline prevents flicker during parallel tool calls', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      controller.startRun();
      expect(controller.state.activeHeadline, 'Working…');

      final t1 = controller.startToolCall(
        name: 'indigo',
        label: 'Checking IndiGo…',
      );
      expect(controller.state.activeHeadline, 'Checking IndiGo…');

      final t2 = controller.startToolCall(
        name: 'akasa',
        label: 'Checking Akasa…',
      );
      expect(controller.state.activeHeadline, 'Running 2 tools…');

      final t3 = controller.startToolCall(
        name: 'air_india',
        label: 'Checking Air India…',
      );
      expect(controller.state.activeHeadline, 'Running 3 tools…');

      // Explicit override wins.
      controller.setHeadline('Comparing 4 flights…');
      expect(controller.state.activeHeadline, 'Comparing 4 flights…');

      // Clearing explicit override restores auto-headline.
      controller.setHeadline(null);
      expect(controller.state.activeHeadline, 'Running 3 tools…');

      controller.finishToolCall(t1);
      expect(controller.state.activeHeadline, 'Running 2 tools…');

      controller.finishToolCall(t2);
      expect(controller.state.activeHeadline, 'Checking Air India…');

      controller.finishToolCall(t3);
      controller.completeRun();
      expect(controller.state.activeHeadline, 'Done');
    });

    test('cancelRun + stale runId guards prevent zombie updates from in-flight futures', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      final completer = Completer<String>();
      final run1 = controller.startRun(headline: 'Run 1');

      final toolFuture = controller.trackTool<String>(
        name: 'slow_api',
        label: 'Calling slow API…',
        action: (progress) async {
          progress.report(progress: 0.3);
          final res = await completer.future;
          progress.report(progress: 0.9, label: 'Should be ignored');
          return res;
        },
      );

      // Cancel mid-flight and even start a brand new run!
      controller.cancelRun(runId: run1);
      expect(controller.state.status, AgentRunStatus.cancelled);
      expect(controller.state.steps.first.status, StepStatus.cancelled);

      final run2 = controller.startRun(headline: 'Run 2');

      // Now complete the old future from run 1.
      completer.complete('late_result');
      await toolFuture;

      // Run 2 must remain completely untouched by Run 1's late completion!
      expect(controller.state.runId, run2);
      expect(controller.state.status, AgentRunStatus.running);
      expect(controller.state.activeHeadline, 'Run 2');
      expect(controller.state.steps, isEmpty);

      // Late manual mutations with run1 must also be ignored.
      controller.appendReasoning('zombie', runId: run1);
      controller.completeRun(runId: run1);
      expect(controller.state.status, AgentRunStatus.running);
      expect(controller.state.steps, isEmpty);
    });

    test('supports custom AgentStep subclasses via addStep and updateStep', () async {
      final now = DateTime(2026, 12, 21, 10, 0, 0);
      final controller = AgentRunController(clock: () => now);
      addTearDown(controller.dispose);

      controller.startRun();
      final custom = _CustomOfferStep(
        id: 'offer_1',
        status: StepStatus.running,
        startedAt: now,
        offerTitle: 'Locking ₹5,420 fare',
      );
      controller.addStep(custom);

      expect(controller.state.activeHeadline, 'Locking ₹5,420 fare');
      expect(controller.state.steps.single, isA<_CustomOfferStep>());

      controller.cancelRun();
      expect(controller.state.steps.single.status, StepStatus.cancelled);
    });

    test('bindEvents applies events, handles rebinding, and catches stream errors', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      final s1 = StreamController<AgentEvent>();
      final s2 = StreamController<AgentEvent>();
      addTearDown(s1.close);
      addTearDown(s2.close);

      controller.bindEvents(s1.stream);
      s1.add(const RunStartedEvent(headline: 'Stream 1'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.activeHeadline, 'Stream 1');

      // Rebind to stream 2 — stream 1 should be cancelled.
      controller.bindEvents(s2.stream);
      s2.add(const ReasoningDeltaEvent('Hello '));
      s2.add(const ReasoningDeltaEvent('world'));
      await Future<void>.delayed(Duration.zero);

      final reasoning = controller.state.steps.single as ReasoningStep;
      expect(reasoning.content, 'Hello world');

      // Error in stream fails the run cleanly with an ErrorStep.
      s2.addError(StateError('Socket dropped'));
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.status, AgentRunStatus.failed);
      expect(controller.state.steps.last, isA<ErrorStep>());
    });

    test('removing listener inside its own callback does not throw ConcurrentModificationError', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      var called = 0;
      late AgentListener listener;
      listener = () {
        called++;
        controller.removeListener(listener);
      };
      controller.addListener(listener);

      controller.startRun();
      controller.completeRun();
      expect(called, 1);
    });

    test('resumeRun preserves completed steps, removes ErrorStep, and keeps runId', () async {
      final controller = AgentRunController();
      addTearDown(controller.dispose);

      // Returns empty string when idle.
      expect(controller.resumeRun(), isEmpty);

      final runId = controller.startRun(runId: 'trace-retry');
      final t1 = controller.startToolCall(name: 'indigo', label: 'IndiGo');
      controller.finishToolCall(t1, result: '₹5,420');
      final t2 = controller.startToolCall(name: 'air_india', label: 'Air India');
      controller.failToolCall(t2, 'timeout');
      controller.failRun('Air India GDS timed out', runId: runId);

      expect(controller.state.status, AgentRunStatus.failed);
      expect(controller.state.steps.whereType<ErrorStep>().length, 1);

      final resumedId = controller.resumeRun(headline: 'Retrying Air India…');
      expect(resumedId, runId);
      expect(controller.state.status, AgentRunStatus.running);
      expect(controller.state.error, isNull);
      expect(controller.state.endedAt, isNull);
      expect(controller.state.activeHeadline, 'Retrying Air India…');
      expect(controller.state.steps.whereType<ErrorStep>(), isEmpty);
      expect(controller.state.steps.length, 2);
      expect(controller.state.steps.first.status, StepStatus.done);

      // Returns empty string while already running.
      expect(controller.resumeRun(), isEmpty);

      controller.completeRun(runId: resumedId);
      // Returns empty string when completed.
      expect(controller.resumeRun(), isEmpty);
    });
  });
}
