# agent_surface

A backend- and SDK-agnostic, 3-layer Flutter UI and state engine for streaming AI agent runs: chain-of-thought reasoning, parallel tool calls, custom domain steps, progress, and error recovery.

<p align="center">
  <img src="doc/assets/agent_surface_showcase.gif" alt="agent_surface Basket grocery demo" width="300" />
</p>

| Floating pill over shop | Custom steps via `stepBuilder` | Custom headless workspace |
| :---: | :---: | :---: |
| <img src="doc/assets/assistant_pill.png" alt="AssistantPill hovering over the Basket shop" width="210" /> | <img src="doc/assets/custom_steps.png" alt="Custom aisle tool cards and substitution step inside the sheet" width="210" /> | <img src="doc/assets/headless_studio.png" alt="Headless workspace built on AgentRunController builders" width="210" /> |

## Architecture and 3 layers

Every layer boundary is enforced by [`test/layer_boundaries_test.dart`](test/layer_boundaries_test.dart):

| Library | Imports | What it provides |
| :--- | :--- | :--- |
| `package:agent_surface/core.dart` | Pure Dart, zero `package:flutter/` imports | `AgentRunController`, `AgentRunState`, immutable `AgentStep` hierarchy, sealed `AgentEvent` protocol, injectable `AgentClock` |
| `package:agent_surface/headless.dart` | `package:flutter/widgets.dart` only (zero Material/Cupertino) | `AgentRunScope`, `AgentTimeline.builder`, `AgentStatus.builder`, `ReasoningStream.builder`, `ToolCall.builder`, `AgentStepView.builder`, `formatAgentDuration` |
| `package:agent_surface/presets.dart` | `package:flutter/widgets.dart` only (zero Material/Cupertino) | `AssistantHost`, `AssistantPill`, `AssistantPillController`, `AgentStepTimeline`, `ReasoningAccordion`, `AgentSurfaceTheme`, `AgentSurfaceThemeData`, `AgentSurfaceStrings`, custom-painted `CustomPaint` glyphs (no icon font required; `textStyle(inherit: false)` is safe above `Scaffold`) |
| `package:agent_surface/agent_surface.dart` | Convenience barrel | Re-exports `core.dart`, `headless.dart`, and `presets.dart` |

