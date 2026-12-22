## 0.1.5

- Updated the expanded preset sheet to open at the latest step, follow content growth while pinned to the bottom, and keep visible steps pinned when scrolled up (`AgentStepTimeline.pinWindowStart`).
- Made all preset controls (pill, dismiss, stop, collapse, "Show earlier steps", retry, and reasoning accordion header) keyboard focusable and activatable with Enter/Space.
- Added an `AgentEvent` + `bindEvents` example to `README.md` and clarified lifecycle, localization, error display, and accessibility notes in `README.md`, `SKILL.md`, and `llms.txt`.

## 0.1.4

- Removed the `pubspec.yaml` `screenshots:` sidebar gallery box so visuals render only inline in `README.md`.

## 0.1.3

- Added optional step windowing (`maxVisibleSteps`, `visibleStepIncrement`) and a localizable `"Show earlier steps"` control (`AgentSurfaceStrings.showEarlierStepsLabel`) to `AgentStepTimeline`, defaulting to 20 visible steps on `AssistantPill` and `AssistantHost` for large runs.
- Added bottom-pinned auto-scroll in the expanded preset sheet that follows newly appended steps while yielding to manual scrolling and respecting Reduce Motion.
- Replaced README and pub.dev screenshots with wide component-first visuals and clarified the Presets, Custom steps, and Headless levels in `README.md`.

## 0.1.2

- Updated `README.md` with badges, table of contents, and standard pub.dev sections.

## 0.1.1

- Tightened `README.md` with `flutter pub add agent_surface` install instructions and absolute image URLs so the showcase GIF and screenshots render on pub.dev.

## 0.1.0

- Initial release of `agent_surface` 0.1.0.
- Pure-Dart run controller with immutable steps, streaming reasoning deltas, optional coalescing, tool progress, cooperative cancellation, in-place `resumeRun` recovery, run ID guards, and event stream binding.
- Headless Flutter builders for status, timelines, reasoning, tool calls, and custom steps, built on `package:flutter/widgets.dart`.
- Preset widgets: a floating assistant pill that expands into an activity sheet, a reasoning accordion, and a step timeline.
- Theme tokens and localizable strings for labels, durations, and semantics.
- Slot builders for overriding the pill, sheet, footer, step rows, and tool subtitles.
- Custom step subclasses rendered in preset or headless timelines.
- `dart run agent_surface:eject` copies preset source or `SKILL.md` into an app.
- Basket grocery example app with four modes: Presets, Custom steps, Headless, Stress test.
