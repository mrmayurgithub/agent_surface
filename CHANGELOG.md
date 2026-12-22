## 0.1.0

* Initial `v0.1.0` release of `agent_surface`.
* **Layer 0 (`package:agent_surface/core.dart`):** Pure-Dart `AgentRunController`, immutable extensible `AgentStep` hierarchy (`ReasoningStep`, `ToolCallStep`, `ErrorStep`), granular `structure`/`status`/`stepId` subscriptions, optional `reasoningCoalesceInterval`, smart auto-headlines + `headlineFormatter`, run-ID guards, `trackTool` with cooperative cancellation, `onCancel` hook, and `bindEvents(Stream<AgentEvent>)` with EOF/error safety.
* **Layer 1 (`package:agent_surface/headless.dart`):** Unstyled `flutter/widgets.dart`-only builders (`AgentRunScope`, `AgentTimeline`, `AgentStepView`, `ReasoningStream`, `ToolCall`, `AgentStatus`) with granular rebuilds, `TickerMode`-aware timers, and injectable clock support.
* **Layer 2 (`package:agent_surface/presets.dart`):** Ejectable drop-in presets built purely on Layer 1 (`AgentSurfaceTheme`, `AgentSurfaceStrings`, `ReasoningAccordion`, `AgentStepTimeline`, `AssistantPill`, `AssistantPillController`, `AssistantHost`) with `runIndicatorBuilder`, `stepStatusIconBuilder`, `toolSubtitleBuilder`, `sheetFooterBuilder`, `onRetry`, `showConnectors`, `animateEntries`, Reduce Motion, RTL, and modal accessibility support.
* **Hybrid Eject CLI & Agent Skill:** `dart run agent_surface:eject` (copies live preset source or `SKILL.md` with zero template duplication) + root `SKILL.md` for AI coding agents.
* Interactive 4-experience showcase example app (Drop-In, Custom Cards, Custom Studio, and Stress Lab).
