# `agent_surface`

Layered Flutter agent activity & AI assistant UI kit — designed for **both** creative startups demanding 100% UI control and consumer apps wanting polished drop-in presets in minutes.

<p align="center">
  <img src="doc/assets/agent_surface_showcase.gif" alt="agent_surface live showcase on Android" width="300" />
</p>

| Drop-In `AssistantPill` | Partial Ejection (`stepBuilder`) | Layer 1 Headless Studio | 600-Token Rebuild Proof |
| :---: | :---: | :---: | :---: |
| <img src="doc/assets/assistant_pill.png" alt="Floating AssistantPill" width="180" /> | <img src="doc/assets/partial_ejection.png" alt="Branded partial ejection" width="180" /> | <img src="doc/assets/headless_studio.png" alt="Custom headless Layer 1 UI" width="180" /> | <img src="doc/assets/stress_lab.png" alt="Granular rebuild telemetry" width="180" /> |

## 3 Ejectable Layers

| Layer | Import | Dependencies | Best For |
| :--- | :--- | :--- | :--- |
| **Layer 0 — Core** | `package:agent_surface/core.dart` | Zero `flutter` imports (pure-Dart library inside the Flutter package) | `AgentRunController`, immutable steps, streaming deltas + optional coalescing, parallel tools, run-ID guards, cooperative cancellation |
| **Layer 1 — Headless** | `package:agent_surface/headless.dart` | `flutter/widgets.dart` only | Unstyled builders (`AgentTimeline`, `ReasoningStream`, `ToolCall`, `AgentStatus`, `AgentStepView`) with granular rebuilds |
| **Layer 2 — Presets** | `package:agent_surface/presets.dart` | Layer 1 + `flutter/widgets.dart` | Drop-in `AssistantPill` / `AssistantHost`, `ReasoningAccordion`, `AgentStepTimeline`, `AgentSurfaceTheme` + `AgentSurfaceStrings` — ejectable per slot |

## Quick Start (Layer 2 — Drop-In `AssistantHost`)

Own `AgentRunController` in a `StatefulWidget`, Riverpod `Notifier`, or `Bloc`, and always call `dispose()` when done:

```dart
import 'dart:async';
import 'package:agent_surface/presets.dart';
import 'package:flutter/widgets.dart';

class FlightAssistantHost extends StatefulWidget {
  const FlightAssistantHost({super.key, required this.child});
  final Widget child;

  @override
  State<FlightAssistantHost> createState() => _FlightAssistantHostState();
}

class _FlightAssistantHostState extends State<FlightAssistantHost> {
  final _controller = AgentRunController(
    // Optional: hook Dio CancelToken / HTTP abort when user taps "Stop".
    onCancel: (runId) => debugPrint('Cancelled $runId'),
  );

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> runSearch() async {
    final runId = _controller.startRun(headline: 'Comparing 4 flights…');
    _controller.appendReasoning('Filtering non-stop morning flights…', runId: runId);

    await _controller.trackTool(
      name: 'search_flights',
      label: 'Checking IndiGo fares…',
      runId: runId,
      action: (progress) async {
        progress.report(progress: 0.5);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (progress.isCancelled) return null;
        return 'IndiGo 6E-2134 · ₹5,420';
      },
    );

    _controller.completeRun(headline: 'Best match: IndiGo · ₹5,420', runId: runId);
  }

  @override
  Widget build(BuildContext context) {
    return AssistantHost(
      controller: _controller,
      child: widget.child,
    );
  }
}
```

### Placement & Back-Button Guidance
- **Single screen / ShellRoute (`GoRouter` / `MaterialApp.router`):** Place `AssistantHost` inside your route or `ShellRoute` so `PopScope` / `BackButtonListener` intercepts system Back to collapse the expanded sheet first.
- **App-wide (`MaterialApp.builder` with Navigator 1.0):** `AssistantHost` keeps the pill alive across pushed routes; users can collapse the sheet via scrim tap, drag-down, or the collapse chevron (note: `PopScope` requires an enclosing `ModalRoute`, so use `MaterialApp.router` or a route shell if you want system Back to close the sheet before popping routes).

### External Animations, Icons & Deep Customization
`agent_surface` is built to play cleanly with **Rive, Lottie, `flutter_animate`, shaders, and custom icon packs** without forcing you to rewrite the presets:

```dart
AgentSurfaceThemeData.dark(
  // Swap the pulsing dot for your brand's Rive/Lottie orb across pill & sheet:
  runIndicatorBuilder: (context, status, size) =>
      status == AgentRunStatus.running ? MyRiveOrb(size: size) : null,
  // Swap just the running step spinner while keeping built-in checkmarks:
  stepStatusIconBuilder: (context, status, size) =>
      status == StepStatus.running ? MyLottieSpinner(size: size) : null,
  strings: AgentSurfaceStrings(
    durationFormatter: (d, {precise = false}) => '${d.inSeconds}s',
  ),
);
```

- **No animation restarts while streaming:** Granular rebuilds ensure Rive/Lottie widgets inside pills, headers, or cards keep playing smoothly during 60–100 token/sec streams, and `TickerMode` automatically pauses them when hidden.
- **Bring your own step transitions:** Pass `animateEntries: false` on `AssistantHost` / `AgentStepTimeline` when using `flutter_animate` or custom entrance motion inside `stepBuilder` so transitions never double-animate.
- **1-line tool summaries without ejecting:** Pass `toolSubtitleBuilder` to render `step.result` right under default tool labels, or pass `stepBuilder` to eject any single step type completely.

### Localization (`AgentSurfaceStrings`) & Stream Coalescing
- Pass `AgentSurfaceThemeData.light(strings: AgentSurfaceStrings(...))` + `AgentRunController(headlineFormatter: ...)` to localize all Layer 2 labels, plurals, and semantics without ejecting presets.
- Pass `reasoningCoalesceInterval: const Duration(milliseconds: 16)` to batch high-frequency token streams into bounded immutable snapshots.

## Full Control (Layer 1 — Headless Builders)

```dart
import 'package:agent_surface/headless.dart';

AgentTimeline.builder(
  controller: controller,
  builder: (context, state, steps) => Column(
    children: [
      for (final step in steps)
        if (step is ReasoningStep)
          ReasoningStream.builder(
            step: step,
            controller: controller,
            builder: (context, r, ui) => GestureDetector(
              onTap: ui.toggle,
              child: Text(ui.isExpanded ? r.content : 'Thought for ${ui.formattedElapsed}'),
            ),
          ),
    ],
  ),
);
```

## Eject Full Source (`dart run agent_surface:eject`)

Copy a preset's live source into your app when you need complete ownership:

```sh
dart run agent_surface:eject pill --out lib/agent_surface
```

Use `dart run agent_surface:eject list` to see targets and their transitive files.
Existing files are skipped by default; use `--force` to overwrite them or
`--dry-run` to preview the copy operation. The ejected source continues to
import the package's Layer 0/1 APIs while keeping sibling preset imports local.

- [SKILL.md](SKILL.md) is high-signal adoption guidance for AI coding agents;
  run `dart run agent_surface:eject skill` to copy it into `.agents/skills/agent_surface`.

## Example App

See [example/README.md](example/README.md) and run `cd example && flutter run` to try all 4 showcase modes (**Drop-In**, **Branded Partial Ejection**, **Headless L1 Studio**, and **Stress Lab**).
