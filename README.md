# agent_surface

Flutter widgets and a Dart controller for showing what an AI agent is doing: streamed reasoning, tool calls, progress and errors.

It does not call any model. You send it events from your own backend or SDK. Version 0.1.0; no provider adapters or approval UI yet.

<p align="center">
  <img src="doc/assets/agent_surface_showcase.gif" alt="agent_surface showcase" width="300" />
</p>

## Install

`agent_surface` is not published on pub.dev. Add it as a git dependency:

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
    final runId = _controller.startRun(headline: 'Building grocery cart');
    _controller.appendReasoning('Planning ingredients for 4…', runId: runId);
    await _controller.trackTool<void>(
      name: 'search_dairy',
      runId: runId,
      action: (progress) async {
        progress.report(progress: 0.5);
        await Future<void>.delayed(const Duration(milliseconds: 300));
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

## Customize

- Theme and strings: pass `theme: AgentSurfaceThemeData.light(...)` or `.dark(...)` to `AssistantHost`; customize labels and `durationFormatter` with `AgentSurfaceStrings`.
- Slot builders: override parts of the preset with `stepBuilder`, `toolSubtitleBuilder`, `pillBuilder`, `sheetBuilder`, or `sheetFooterBuilder` on `AssistantHost`.
- Headless builders: import `package:agent_surface/headless.dart` and compose `AgentTimeline.builder`, `ReasoningStream.builder`, `ToolCall.builder`, `AgentStatus.builder`, or `AgentStepView.builder` yourself. The headless library does not import Material or Cupertino.
- Copy preset source: `dart run agent_surface:eject pill --out lib/agent_surface` copies preset source only into your app. Run `dart run agent_surface:eject list` for targets; `--force` overwrites and `--dry-run` previews.

## Placement and the back button

- Route or `Router` shell: `AssistantHost` wraps its subtree in `PopScope`, and adds `BackButtonListener` when an ancestor `Router` provides a `backButtonDispatcher`, so system Back collapses the expanded sheet before popping the route.
- `MaterialApp.builder` with Navigator 1.0: the pill stays mounted across pushed routes, with no enclosing `ModalRoute` or ancestor `Router`, so system Back is not intercepted.
- Collapse controls: the expanded sheet collapses on scrim tap, drag down, and the collapse button.

## More

- [SKILL.md](SKILL.md) has implementation rules and recipes for coding agents.
- [example/README.md](example/README.md) describes the Basket grocery example app; run `cd example && flutter run`. Hosted pub.dev API docs do not exist yet.
