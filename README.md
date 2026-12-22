# agent_surface

Flutter widgets and a pure-Dart controller for streaming AI agent runs: reasoning, parallel tool calls, custom steps, progress, and error recovery. Works with any model, SDK, or backend.

<p align="center">
  <img src="https://raw.githubusercontent.com/mrmayurgithub/agent_surface/main/doc/assets/agent_surface_showcase.gif" alt="agent_surface Basket grocery demo" width="280" />
</p>

| Floating pill | Custom steps (`stepBuilder`) | Headless builders |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/mrmayurgithub/agent_surface/main/doc/assets/assistant_pill.png" alt="AssistantPill over Basket shop" width="190" /> | <img src="https://raw.githubusercontent.com/mrmayurgithub/agent_surface/main/doc/assets/custom_steps.png" alt="Custom aisle tool cards and substitution step" width="190" /> | <img src="https://raw.githubusercontent.com/mrmayurgithub/agent_surface/main/doc/assets/headless_studio.png" alt="Headless grocery workspace" width="190" /> |

## Install

```sh
flutter pub add agent_surface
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

## 3 layers

| Import | Dependencies | Use for |
| :--- | :--- | :--- |
| `package:agent_surface/core.dart` | Pure Dart (zero `flutter/` imports) | `AgentRunController`, `AgentStep`, sealed `AgentEvent`, `AgentClock` |
| `package:agent_surface/headless.dart` | `flutter/widgets.dart` only | `AgentRunScope`, `AgentTimeline`, `AgentStatus`, `ReasoningStream`, `ToolCall`, `AgentStepView` |
| `package:agent_surface/presets.dart` | `flutter/widgets.dart` only | `AssistantHost`, `AssistantPill`, `AgentStepTimeline`, `ReasoningAccordion`, `AgentSurfaceTheme`, custom-painted glyphs |

`package:agent_surface/agent_surface.dart` re-exports all three.

## Key capabilities

- **Granular rebuilds:** Separate listeners for structure, status, and individual steps (`addStepListener`), plus optional `reasoningCoalesceInterval` batching and `flushReasoning()`.
- **Event streams:** `controller.bindEvents(stream, failOnUnexpectedClose: true)` consumes a 14-variant sealed `AgentEvent` protocol with generation isolation and automatic EOF finalization.
- **Cancellation & recovery:** `runId` guards drop stale updates, `trackTool` validates active runs before running `action`, `onCancel` hooks into external abort tokens, and `resumeRun()` retries failed runs in place.
- **Customization:** Theme tokens and strings (`AgentSurfaceThemeData`, `AgentSurfaceStrings`), slot overrides (`stepBuilder`, `toolSubtitleBuilder`, `pillBuilder`, `sheetBuilder`, `sheetFooterBuilder`), custom `AgentStep` subclasses, or full headless composition.
- **Platform details:** Reduce Motion (`MediaQuery.maybeDisableAnimationsOf`), `TickerMode` timer pausing, modal `FocusScope`/`BlockSemantics`, RTL padding, keyboard clearance, and `PopScope`/`BackButtonListener` on `AssistantPill`.

## Eject preset source

Copy any preset (and its transitive files) or `SKILL.md` directly into your app:

```sh
dart run agent_surface:eject list
dart run agent_surface:eject pill        # default: lib/agent_surface
dart run agent_surface:eject all         # adds agent_surface_presets.dart barrel
dart run agent_surface:eject skill       # default: .agents/skills/agent_surface
```

Supports `--out <dir>`, `--force`, and `--dry-run`.

## Scope & docs

`agent_surface` v0.1.0 renders active runs from events you push; it does not call LLMs directly and does not yet include provider adapters, approval prompts, or chat history.

- [API documentation](https://pub.dev/documentation/agent_surface/latest/)
- [SKILL.md](https://github.com/mrmayurgithub/agent_surface/blob/main/SKILL.md) — coding-agent guide
- [llms.txt](https://github.com/mrmayurgithub/agent_surface/blob/main/llms.txt) — full v0.1.0 API reference
- [Example app](https://github.com/mrmayurgithub/agent_surface/tree/main/example) — Basket grocery demo (`Presets`, `Custom steps`, `Headless`, `Stress test`)
