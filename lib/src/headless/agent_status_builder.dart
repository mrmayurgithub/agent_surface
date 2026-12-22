import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core.dart';
import 'agent_run_scope.dart';

/// Builder function type for [AgentStatus.builder].
typedef AgentStatusWidgetBuilder = Widget Function(
  BuildContext context,
  AgentRunState state,
  Duration elapsed,
);

/// Headless builder that rebuilds only when run status or headline changes.
///
/// High-frequency reasoning token streams do NOT trigger rebuilds here.
/// When the elapsed ticker is enabled, it stops while
/// `TickerMode.valuesOf(context).enabled` is false.
final class AgentStatus extends StatefulWidget {
  const AgentStatus.builder({
    super.key,
    this.controller,
    this.liveElapsed = false,
    this.tickInterval = const Duration(milliseconds: 250),
    required this.builder,
  }) : assert(
          tickInterval > Duration.zero,
          'tickInterval must be greater than Duration.zero.',
        );

  /// Explicit controller override; falls back to [AgentRunScope.of].
  final AgentRunController? controller;

  /// When `true`, ticks [elapsed] while `state.isRunning` is true.
  final bool liveElapsed;

  /// Update frequency for elapsed timer ticks.
  final Duration tickInterval;

  /// Called with the current [AgentRunState] and elapsed duration.
  final AgentStatusWidgetBuilder builder;

  @override
  State<AgentStatus> createState() => _AgentStatusState();
}

final class _AgentStatusState extends State<AgentStatus> {
  AgentRunController? _controller;
  Timer? _ticker;
  Duration? _activeTickInterval;
  bool _tickersEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _attach(resolveAgentController(context, widget.controller));
    _syncTicker();
  }

  @override
  void didUpdateWidget(AgentStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = resolveAgentController(context, widget.controller);
    if (!identical(next, _controller)) {
      _attach(next);
    }
    if (oldWidget.liveElapsed != widget.liveElapsed ||
        oldWidget.tickInterval != widget.tickInterval) {
      _syncTicker(forceRecreate: oldWidget.tickInterval != widget.tickInterval);
    }
  }

  void _attach(AgentRunController next) {
    if (identical(_controller, next)) return;
    _controller?.removeStatusListener(_onStatusChanged);
    _controller = next;
    next.addStatusListener(_onStatusChanged);
    _syncTicker();
  }

  void _onStatusChanged() {
    if (!mounted) return;
    _syncTicker();
    setState(() {});
  }

  void _syncTicker({bool forceRecreate = false}) {
    final running = _controller?.state.isRunning ?? false;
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
    _controller?.removeStatusListener(_onStatusChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final state = controller.state;
    return widget.builder(context, state, state.elapsedAt(controller.now()));
  }
}
