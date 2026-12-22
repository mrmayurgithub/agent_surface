import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core.dart';
import 'agent_run_scope.dart';

/// UI state passed to [ReasoningStream.builder].
@immutable
final class ReasoningStreamUiState {
  const ReasoningStreamUiState({
    required this.isExpanded,
    required this.toggle,
    required this.setExpanded,
    required this.elapsed,
    required this.formattedElapsed,
  });

  /// Whether the reasoning content is currently expanded.
  final bool isExpanded;

  /// Toggles [isExpanded].
  final VoidCallback toggle;

  /// Explicitly sets [isExpanded].
  final ValueChanged<bool> setExpanded;

  /// Current elapsed duration while running, or final duration once finished.
  final Duration elapsed;

  /// Human-friendly duration label (e.g. `"2.4s"` while running, `"4s"` done).
  final String formattedElapsed;
}

/// Builder function type for [ReasoningStream.builder].
typedef ReasoningStreamWidgetBuilder = Widget Function(
  BuildContext context,
  ReasoningStep step,
  ReasoningStreamUiState ui,
);

/// Headless builder for a single [ReasoningStep].
///
/// Subscribes only to updates for [stepId] (or [step.id]), clears its state
/// when the step is no longer present on reset, resets expansion state across
/// run/step identity changes, and stops its elapsed timer while
/// `TickerMode.valuesOf(context).enabled` is false.
final class ReasoningStream extends StatefulWidget {
  ReasoningStream.builder({
    super.key,
    ReasoningStep? step,
    String? stepId,
    this.controller,
    this.initiallyExpanded = false,
    this.autoCollapseOnDone = false,
    this.onExpandedChanged,
    this.tickInterval = const Duration(milliseconds: 100),
    required this.builder,
  })  : assert(
          step != null || stepId != null,
          'Provide either `step` or `stepId` to ReasoningStream.builder.',
        ),
        assert(
          tickInterval > Duration.zero,
          'tickInterval must be greater than Duration.zero.',
        ),
        initialStep = step,
        stepId = stepId ?? step!.id;

  final String stepId;
  final ReasoningStep? initialStep;
  final AgentRunController? controller;
  final bool initiallyExpanded;

  /// When `true`, collapses automatically when the step reaches a terminal
  /// state (`done`, `failed`, or `cancelled`) unless the user manually toggled
  /// it first.
  final bool autoCollapseOnDone;

  /// Optional callback fired whenever expansion state changes (for analytics).
  final ValueChanged<bool>? onExpandedChanged;

  final Duration tickInterval;
  final ReasoningStreamWidgetBuilder builder;

  @override
  State<ReasoningStream> createState() => _ReasoningStreamState();
}

final class _ReasoningStreamState extends State<ReasoningStream> {
  AgentRunController? _controller;
  String? _subscribedId;
  String? _boundRunId;
  ReasoningStep? _step;
  late bool _expanded;
  bool _userToggled = false;
  Timer? _ticker;
  Duration? _activeTickInterval;
  bool _tickersEnabled = true;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _attach(resolveAgentController(context, widget.controller), widget.stepId);
    _syncTicker();
  }

  @override
  void didUpdateWidget(ReasoningStream oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = resolveAgentController(context, widget.controller);
    if (!identical(next, _controller) || oldWidget.stepId != widget.stepId) {
      _attach(next, widget.stepId);
    }
    if (oldWidget.tickInterval != widget.tickInterval) {
      _syncTicker(forceRecreate: true);
    }
  }

  void _attach(AgentRunController next, String stepId) {
    final isInitialAttach = _controller == null;
    final identityChanged = !isInitialAttach &&
        (!identical(next, _controller) || _subscribedId != stepId);

    if (_controller != null) {
      _controller!.removeStructureListener(_onStructureChanged);
      if (_subscribedId != null) {
        _controller!.removeStepListener(_subscribedId!, _onStepUpdated);
      }
    }

    _controller = next;
    _subscribedId = stepId;
    _boundRunId = next.state.runId;

    if (identityChanged) {
      _expanded = widget.initiallyExpanded;
      _userToggled = false;
    }

    final found = next.state.stepById(stepId);
    if (found is ReasoningStep) {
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
    final runChanged = _controller!.state.runId != _boundRunId;
    _boundRunId = _controller!.state.runId;
    final found = _controller!.state.stepById(_subscribedId!);
    final nextStep = found is ReasoningStep ? found : null;

    if (runChanged || !identical(nextStep, _step)) {
      setState(() {
        _step = nextStep;
        if (runChanged) {
          _expanded = widget.initiallyExpanded;
          _userToggled = false;
        }
      });
      _syncTicker();
    }
  }

  void _onStepUpdated(AgentStep updated) {
    if (!mounted) return;
    if (updated is! ReasoningStep) {
      if (_step != null) {
        setState(() => _step = null);
        _syncTicker();
      }
      return;
    }
    final wasActive = _step?.isActive ?? false;
    setState(() {
      _step = updated;
      if (widget.autoCollapseOnDone &&
          wasActive &&
          updated.isTerminal &&
          !_userToggled) {
        _expanded = false;
      }
    });
    _syncTicker();
  }

  void _syncTicker({bool forceRecreate = false}) {
    final running = _step?.status == StepStatus.running;
    final shouldTick = running && _tickersEnabled;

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

  void _toggle() {
    _setExpanded(!_expanded);
  }

  void _setExpanded(bool value) {
    if (_expanded == value) return;
    setState(() {
      _userToggled = true;
      _expanded = value;
    });
    widget.onExpandedChanged?.call(value);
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

    final elapsed = step.elapsedAt(_controller!.now());
    final ui = ReasoningStreamUiState(
      isExpanded: _expanded,
      toggle: _toggle,
      setExpanded: _setExpanded,
      elapsed: elapsed,
      formattedElapsed: formatAgentDuration(
        elapsed,
        precise: step.status == StepStatus.running,
      ),
    );
    return widget.builder(context, step, ui);
  }
}
