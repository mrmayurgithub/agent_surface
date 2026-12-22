/// Layer 1 — Unstyled headless Flutter builders for `agent_surface`.
///
/// Built strictly on `package:flutter/widgets.dart` with zero Material or
/// Cupertino coupling.
library;

export 'core.dart';
export 'src/headless/agent_run_scope.dart'
    show AgentRunScope, formatAgentDuration;
export 'src/headless/agent_status_builder.dart';
export 'src/headless/agent_timeline_builder.dart';
export 'src/headless/reasoning_stream_builder.dart';
export 'src/headless/tool_call_builder.dart';
