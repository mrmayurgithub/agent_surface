---
name: agent_surface
description: Build Flutter agent activity experiences with agent_surface v0.1.0. Use when adding streaming reasoning, tool progress, or an assistant activity surface; choose the least-custom layer that meets the product need.
---

# agent_surface

`agent_surface` is a three-layer Flutter UI kit. Keep the `AgentRunController` as
the source of truth; views observe it rather than duplicating run state.

## Choose a layer

- **Layer 2 drop-in:** import `package:agent_surface/presets.dart` and use
  `AssistantHost` for the complete floating activity UI.
- **Partial ejection:** keep `AssistantHost`, then customize individual slots
  with `stepBuilder`, `pillBuilder`, `sheetBuilder`, or `sheetFooterBuilder`.
- **Full source ownership:** run `dart run agent_surface:eject pill --out lib/agent_surface`
  (or `all`) to copy live preset source. Existing files are not overwritten
  unless `--force` is supplied.
- **Layer 1 headless:** import `package:agent_surface/headless.dart` when the whole
  rendering experience is custom; compose the granular builders below.

Do not use full ejection merely to change colors, labels, a footer, or one
step type; use `AgentSurfaceThemeData`, `AgentSurfaceStrings`, and slot builders first.

## Controller lifecycle

Create one controller for the surface that owns a run and dispose it with the
owning `State`/notifier. `onCancel` should abort the matching network or model
request. Pass the returned `runId` to asynchronous mutations so stale work
cannot update a superseded run.

```dart
final controller = AgentRunController(
  reasoningCoalesceInterval: const Duration(milliseconds: 16),
  onCancel: (runId) => client.cancelRun(runId),
);

Future<void> search() async {
  final runId = controller.startRun(
    runId: traceId,
    headline: 'Comparing flights…',
  );
  controller.appendReasoning('Checking direct routes…', runId: runId);
  await controller.trackTool<void>(
    name: 'search_flights',
    label: 'Checking fares…',
    runId: runId,
    action: (progress) async {
      progress.report(progress: 0.5, label: 'Comparing fares…');
      final result = await api.search();
      if (progress.isCancelled) return;
      useResult(result);
    },
  );
  controller.completeRun(headline: 'Best match found', runId: runId);
}

@override
void dispose() {
  unawaited(controller.dispose());
  super.dispose();
}
```

For an event-driven backend, bind one `Stream<AgentEvent>` instead of manually
mirroring each event. `bindEvents` replaces any prior binding and automatically
detaches on `startRun`, `cancelRun`, `reset`, and disposal.

```dart
controller.bindEvents(agentEvents, failOnUnexpectedClose: true);
```

## Layer 2 recipe

Put `AssistantHost` inside the relevant screen or app shell. An
`AssistantPillController` lets product actions open or collapse the sheet.
`sheetFooterBuilder` receives the current state and collapse callback; `onRetry`
belongs to recoverable error handling.

```dart
final pill = AssistantPillController();

AssistantHost(
  controller: controller,
  pillController: pill,
  theme: AgentSurfaceThemeData.light(
    strings: const AgentSurfaceStrings.english(),
  ),
  sheetFooterBuilder: (context, state, collapse) => TextButton(
    onPressed: () { collapse(); startAgain(); },
    child: const Text('Try again'),
  ),
  onRetry: startAgain,
  child: child,
)
```

Use `AgentSurfaceStrings(...)` (including `durationFormatter`) to localize labels,
duration units, and semantic strings; use `AgentSurfaceThemeData.light` / `.dark` for
tokens, `pillDecoration` / `sheetDecoration` for custom surfaces, and
`runIndicatorBuilder` / `stepStatusIconBuilder` to drop in external animations
(Rive, Lottie, custom spinners) across presets without ejecting whole widgets.
Pass `toolSubtitleBuilder` to show 1-line `ToolCallStep.result` summaries, or
`animateEntries: false` when bringing your own entrance motion (e.g.
`flutter_animate`) in `stepBuilder`.

## Custom step types

`AgentStep` is immutable. A custom subtype must expose `displayLabel` and make
`markCancelled` return a terminal copy. Insert it with `controller.addStep` and
render it in `AssistantHost.stepBuilder` or `AgentStepView`.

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

## Layer 1 headless builders

Wrap a custom view in `AgentRunScope(controller: controller, child: ...)`, or
pass `controller:` directly. These builders subscribe at the narrowest useful
granularity:

- `AgentStatus.builder`: run status/headline and optional live elapsed time.
- `AgentTimeline.builder`: structural step changes; keep token rendering out
  of this builder unless `rebuildOnStepUpdates: true` is truly required.
- `ReasoningStream.builder`: one `ReasoningStep` with expansion and elapsed UI.
- `ToolCall.builder`: one `ToolCallStep` with progress and elapsed UI.
- `AgentStepView<T>.builder`: one typed custom step by `stepId`.

```dart
AgentTimeline.builder(
  builder: (context, state, steps) => Column(
    children: [
      for (final step in steps)
        if (step is ReasoningStep)
          ReasoningStream.builder(
            step: step,
            builder: (context, step, ui) => Text(step.content),
          )
        else if (step is ToolCallStep)
          ToolCall.builder(
            step: step,
            builder: (context, step, elapsed) => Text(step.label),
          ),
    ],
  ),
)
```

## Placement and gotchas

- With `GoRouter`, place `AssistantHost` in the relevant `ShellRoute`/route so
  Back collapses the sheet before navigation. With Navigator 1.0, an
  app-level `MaterialApp.builder` host persists across routes, but Back
  interception requires an enclosing `ModalRoute`.
- Use `reasoningCoalesceInterval` for high-token-rate streams; do not rebuild a
  whole timeline for every delta.
- Always use the active `runId` for late async work, and check
  `progress.isCancelled` after awaited tool work before applying side effects.
- Never mutate `AgentStep` instances in place or create a controller in
  `build`; start, cancel, complete, fail, or reset through the controller.
- Ejected files are yours to edit, but retain their `package:agent_surface/core.dart`
  and `package:agent_surface/headless.dart` imports unless deliberately replacing
  those layers too.
