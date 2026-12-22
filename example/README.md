# `agent_surface_example`

Basket grocery cart builder example for [`agent_surface`](../README.md) with four modes:

1. Presets: `AssistantHost` and `AssistantPill` over the Basket shop screen while building a "Paneer butter masala for 4" cart, persisting across Product detail and opening Cart from the completed sheet footer.
2. Custom steps: overriding `AssistantHost(stepBuilder: ...)` to restyle aisle tool calls and `SubstitutionStep` while keeping the default pill and `ReasoningAccordion`.
3. Headless: custom UI built only on `AgentStatus.builder`, `AgentTimeline.builder`, `ReasoningStream.builder`, and `ToolCall.builder` sharing the same controller and `BasketCart`.
4. Stress test: rebuild counts with a 600-token grocery stream, 8 parallel grocery tools, a long text and cancel/restart run, and 1.4x font scale.

## Run

```bash
flutter pub get
flutter run
```

## Test

```bash
flutter test
```
