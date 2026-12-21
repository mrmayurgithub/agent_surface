# Project Intent: Layered Flutter Agent Activity & AI Assistant Kit

> **Working Folder:** `packages/flutter-agent-ui`  
> **Target Registry:** `pub.dev` (Flutter / Dart)  
> **Current Phase:** Phase 0 — Initial Understanding, Naming & `v0.1.0` Architecture Planning (do NOT write package implementation code yet until the user approves the plan)

---

## 1. The Core Idea & Why It Exists

In the agentic era, mobile AI experiences are moving far beyond plain text chat bubbles. Users watch agents think, run tools in parallel, work quietly in the background over an existing app, and pause to ask for **human approval** before doing something real (reordering food, issuing a UPI refund, booking a flight, sending an email, editing records).

### Verified Market Gap (December 2026)
- On **Web (`npm`)**, this space is already heavily served (`@assistant-ui/react` 3.9M/wk, Vercel `ai-elements` 90k/wk, `prompt-kit`, `tool-ui`).
- On **Flutter (`pub.dev`)**, the ecosystem is **scattered and rigid**:
  - `flutter_chat_ui` (136k/mo) was built for human messaging and fights AI streaming, custom composer panels, and auto-scroll.
  - Google's `flutter_ai_toolkit` (10.4k/mo) is a monolithic `LlmChatView` tied to Gemini/Firebase with open issues on stream disposal, generic tool handling, and message branching.
  - `dash_chat_2` is abandoned (last update June 2024).
  - Existing agent-activity packages (`trace_agent_timeline` 135/mo, `agent_kit` 187/mo, `ai_stream_bubble` 317/mo) are tiny, monolithic widgets with almost zero adoption.
  - `copilotkit_flutter` (Dec 2026) and `tandem` focus on protocol wiring, not a high-craft layered UI kit.

---

## 2. Core Design Principle: Serving BOTH Audiences via 3 Clean Layers

There are two very different buyers for a Flutter AI UI package:
1. **Creative / YC Startups** — demand **100% control** over layout, motion, typography, and brand personality; they hate opaque hardcoded widgets.
2. **Solo Devs & Large Consumer Apps (e.g., Zomato/Swiggy-style in-app assistants)** — want **gorgeous, production-ready drop-in presets** they can wire up in 15 minutes without designing everything from scratch.

We win BOTH by building **3 clean, independently usable layers**:

- **Layer 0 — Pure-Dart `AgentRunController` (Zero UI, Zero Vendor Lock-In):**
  - Immutable, ordered timeline of typed steps: `reasoning`, `toolCall`, `parallelGroup`, `subAgent`, `approval` (`waitingForUser`), `message`, `error`.
  - Tracks per-step status (`queued`, `running`, `waitingForUser`, `done`, `failed`, `cancelled`), elapsed timing, progress, and streaming deltas.
  - Clean manual API + pluggable adapters (OpenAI, Anthropic, Gemini/Firebase, AG-UI, custom streams). Works with any state manager (`ValueListenable`/`Stream`, Riverpod/Bloc friendly).
- **Layer 1 — Headless Unstyled Builders (100% Control for Creative Teams):**
  - `AgentTimeline.builder`, `ReasoningStream.builder`, `ToolCallScope<TArgs, TResult>`, `ParallelLanes.builder`, `ApprovalScope`, `AgentStatus.builder`, and (in v0.3) `Thread.builder`, `ComposerController`, smart `AutoScrollAnchor`.
  - No forced Material or Cupertino coupling (fits Flutter's decoupled UI direction).
- **Layer 2 — Polished Drop-In Presets (15-Minute Setup, Ejectable Per Piece):**
  - Collapsible *"Thought for 4s"* reasoning accordion, live step timeline with connectors, parallel tool badges, **Approve / Edit / Cancel → Receipt** confirmation cards, and the signature mobile-first surface nobody on `pub.dev` has yet:
  - **`AssistantPill` → Expandable Sheet:** A sleek floating live-status pill hovering over the user's existing app (*"Comparing 4 flights…"* / *"Building your cart…"*) that expands smoothly into a full sheet/timeline when tapped.
  - Every preset is built purely on Layer 1 — teams can start on presets and eject any single widget to customize without rewriting anything.

---

## 3. Incremental Release Roadmap

- **`v0.1.0` — Agent Activity Core + Floating Pill (Target: 1–2 weeks):**
  - Pure-Dart `AgentRunController` (`reasoning`, `toolCall`, `done`, `error`) + manual stream API
  - Headless builders (`AgentTimeline.builder`, `ReasoningStream.builder`, `AgentStatus.builder`)
  - 2 polished presets: collapsible **"Thought for 4s"** step timeline + floating **`AssistantPill` → expandable sheet**
  - Compelling interactive example app (e.g., a simulated consumer assistant searching/comparing options live over a normal app screen)
- **`v0.2.0` — Human-in-the-Loop Approvals & Stream Adapters:**
  - `ApprovalScope` (`waitingForUser`: Approve / Edit / Cancel → collapses into a clean receipt) + confirm/before-after card presets
  - Pluggable stream adapters for OpenAI, Anthropic, Gemini, and AG-UI
- **`v0.3.0` — Full Assistant Umbrella:**
  - Tree-structured conversation `Thread.builder` (branches, edit, regenerate), smart `AutoScrollAnchor`, headless `ComposerController`, markdown slot (BYO `gpt_markdown` or streaming markdown), and drop-in `AssistantScreen` / `AssistantSheet` presets

---

## 4. Phase 0: What This Thread Should Plan First

Before writing any implementation code, align with the user on:
1. **Final Package Name** (check live `pub.dev` availability — short, crisp, works as both an activity kit and a broader assistant umbrella).
2. **Exact `v0.1.0` Data Model & Public API** (show a 15-line Dart snippet for BOTH a headless creative usage AND a 5-line drop-in `AssistantPill` usage).
3. **Package Architecture** (single package with layered exports like `package:.../core.dart`, `.../headless.dart`, `.../presets.dart` vs multi-package monorepo).
4. **The Signature Demo App Scenario** for `v0.1.0`.
