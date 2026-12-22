import 'package:flutter/widgets.dart';

import '../../core.dart';
import 'agent_run_scope.dart';

/// Builder function type for [AgentTimeline.builder].
typedef AgentTimelineWidgetBuilder = Widget Function(
  BuildContext context,
  AgentRunState state,
  List<AgentStep> steps,
);

/// Headless builder for the ordered list of steps in an agent run.
///
/// By default, subscribes only to structural changes (a run starting or
/// resetting, a step being added, or a step being replaced with a different
/// runtime type) so streaming tokens inside a single step do not rebuild the
/// entire timeline. Use [ReasoningStream.builder], [ToolCall.builder], or
/// [AgentStepView.builder] for each step to get granular per-step updates.
final class AgentTimeline extends StatefulWidget {
  const AgentTimeline.builder({
    super.key,
    this.controller,
    this.rebuildOnStepUpdates = false,
    required this.builder,
  });

  /// Explicit controller override; falls back to [AgentRunScope.of].
  final AgentRunController? controller;

  /// When `false` (default), rebuilds only on structural changes.
  /// Set to `true` to rebuild on every state change (including token deltas).
  final bool rebuildOnStepUpdates;

  /// Called with the current [AgentRunState] and ordered [AgentStep] list.
  final AgentTimelineWidgetBuilder builder;

  @override
  State<AgentTimeline> createState() => _AgentTimelineState();
}

final class _AgentTimelineState extends State<AgentTimeline> {
  AgentRunController? _controller;
  bool _listeningAll = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach(resolveAgentController(context, widget.controller));
  }

  @override
  void didUpdateWidget(AgentTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = resolveAgentController(context, widget.controller);
    if (!identical(next, _controller) ||
        oldWidget.rebuildOnStepUpdates != widget.rebuildOnStepUpdates) {
      _detach();
      _attach(next);
    }
  }

  void _attach(AgentRunController next) {
    if (identical(_controller, next) &&
        _listeningAll == widget.rebuildOnStepUpdates) {
      return;
    }
    _detach();
    _controller = next;
    _listeningAll = widget.rebuildOnStepUpdates;
    if (_listeningAll) {
      next.addListener(_onChanged);
    } else {
      next.addStructureListener(_onChanged);
    }
  }

  void _detach() {
    final prev = _controller;
    if (prev == null) return;
    if (_listeningAll) {
      prev.removeListener(_onChanged);
    } else {
      prev.removeStructureListener(_onChanged);
    }
    _controller = null;
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller!.state;
    return widget.builder(context, state, state.steps);
  }
}

/// Generic headless builder subscribing to updates for a single step [stepId].
///
/// Clears automatically when the step is no longer present (e.g. on `reset()`
/// or a new run), and never leaks stale snapshots across controller
/// hot-swaps.
final class AgentStepView<T extends AgentStep> extends StatefulWidget {
  const AgentStepView.builder({
    super.key,
    required this.stepId,
    this.initialStep,
    this.controller,
    required this.builder,
  });

  final String stepId;
  final T? initialStep;
  final AgentRunController? controller;
  final Widget Function(BuildContext context, T step) builder;

  @override
  State<AgentStepView<T>> createState() => _AgentStepViewState<T>();
}

final class _AgentStepViewState<T extends AgentStep>
    extends State<AgentStepView<T>> {
  AgentRunController? _controller;
  String? _subscribedId;
  T? _step;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach(resolveAgentController(context, widget.controller), widget.stepId);
  }

  @override
  void didUpdateWidget(AgentStepView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = resolveAgentController(context, widget.controller);
    if (!identical(next, _controller) || oldWidget.stepId != widget.stepId) {
      _attach(next, widget.stepId);
    }
  }

  void _attach(AgentRunController next, String stepId) {
    final isInitialAttach = _controller == null;
    if (_controller != null) {
      _controller!.removeStructureListener(_onStructureChanged);
      if (_subscribedId != null) {
        _controller!.removeStepListener(_subscribedId!, _onStepUpdated);
      }
    }
    _controller = next;
    _subscribedId = stepId;
    final current = next.state.stepById(stepId);
    if (current is T) {
      _step = current;
    } else if (isInitialAttach && widget.initialStep != null) {
      _step = widget.initialStep;
    } else {
      _step = null;
    }
    next.addStepListener(stepId, _onStepUpdated);
    next.addStructureListener(_onStructureChanged);
  }

  void _onStructureChanged() {
    if (!mounted || _controller == null || _subscribedId == null) return;
    final current = _controller!.state.stepById(_subscribedId!);
    final nextStep = current is T ? current : null;
    if (!identical(nextStep, _step)) {
      setState(() {
        _step = nextStep;
      });
    }
  }

  void _onStepUpdated(AgentStep updated) {
    if (!mounted) return;
    if (updated is T) {
      setState(() {
        _step = updated;
      });
    } else if (_step != null) {
      setState(() {
        _step = null;
      });
    }
  }

  @override
  void dispose() {
    if (_controller != null) {
      _controller!.removeStructureListener(_onStructureChanged);
      if (_subscribedId != null) {
        _controller!.removeStepListener(_subscribedId!, _onStepUpdated);
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    if (step == null) return const SizedBox.shrink();
    return widget.builder(context, step);
  }
}
