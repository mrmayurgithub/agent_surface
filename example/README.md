# `agent_surface_example`

Interactive showcase for [`agent_surface`](../README.md) with four modes:

1. Presets: `AssistantHost` and `AssistantPill` hovering over a flight browse screen and persisting across a pushed Flight Details route with soft keyboard clearance.
2. Custom steps: overriding the step builder via `AssistantHost(stepBuilder: ...)` to replace only tool cards and a custom `FlightMatchStep`, while keeping the default pill and `ReasoningAccordion`.
3. Headless: a fully custom UI built on the headless widgets `AgentStatus.builder`, `AgentTimeline.builder`, `ReasoningStream.builder`, and `ToolCall.builder`.
4. Stress test: a rebuild counts HUD with a 600-token stream, 8 parallel tools, a long text and cancel/restart run, and 1.4x font scale.

## Run

```bash
flutter pub get
flutter run
```

## Test

```bash
flutter test
```
