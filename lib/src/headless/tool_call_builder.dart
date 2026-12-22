import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core.dart';
import 'agent_run_scope.dart';

/// Builder function type for [ToolCall.builder].
typedef ToolCallWidgetBuilder = Widget Function(
  BuildContext context,
  ToolCallStep step,
  Duration elapsed,
);

/// Headless builder for a single [ToolCallStep].
///
/// Subscribes only to updates for [stepId] (or [step.id]), clears its state
/// when the step is no longer present on reset, and stops its elapsed timer
/// while `TickerMode.valuesOf(context).enabled` is false.
final class ToolCall extends StatefulWidget {
  ToolCall.builder({
    super.key,
    ToolCallStep? step,
    String? stepId,
    this.controller,
    this.liveElapsed = true,
    this.tickInterval = const Duration(milliseconds: 200),
    required this.builder,
  })  : assert(
          step != null || stepId != null,
          'Provide either `step` or `stepId` to ToolCall.builder.',
        ),
        assert(
          tickInterval > Duration.zero,
          'tickInterval must be greater than Duration.zero.',
        ),
        initialStep = step,
        stepId = stepId ?? step!.id;

  final String stepId;
  final ToolCallStep? initialStep;
  final AgentRunController? controller;
  final bool liveElapsed;
  final Duration tickInterval;
  final ToolCallWidgetBuilder builder;

  @override
  State<ToolCall> createState() => _ToolCallState();
}

final class _ToolCallState extends State<ToolCall> {
  AgentRunController? _controller;
  String? _subscribedId;
  ToolCallStep? _step;
  Timer? _ticker;
  Duration? _activeTickInterval;
  bool _tickersEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _attach(resolveAgentController(context, widget.controller), widget.stepId);
    _syncTicker();
  }

  @override
  void didUpdateWidget(ToolCall oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = resolveAgentController(context, widget.controller);
    if (!identical(next, _controller) || oldWidget.stepId != widget.stepId) {
      _attach(next, widget.stepId);
    }
    if (oldWidget.liveElapsed != widget.liveElapsed ||
        oldWidget.tickInterval != widget.tickInterval) {
      _syncTicker(forceRecreate: oldWidget.tickInterval != widget.tickInterval);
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
    final found = next.state.stepById(stepId);
    if (found is ToolCallStep) {
      _step = found;
    } else if (isInitialAttach && widget.initialStep != null) {
      _step = widget.initialStep;
    } else {
      _step = null;
    }
    next.addStepListener(stepId, _onStepUpdated);
    next.addStructureListener(_onStructureChanged);
    _syncTicker();
  }

  void _onStructureChanged() {
    if (!mounted || _controller == null || _subscribedId == null) return;
    final found = _controller!.state.stepById(_subscribedId!);
    final nextStep = found is ToolCallStep ? found : null;
    if (!identical(nextStep, _step)) {
      setState(() {
        _step = nextStep;
      });
      _syncTicker();
    }
  }

  void _onStepUpdated(AgentStep updated) {
    if (!mounted) return;
    if (updated is! ToolCallStep) {
      if (_step != null) {
        setState(() => _step = null);
        _syncTicker();
      }
      return;
    }
    setState(() {
      _step = updated;
    });
    _syncTicker();
  }

  void _syncTicker({bool forceRecreate = false}) {
    final running = _step?.status == StepStatus.running;
    final shouldTick = widget.liveElapsed && running && _tickersEnabled;

    if (!shouldTick) {
      _ticker?.cancel();
      _ticker = null;
      _activeTickInterval = null;
      return;
    }

    if (forceRecreate || _activeTickInterval != widget.tickInterval) {
      _ticker?.cancel();
      _ticker = null;
    }

    _activeTickInterval = widget.tickInterval;
    _ticker ??= Timer.periodic(widget.tickInterval, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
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
    return widget.builder(context, step, step.elapsedAt(_controller!.now()));
  }
}