Need full source ownership of the presets? Use the [`eject` CLI](#eject-cli-dart-run-agent_surfaceeject) to copy preset files directly into your app.

## Install

`agent_surface` is not yet published on pub.dev. Add it as a git dependency:

```yaml
dependencies:
  agent_surface:
    git:
      url: https://github.com/mrmayurgithub/agent_surface.git
```

## Quick start

```dart
import 'dart:async';
import 'package:agent_surface/presets.dart';
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: Demo()));

class Demo extends StatefulWidget {
  const Demo({super.key});
  @override
  State<Demo> createState() => _DemoState();
}

class _DemoState extends State<Demo> {
  final _controller = AgentRunController();

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _run() async {
    // Omitting `headline` lets the controller derive live headlines from active steps.
    final runId = _controller.startRun();
    _controller.startReasoning(summary: 'Planning ingredients for 4', runId: runId);
    _controller.appendReasoning('Checking dairy and produce aisles…', runId: runId);
    _controller.finishReasoning(runId: runId);

    await _controller.trackTool<String>(
      name: 'search_dairy',
      label: 'Checking dairy aisle…',
      runId: runId,
      action: (progress) async {
        progress.report(progress: 0.5, label: 'Adding paneer and butter…');
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (progress.isCancelled) return '';
        return 'Paneer 400 g, Butter 100 g';
      },
    );

    _controller.completeRun(headline: 'Cart ready: 2 items · ₹242', runId: runId);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AssistantHost(
      controller: _controller,
      child: Center(
        child: FilledButton(
          onPressed: _run,
          child: const Text('Build cart'),
        ),
      ),
    ),
  );
}
```

If you set an explicit opening headline on `startRun(headline: ...)`, call `_controller.setHeadline(null, runId: runId)` whenever you want automatic derivation from active steps to take over again.

## Event-driven streaming (`bindEvents` and sealed `AgentEvent`)

Instead of calling controller methods imperatively, bind a `Stream<AgentEvent>` directly:

```dart
controller.bindEvents(events, failOnUnexpectedClose: true);
```

- **14-variant sealed protocol:** `RunStartedEvent`, `HeadlineUpdatedEvent`, `ReasoningStartedEvent`, `ReasoningDeltaEvent`, `ReasoningFinishedEvent`, `ToolCallStartedEvent`, `ToolCallUpdatedEvent`, `ToolCallFinishedEvent`, `ToolCallFailedEvent`, `StepAddedEvent`, `StepUpdatedEvent`, `RunCompletedEvent`, `RunFailedEvent`, and `RunCancelledEvent`.
- **Run-scoped generation isolation:** Each `bindEvents` call increments an internal generation token and cancels any prior binding. Calling `startRun()`, `resumeRun()`, `cancelRun()`, `reset()`, `applyEvent(RunStartedEvent(...))`, or `dispose()` automatically detaches the active stream so late events from a superseded run cannot resurrect or corrupt a newer run.
- **EOF safety:** If the stream closes while the run is still active without a terminal event, the controller automatically completes the run (`failOnUnexpectedClose: false`, default) or fails it with code `STREAM_CLOSED` (`failOnUnexpectedClose: true`).

## Streaming performance

`AgentRunController` exposes four separate listener channels so high-frequency reasoning deltas do not rebuild surrounding UI:

- `addListener` — notified on every state transition.
- `addStructureListener` — notified only when a run starts or resets, a step is added, `resumeRun()` removes error steps, or a step changes runtime type (observed by `AgentTimeline.builder`).
- `addStatusListener` — notified only when run `status`, `activeHeadline`, timestamps, or `error` change (observed by `AgentStatus.builder`).
- `addStepListener(stepId, ...)` — notified only when the matching step updates (observed by `ReasoningStream.builder`, `ToolCall.builder`, and `AgentStepView.builder`).

For high-token-rate streams, set `reasoningCoalesceInterval: const Duration(milliseconds: 16)` on `AgentRunController` to batch deltas (~60Hz) into bounded immutable snapshots, and call `flushReasoning()` whenever you need buffered text published immediately.

## Concurrency, cancellation, and recovery

- **Trace correlation and run-ID guards:** Pass an explicit `startRun(runId: traceId)` (or use the generated ID) and forward `runId` to async mutations. Late updates targeting a cancelled or superseded run are ignored.
- **Pre-validated tool tracking:** `trackTool` checks disposal and active `runId` *before* invoking `action` (throwing `AgentRunInactiveException` if inactive), then exposes `progress.report(...)` and cooperative `progress.isCancelled`.
- **External abort hook:** `AgentRunController(onCancel: (runId) => ...)` fires when `cancelRun()` cancels an active run or when `startRun()` supersedes an active run.
- **In-place retry:** `resumeRun(headline: ..., removeErrorSteps: true)` resumes a `failed` or `cancelled` run with the same `runId`, clears `error` and `endedAt`, removes prior `ErrorStep` cards, and keeps completed steps intact. Passing the failed tool's `id` to `startToolCall(id: ...)` replaces that step in place without duplicates.

## Custom steps and customization

Choose the level of customization you need:

1. **Theme, strings, and indicator hooks:** Pass `AgentSurfaceThemeData.light(...)` or `.dark(...)` (or omit `theme` to follow `MediaQuery.platformBrightnessOf`) with `AgentSurfaceStrings` (labels, plurals, semantics, `durationFormatter`), `pillDecoration` / `sheetDecoration`, `runIndicatorBuilder`, and `stepStatusIconBuilder`.
2. **Slot overrides on presets:** Keep `AssistantHost` or standalone `AssistantPill`, `AgentStepTimeline`, `ReasoningAccordion`, and `AssistantPillController`, and override only the parts you need via `stepBuilder`, `toolSubtitleBuilder`, `pillBuilder`, `sheetBuilder`, `sheetFooterBuilder`, `headerBuilder`, or `contentBuilder`.
3. **Custom `AgentStep` subclasses:** Subclass `AgentStep` (implementing `displayLabel` and `markCancelled`), insert with `addStep`/`updateStep`, and render via `stepBuilder` or `AgentStepView<T>.builder`.
4. **Headless composition:** Import `package:agent_surface/headless.dart` and compose `AgentRunScope`, `AgentStatus.builder`, `AgentTimeline.builder`, `ReasoningStream.builder`, `ToolCall.builder`, and `AgentStepView.builder` with your own widgets.

## Accessibility, motion, and layout

- **Reduce Motion:** `AssistantPill`, `AgentStepTimeline`, `ReasoningAccordion`, and `AgentPulseDot` read `MediaQuery.maybeDisableAnimationsOf(context)` and collapse animation durations to `Duration.zero` / static states when enabled.
- **Timer pausing:** `AgentStatus`, `ReasoningStream`, and `ToolCall` stop their elapsed timers while `TickerMode.valuesOf(context).enabled` is `false`; `AssistantPill` wraps hidden pill and sheet subtrees in `TickerMode(enabled: false)`.
- **Modal semantics and touch targets:** The expanded sheet uses `FocusScope`, `BlockSemantics`, `Semantics(scopesRoute: true, namesRoute: true)`, and 44×44 touch targets on icon actions; durations use tabular figures (`FontFeature.tabularFigures()`); preset padding and alignment use directional insets for RTL; pill and sheet spacing account for `MediaQuery.padding` and `viewInsets.bottom` keyboard insets.

## Placement and the back button

- `AssistantPill` wraps its own overlay subtree in `PopScope`, and adds `BackButtonListener` when an ancestor `Router` provides a `backButtonDispatcher` — so both standalone `AssistantPill` and `AssistantHost` handle system Back when mounted inside a route or `Router` shell.
- When `AssistantHost` sits in `MaterialApp.builder` with Navigator 1.0, the pill stays mounted across pushed routes and has no enclosing `ModalRoute` or ancestor `Router`, so system Back is not intercepted there.
- Users can always collapse the expanded sheet via scrim tap, vertical drag down, or the collapse button.

## Eject CLI (`dart run agent_surface:eject`)

Copy preset source or `SKILL.md` directly into your repository:

```sh
dart run agent_surface:eject list
dart run agent_surface:eject pill --out lib/agent_surface
dart run agent_surface:eject all
dart run agent_surface:eject skill
```

- **Targets (7):** `theme`, `glyphs`, `reasoning`, `timeline`, `pill`, `all`, `skill`.
- **Dependency resolution and rewriting:** Each target copies its transitive preset files, rewrites internal `core.dart`/`headless.dart` imports to `package:agent_surface/...`, keeps sibling preset imports local, and writes an `agent_surface_presets.dart` barrel for `all`.
- **Defaults and flags:** Defaults to `--out lib/agent_surface` for presets and `--out .agents/skills/agent_surface` for `skill`. Existing files are skipped unless `--force` (`-f`) is passed; `--dry-run` previews planned writes without touching disk.

## Scope (v0.1.0)

`agent_surface` manages in-memory state and UI for an active agent run. It does not call any LLM or transport directly — you push updates from your own backend or SDK. Built-in provider stream adapters, human-in-the-loop approval prompts, chat message history, and persistence are not included in `0.1.0`.

## More

- [SKILL.md](SKILL.md) — adoption guide and gotchas for coding agents (`dart run agent_surface:eject skill`).
- [llms.txt](llms.txt) — concise public API reference for LLMs and code generators.
- [example/README.md](example/README.md) — Basket grocery cart example app across `Presets`, `Custom steps`, `Headless`, and `Stress test` modes (`cd example && flutter run`).
