---
name: agent_surface
description: Build Flutter agent activity UI with agent_surface v0.1.5. Use when adding streaming reasoning, parallel tool progress, custom steps, or an assistant activity overlay; choose the least-custom layer that meets the product need.
---

# agent_surface

`agent_surface` is a 3-layer Flutter UI and state engine for streaming AI agent
runs (reasoning, tool calls, custom steps, progress, and errors). It does not
call any model or transport. Keep `AgentRunController` as the source of truth;
views observe it rather than duplicating run state. See `llms.txt` for the full
public API signatures.

In the snippets below, `client`, `api`, `useResult`, `agentEvents`,
`startAgain`, and `child` are placeholders for your own app code; each use is
also marked with a comment.

## Layer boundaries (tested in `test/layer_boundaries_test.dart`)

- `package:agent_surface/core.dart`: pure Dart, zero `package:flutter/`
  imports, injectable `AgentClock`.
- `package:agent_surface/headless.dart`: `package:flutter/widgets.dart` only,
  zero Material or Cupertino imports.
- `package:agent_surface/presets.dart`: `package:flutter/widgets.dart` only,
  zero Material or Cupertino imports (custom-painted `CustomPaint` glyphs, no
  icon font required; `AgentSurfaceThemeData.textStyle(inherit: false)` is safe
  above `Scaffold`).
- `package:agent_surface/agent_surface.dart`: convenience barrel re-exporting
  all three libraries.

## Choose a customization level

- Presets: import `package:agent_surface/presets.dart` and use `AssistantHost`
  (or standalone `AssistantPill`, `AgentStepTimeline`, `ReasoningAccordion`).
- Slot overrides: keep `AssistantHost` / `AssistantPill` and override slots
  with `stepBuilder`, `toolSubtitleBuilder`, `pillBuilder`, `sheetBuilder`, or
  `sheetFooterBuilder`.
- Headless: import `package:agent_surface/headless.dart` when the whole
  rendering experience is custom; compose the granular builders below.
- Eject CLI: run `dart run agent_surface:eject <target>` when you need full
  source ownership. Targets: `theme`, `glyphs`, `reasoning`, `timeline`,
  `pill`, `all` (also generates `agent_surface_presets.dart`), and `skill`.
  Transitive preset dependencies are copied automatically and imports are
  rewritten to `package:agent_surface/core.dart` and
  `package:agent_surface/headless.dart`. Default output is `lib/agent_surface`
  (`.agents/skills/agent_surface` for `skill`). Existing files are skipped
  unless `--force` (`-f`) is passed; `--dry-run` previews without writing.

Do not eject source merely to change colors, labels, a footer, or one step
type; use `AgentSurfaceThemeData`, `AgentSurfaceStrings`, and slot builders
first.

## Controller lifecycle

Create one controller for the surface that owns a run and dispose it with the
owning `State` or notifier. `onCancel` fires on `cancelRun()` and when
`startRun()` supersedes an active run — it does not run on `dispose()`,
`reset()`, `completeRun()`, or `failRun()`, so abort any in-flight network or
model requests yourself before calling `dispose()` or `reset()`. Pass the
returned `runId` to asynchronous mutations so stale work cannot update a
superseded run. Preset error and tool tiles render `error.toString()` directly,
so pass user-safe errors to `failRun` and `failToolCall`.

```dart
final controller = AgentRunController(
  reasoningCoalesceInterval: const Duration(milliseconds: 16),
  onCancel: (runId) => client.cancelRun(runId), // client: your request client
);

Future<void> buildCart() async {
  const traceId = 'trace-123'; // or an ID from your backend
  final runId = controller.startRun(runId: traceId);
  controller.startReasoning(summary: 'Planning ingredients for 4', runId: runId);
  controller.appendReasoning('Checking dairy and produce aisles…', runId: runId);
  controller.finishReasoning(runId: runId);

  await controller.trackTool<void>(
    name: 'search_dairy',
    label: 'Checking dairy aisle…',
    runId: runId,
    action: (progress) async {
      progress.report(progress: 0.5, label: 'Adding paneer and butter…');
      final result = await api.search(); // api: your data source
      if (progress.isCancelled) return;
      useResult(result); // apply the result to your app state
    },
  );
  controller.completeRun(headline: 'Cart ready', runId: runId);
}
```

Dispose the controller with its owner:

```dart
@override
void dispose() {
  unawaited(controller.dispose()); // import 'dart:async';
  super.dispose();
}
```

For an event-driven backend, bind a `Stream<AgentEvent>` instead of manually
mirroring each event. `bindEvents` replaces any prior binding and automatically
detaches on `startRun()`, `resumeRun()`, `cancelRun()`, `reset()`,
`applyEvent(RunStartedEvent(...))`, and `dispose()`. If the stream closes while
the run is active, the run completes by default or fails (`STREAM_CLOSED`) when
`failOnUnexpectedClose: true`.

```dart
// agentEvents: your Stream<AgentEvent> from a backend or SDK.
controller.bindEvents(agentEvents, failOnUnexpectedClose: true);
```

## Presets recipe

Put `AssistantHost` (or standalone `AssistantPill`) inside the relevant screen
or app shell. An `AssistantPillController` lets product actions open or
collapse the sheet. `sheetFooterBuilder` receives the current state and
collapse callback; `onRetry` handles recoverable errors (use
`controller.resumeRun(...)` to keep completed steps and remove prior
`ErrorStep` cards, or `controller.startRun(...)` to start fresh).

