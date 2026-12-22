# `agent_surface_example`

Interactive 4-experience showcase for [`agent_surface`](../README.md):

1. **Drop-In** — `AssistantHost` + `AssistantPill` hovering over a flight-browse screen and persisting across a pushed Flight Details route with soft keyboard clearance.
2. **Ejected** — Partial ejection via `AssistantHost(stepBuilder: ...)` replacing only tool cards and a custom `FlightMatchStep` while keeping the default pill and `ReasoningAccordion`.
3. **Headless** — 100% custom Layer 1 UI built strictly on `AgentStatus.builder`, `AgentTimeline.builder`, `ReasoningStream.builder`, and `ToolCall.builder`.
4. **Stress Lab** — Live rebuild telemetry HUD (`600-Token Storm`, `8x Parallel Burst`, `Long Text + Cancel/Restart`, and `1.4x` font scale).

## Run

```bash
flutter pub get
flutter run
```

## Test

```bash
flutter test
```
