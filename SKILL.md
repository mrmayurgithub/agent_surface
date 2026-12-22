---
name: agent_surface
description: Build Flutter agent activity experiences with agent_surface v0.1.0. Use when adding streaming reasoning, tool progress, or an assistant activity surface; choose the least-custom option that meets the product need.
---

# agent_surface

`agent_surface` shows what an AI agent is doing: streamed reasoning, tool calls,
progress and errors. It does not call any model. Keep the `AgentRunController`
as the source of truth; views observe it rather than duplicating run state.

In the snippets below, `client`, `api`, `useResult`, `agentEvents`,
`startAgain`, and `child` are placeholders for your own app code; each use is
also marked with a comment.

## Choose a customization level

- Presets: import `package:agent_surface/presets.dart` and use `AssistantHost`
  for the complete floating activity UI.
- Slot overrides: keep `AssistantHost`, then override individual slots with
  `stepBuilder`, `toolSubtitleBuilder`, `pillBuilder`, `sheetBuilder`, or
  `sheetFooterBuilder`.
- Headless: import `package:agent_surface/headless.dart` when the whole
  rendering experience is custom; compose the builders listed below. This
  library does not import Material or Cupertino.
- Copy preset source: run `dart run agent_surface:eject pill --out lib/agent_surface`
  (or `all`) to copy preset source into your app. Existing files are not
  overwritten unless `--force` is supplied.

Do not copy preset source merely to change colors, labels, a footer, or one
step type; use `AgentSurfaceThemeData`, `AgentSurfaceStrings`, and slot builders
first.

## Controller lifecycle

Create one controller for the surface that owns a run and dispose it with the
owning `State` or notifier. `onCancel` should abort the matching network or
model request. Pass the returned `runId` to asynchronous mutations so stale work
cannot update a superseded run.

```dart
final controller = AgentRunController(
  reasoningCoalesceInterval: const Duration(milliseconds: 16),
  onCancel: (runId) => client.cancelRun(runId), // client: your request client
);

Future<void> buildCart() async {
  const traceId = 'trace-123'; // or an ID from your backend
  final runId = controller.startRun(
    runId: traceId,
    headline: 'Building grocery cart…',
  );
  controller.appendReasoning('Planning ingredients for 4…', runId: runId);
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

For an event-driven backend, bind one `Stream<AgentEvent>` instead of manually
mirroring each event. `bindEvents` replaces any prior binding and automatically
detaches on `startRun`, `cancelRun`, `reset`, and disposal. If the stream closes
while the run is active, the run completes by default or fails when
`failOnUnexpectedClose` is `true`.

```dart
// agentEvents: your Stream<AgentEvent> from a backend or SDK.
controller.bindEvents(agentEvents, failOnUnexpectedClose: true);
```

## Presets recipe

Put `AssistantHost` inside the relevant screen or app shell. An
`AssistantPillController` lets product actions open or collapse the sheet.
`sheetFooterBuilder` receives the current state and collapse callback; `onRetry`
belongs to recoverable error handling (use `controller.resumeRun(...)` to keep
completed steps and remove prior `ErrorStep` cards, or `controller.startRun(...)`
to start a fresh run).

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

Use `AgentSurfaceStrings(...)` (including `durationFormatter`) to localize labels,
duration units, and semantic strings; use `AgentSurfaceThemeData.light` or
`.dark` for tokens, `pillDecoration` and `sheetDecoration` for custom surfaces,
and `runIndicatorBuilder` or `stepStatusIconBuilder` to replace indicators and
status icons across presets without overriding whole widgets. Pass
`toolSubtitleBuilder` to show a one-line `ToolCallStep.result` summary, or
`animateEntries: false` when your `stepBuilder` supplies its own entrance
motion.

## Custom step types

`AgentStep` is immutable. A custom subtype must expose `displayLabel` and make
`markCancelled` return a terminal copy. Insert it with `controller.addStep` and
render it in `AssistantHost.stepBuilder` or `AgentStepView.builder`.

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
  ApprovalStep markCancelled(DateTime endedAt) => ApprovalStep(
    id: id,
    status: StepStatus.cancelled,
    startedAt: startedAt,
    endedAt: endedAt,
  );
}
```

## Headless builders

Wrap a custom view in `AgentRunScope(controller: controller, child: ...)`, or
pass `controller:` directly. These builders subscribe at narrow granularity:

- `AgentStatus.builder`: run status and headline, with elapsed duration when
  requested.
- `AgentTimeline.builder`: structural step changes; keep token rendering out of
  this builder unless `rebuildOnStepUpdates: true` is required.
- `ReasoningStream.builder`: one `ReasoningStep` with expansion and elapsed UI.
- `ToolCall.builder`: one `ToolCallStep` with progress and elapsed UI.
- `AgentStepView<T>.builder`: one typed custom step by `stepId`.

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
                step: step,
                builder: (context, reasoning, ui) => GestureDetector(
                  onTap: ui.toggle,
                  child: Text(
                    ui.isExpanded ? reasoning.content : 'Thought for ${ui.formattedElapsed}',
                  ),
                ),
              )
            else if (step is ToolCallStep)
              ToolCall.builder(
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

- Inside a route or `Router` shell, `AssistantHost` wraps its subtree in
  `PopScope`, and adds `BackButtonListener` when an ancestor `Router` provides
  a `backButtonDispatcher`.
- With `MaterialApp.builder` and Navigator 1.0, the host stays mounted across
  pushed routes with no enclosing `ModalRoute` or ancestor `Router`, so system
  Back is not intercepted. Users collapse the sheet with a scrim tap, drag
  down, or the collapse button.
- Use `reasoningCoalesceInterval` for high-token-rate streams; do not rebuild a
  whole timeline for every delta.
- Always use the active `runId` for late async work, and check
  `progress.isCancelled` after awaited tool work before applying side effects.
- Never mutate `AgentStep` instances in place or create a controller in
  `build`; start, cancel, complete, fail, or reset through the controller.
- Copied preset files are yours to edit, but retain their
  `package:agent_surface/core.dart` and `package:agent_surface/headless.dart`
  imports unless deliberately replacing those libraries too.