```dart
Widget buildHost({
  required AgentRunController controller,
  required AssistantPillController pillController,
  required Widget child,
  required VoidCallback startAgain,
}) {
  return AssistantHost(
    controller: controller,
    pillController: pillController,
    theme: AgentSurfaceThemeData.light(
      strings: const AgentSurfaceStrings.english(),
    ),
    sheetFooterBuilder: (context, state, collapse) => TextButton(
      onPressed: () {
        collapse();
        startAgain();
      },
      child: const Text('Try again'),
    ),
    onRetry: startAgain,
    child: child,
  );
}
```

Use `AgentSurfaceStrings(...)` (including `durationFormatter`) to localize
preset labels, duration units, and semantic strings; `AgentSurfaceStrings` does
not localize automatic headlines, so pass `AgentRunController(headlineFormatter: ...)`
alongside it. Use `AgentSurfaceThemeData.light` or `.dark` for tokens,
`pillDecoration` / `sheetDecoration` for custom surfaces, and
`runIndicatorBuilder` / `stepStatusIconBuilder` to replace indicators and
status icons across presets. Pass `toolSubtitleBuilder` for a one-line
`ToolCallStep.result` summary, or `animateEntries: false` when your
`stepBuilder` supplies its own entrance motion. Preset controls are keyboard
focusable and activatable; status changes are not announced as screen-reader
live regions.

## Custom step types

`AgentStep` is immutable. A custom subtype must expose `displayLabel` and
implement `markCancelled` returning a terminal copy (guard with
`if (isTerminal) return this;` so already-finished steps stay untouched).
Insert with `controller.addStep`, update with `controller.updateStep`, and
render via `AssistantHost.stepBuilder` or `AgentStepView<T>.builder`.

Note: `completeRun()` finalizes still-active custom steps by calling
`markCancelled(now)`. Update custom steps to `StepStatus.done` via `updateStep`
before calling `completeRun()`. `AgentRunController` does not transition to
run-level `AgentRunStatus.waitingForUser`; represent paused states on custom
steps with `StepStatus.waitingForUser`.

```dart
final class ApprovalStep extends AgentStep {
  const ApprovalStep({
    required super.id,
    required super.status,
    required super.startedAt,
    super.endedAt,
  });

  @override
  String get displayLabel => 'Waiting for approval';

  @override
  ApprovalStep markCancelled(DateTime endedAt) {
    if (isTerminal) return this;
    return ApprovalStep(
      id: id,
      status: StepStatus.cancelled,
      startedAt: startedAt,
      endedAt: endedAt,
    );
  }
}
```

## Headless builders

Wrap a custom view in `AgentRunScope(controller: controller, child: ...)`, or
pass `controller:` directly. These builders subscribe at narrow granularity:

- `AgentStatus.builder`: run status and headline, with optional elapsed ticking
  (`liveElapsed: true`).
- `AgentTimeline.builder`: structural step changes; keep token rendering out of
  this builder unless `rebuildOnStepUpdates: true` is required.
- `ReasoningStream.builder`: one `ReasoningStep` with expansion and elapsed UI.
- `ToolCall.builder`: one `ToolCallStep` with progress and elapsed UI.
- `AgentStepView<T>.builder`: one typed custom step by `stepId`.

Always pass `key: ValueKey(step.id)` on step widgets inside
`AgentTimeline.builder` so per-step state (expansion, timers) stays bound to
the right step across structural changes:

```dart
Widget buildTimeline(AgentRunController controller) {
  return AgentRunScope(
    controller: controller,
    child: AgentTimeline.builder(
      builder: (context, state, steps) => Column(
        children: [
          for (final step in steps)
            if (step is ReasoningStep)
              ReasoningStream.builder(
                key: ValueKey(step.id),
                step: step,
                builder: (context, reasoning, ui) => GestureDetector(
                  onTap: ui.toggle,
                  child: Text(
                    ui.isExpanded
                        ? reasoning.content
                        : 'Thought for ${ui.formattedElapsed}',
                  ),
                ),
              )
            else if (step is ToolCallStep)
              ToolCall.builder(
                key: ValueKey(step.id),
                step: step,
                builder: (context, tool, elapsed) => Text(tool.label),
              ),
        ],
      ),
    ),
  );
}
```

## Placement and gotchas

- `AssistantPill` wraps its own overlay subtree in `PopScope`, and adds
  `BackButtonListener` when an ancestor `Router` provides a
  `backButtonDispatcher` — so both standalone `AssistantPill` and
  `AssistantHost` intercept system Back when mounted inside a route or `Router`
  shell.
- With `MaterialApp.builder` and Navigator 1.0, the host stays mounted across
  pushed routes with no enclosing `ModalRoute` or ancestor `Router`, so system
  Back is not intercepted. Users collapse the sheet via scrim tap, drag down,
  or the collapse button.
- Use `reasoningCoalesceInterval` for high-token-rate streams; do not rebuild a
  whole timeline for every delta.
- Always pass the active `runId` to late async mutations, and check
  `progress.isCancelled` after awaited tool work before applying side effects.
- If you retry a failed tool after `resumeRun()`, pass the failed tool's `id`
  to `startToolCall(id: ...)` to replace it in place without leaving a
  duplicate or stale failed step in the timeline.
- Never mutate `AgentStep` instances in place or create a controller in
  `build`; start, resume, cancel, complete, fail, or reset through the
  controller.
- Ejected preset files are yours to edit, but retain their
  `package:agent_surface/core.dart` and `package:agent_surface/headless.dart`
  imports unless deliberately replacing those libraries too.
