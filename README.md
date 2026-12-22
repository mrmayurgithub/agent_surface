# agent_surface

Flutter widgets and a Dart controller for showing streaming AI agent runs: reasoning, parallel tool calls, custom steps, progress, and errors.

<p align="center">
  <a href="https://pub.dev/packages/agent_surface"><img src="https://img.shields.io/pub/v/agent_surface.svg" alt="pub package" /></a>
  <a href="https://github.com/mrmayurgithub/agent_surface/actions/workflows/ci.yml"><img src="https://github.com/mrmayurgithub/agent_surface/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <img src="https://img.shields.io/badge/platform-flutter-blue.svg" alt="Platform Flutter" />
  <a href="https://github.com/mrmayurgithub/agent_surface/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-green.svg" alt="MIT License" /></a>
</p>

## Table of contents

- [About](#about)
- [Getting started](#getting-started)
- [Usage](#usage)
- [Ejecting preset source](#ejecting-preset-source)
- [Scope and docs](#scope-and-docs)
- [Bugs or requests](#bugs-or-requests)
- [License](#license)

## About

`agent_surface` renders active agent runs from events you push from any model, SDK, or backend. It is split into three libraries: a Dart-only controller (`core.dart`), unstyled builders (`headless.dart`), and ready-to-use widgets (`presets.dart`) built on `package:flutter/widgets.dart` with no Material or Cupertino imports.

<p align="center">
  <img src="https://raw.githubusercontent.com/mrmayurgithub/agent_surface/main/doc/assets/agent_surface_hero.gif" alt="agent_surface streaming run demo" width="680" />
</p>

## Getting started

Add the package:

```sh
flutter pub add agent_surface
```

Wrap a screen or app shell in `AssistantHost` and drive `AgentRunController`:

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
    final runId = _controller.startRun();
    _controller.startReasoning(summary: 'Planning ingredients', runId: runId);
    _controller.appendReasoning('Checking dairy and produce…', runId: runId);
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

## Usage

### Libraries

| Import | Dependencies | Exports |
| :--- | :--- | :--- |
| `package:agent_surface/core.dart` | Dart-only (no `flutter/` imports; package requires Flutter) | `AgentRunController`, `AgentStep`, sealed `AgentEvent`, `AgentClock` |
| `package:agent_surface/headless.dart` | `flutter/widgets.dart` (re-exports `core.dart`) | `AgentRunScope`, `AgentTimeline`, `AgentStatus`, `ReasoningStream`, `ToolCall`, `AgentStepView` |
| `package:agent_surface/presets.dart` | `flutter/widgets.dart` (re-exports `headless.dart`) | `AssistantHost`, `AssistantPill`, `AgentStepTimeline`, `ReasoningAccordion`, `AgentSurfaceTheme`, custom-painted glyphs |

`package:agent_surface/agent_surface.dart` exports all three.

One `AgentRunController` drives three levels of UI control:

- **1. Presets (`presets.dart`):** Drop in `AssistantHost` for a ready-made floating pill, expandable bottom sheet, thinking accordion, and tool rows.
- **2. Custom steps (`stepBuilder`):** Keep the preset pill, sheet, and animations, and replace only specific step cards with your own widgets.
- **3. Headless (`headless.dart`):** Skip the pill and sheet completely; use `AgentStatus`, `AgentTimeline`, `ReasoningStream`, and `ToolCall` builders to draw your own layout.

![Presets, Custom steps, and Headless layers rendering the same run](https://raw.githubusercontent.com/mrmayurgithub/agent_surface/main/doc/assets/layers_overview.png)

### Streaming with `AgentEvent`

For event-driven backends or SDK streams, bind a `Stream<AgentEvent>` directly:

```dart
final events = Stream<AgentEvent>.fromIterable(const <AgentEvent>[
  RunStartedEvent(),
  ReasoningDeltaEvent('Checking dairy and produce…'),
  ToolCallStartedEvent(id: 'dairy', name: 'search_dairy', label: 'Checking dairy…'),
  ToolCallFinishedEvent('dairy', result: 'Paneer 400 g'),
  RunCompletedEvent(headline: 'Cart ready'),
]);

controller.bindEvents(events, failOnUnexpectedClose: true);
```

### Key patterns

- **Granular rebuilds:** Subscribe separately to structure, status, or a single step (`addStepListener`). Set `reasoningCoalesceInterval` to batch fast token streams and call `flushReasoning()` to publish immediately.
- **Event streams:** `bindEvents` isolates events by generation and finalizes the run on EOF (`failOnUnexpectedClose: true` fails with `STREAM_CLOSED`).
- **Cancellation, errors, and retry:** Pass `runId` to ignore stale async updates and call `resumeRun()` to retry failed or cancelled runs in place. `onCancel` fires on `cancelRun()` and superseding `startRun()`, not on `dispose()`, `reset()`, `completeRun()`, or `failRun()`, so abort in-flight requests yourself before `dispose()` or `reset()`. Presets display `error.toString()` to end users, so pass user-safe errors to `failRun` and `failToolCall`.
- **Customization and localization:** Configure `AgentSurfaceThemeData` and `AgentSurfaceStrings` (pair with `AgentRunController(headlineFormatter: ...)` to localize automatic headlines), override preset slots (`stepBuilder`, `toolSubtitleBuilder`, `pillBuilder`, `sheetBuilder`, `sheetFooterBuilder`), subclass `AgentStep` (custom steps can use `StepStatus.waitingForUser`; `AgentRunController` does not set run-level `AgentRunStatus.waitingForUser`), or compose directly with `headless.dart`.
- **Large runs and scrolling:** `AssistantPill` and `AssistantHost` window the expanded sheet to the latest 20 steps by default (`maxVisibleSteps`, `visibleStepIncrement`) with a "Show earlier steps" control. The sheet opens at the latest step, follows content growth while pinned to the bottom, and stops following without shifting visible steps when the user scrolls up.
- **Platform behavior:** Handles Reduce Motion, pauses elapsed timers under `TickerMode`, makes preset controls keyboard focusable and activatable, sets modal `FocusScope` and `BlockSemantics`, supports RTL and keyboard insets, and wraps `AssistantPill` in `PopScope` and `BackButtonListener`. Status changes are not announced as screen-reader live regions.

## Ejecting preset source

Copy any preset (and its transitive files) or `SKILL.md` into your repo to edit directly:

```sh
dart run agent_surface:eject list
dart run agent_surface:eject pill        # default: lib/agent_surface
dart run agent_surface:eject all         # adds agent_surface_presets.dart barrel
dart run agent_surface:eject skill       # default: .agents/skills/agent_surface
```

Supports `--out <dir>`, `--force`, and `--dry-run`.

## Scope and docs

`agent_surface` does not call LLMs directly and does not yet include provider adapters, approval prompts, or chat history.

- [API documentation](https://pub.dev/documentation/agent_surface/latest/)
- [SKILL.md](https://github.com/mrmayurgithub/agent_surface/blob/main/SKILL.md) — guide for coding agents
- [llms.txt](https://github.com/mrmayurgithub/agent_surface/blob/main/llms.txt) — full public API reference
- [Example app](https://github.com/mrmayurgithub/agent_surface/tree/main/example) — Basket grocery demo (`Presets`, `Custom steps`, `Headless`, `Stress test`)

## Bugs or requests

If you hit a bug or want to request a feature, open an issue on [GitHub Issues](https://github.com/mrmayurgithub/agent_surface/issues).

## License

MIT License — see [LICENSE](https://github.com/mrmayurgithub/agent_surface/blob/main/LICENSE).
