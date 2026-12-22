import 'package:agent_surface/headless.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Stress test for granular rebuild counts, 8 parallel tools, cancel and
/// restart safety, and 1.4x font scaling.
final class StressTestView extends StatefulWidget {
  const StressTestView({
    super.key,
    required this.controller,
    required this.largeFontScale,
    required this.onToggleLargeFont,
    required this.onRunTokenStorm,
    required this.onRunParallelBurst,
    required this.onRunCancelRestart,
  });

  final AgentRunController controller;
  final bool largeFontScale;
  final VoidCallback onToggleLargeFont;
  final VoidCallback onRunTokenStorm;
  final VoidCallback onRunParallelBurst;
  final VoidCallback onRunCancelRestart;

  @override
  State<StressTestView> createState() => _StressTestViewState();
}

final class _StressTestViewState extends State<StressTestView> {
  final ValueNotifier<int> _timelineBuilds = ValueNotifier<int>(0);
  final ValueNotifier<int> _statusBuilds = ValueNotifier<int>(0);
  final ValueNotifier<int> _activeStepBuilds = ValueNotifier<int>(0);

  int _rawTimelineBuilds = 0;
  int _rawStatusBuilds = 0;
  int _rawActiveStepBuilds = 0;
  bool _flushScheduled = false;

  @override
  void dispose() {
    _timelineBuilds.dispose();
    _statusBuilds.dispose();
    _activeStepBuilds.dispose();
    super.dispose();
  }

  void _scheduleFlush() {
    if (_flushScheduled) return;
    _flushScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushScheduled = false;
      if (!mounted) return;
      _timelineBuilds.value = _rawTimelineBuilds;
      _statusBuilds.value = _rawStatusBuilds;
      _activeStepBuilds.value = _rawActiveStepBuilds;
    });
  }

  void _resetCounters() {
    _rawTimelineBuilds = 0;
    _rawStatusBuilds = 0;
    _rawActiveStepBuilds = 0;
    _timelineBuilds.value = 0;
    _statusBuilds.value = 0;
    _activeStepBuilds.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 160),
      children: <Widget>[
        // Rebuild counts update through ValueNotifiers so measuring never
        // causes an extra rebuild of the counters.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0A0D),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF24242C)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'REBUILD COUNTS',
                      maxLines: 2,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: Color(0xFF34D399),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: const Color(0xFF17171D),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                      side: const BorderSide(color: Color(0xFF2A2A33)),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _resetCounters,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.refresh_rounded,
                              size: 12,
                              color: Color(0xFFA1A1AA),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Reset',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFA1A1AA),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _MetricTile(
                      label: 'Timeline',
                      notifier: _timelineBuilds,
                      color: const Color(0xFF60A5FA),
                    ),
                    const SizedBox(width: 8),
                    _MetricTile(
                      label: 'Status',
                      notifier: _statusBuilds,
                      color: const Color(0xFFA78BFA),
                    ),
                    const SizedBox(width: 8),
                    _MetricTile(
                      label: 'Active Step',
                      notifier: _activeStepBuilds,
                      color: const Color(0xFF34D399),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Run the 600-token stream below: Active Step increases while '
                'Timeline and Status stay flat.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: Color(0xFFA1A1AA),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'RUN A SCENARIO',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _ActionPill(
              label: '600-token stream',
              icon: Icons.bolt_rounded,
              strong: true,
              onPressed: () {
                _resetCounters();
                widget.onRunTokenStorm();
              },
            ),
            _ActionPill(
              label: '8 parallel tools',
              icon: Icons.call_split_rounded,
              strong: true,
              onPressed: () {
                _resetCounters();
                widget.onRunParallelBurst();
              },
            ),
            _ActionPill(
              label: 'Long text and cancel/restart',
              icon: Icons.replay_rounded,
              onPressed: widget.onRunCancelRestart,
            ),
            _ActionPill(
              label: '1.4x font scale',
              icon: widget.largeFontScale
                  ? Icons.check_rounded
                  : Icons.text_fields_rounded,
              selected: widget.largeFontScale,
              onPressed: widget.onToggleLargeFont,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'RUN OUTPUT',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AgentStatus.builder(
                controller: widget.controller,
                builder: (context, state, _) {
                  _rawStatusBuilds++;
                  _scheduleFlush();
                  final headline = state.activeHeadline.isEmpty
                      ? 'Idle. Trigger a scenario above.'
                      : state.activeHeadline;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'STATUS',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        headline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurface,
                        ),
                      ),
                    ],
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: cs.outlineVariant),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: SingleChildScrollView(
                  primary: false,
                  child: AgentTimeline.builder(
                    controller: widget.controller,
                    builder: (context, state, steps) {
                      _rawTimelineBuilds++;
                      _scheduleFlush();
                      if (steps.isEmpty) {
                        return Text(
                          'No active steps.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: cs.onSurfaceVariant,
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          for (final step in steps)
                            if (step is ReasoningStep)
                              ReasoningStream.builder(
                                step: step,
                                controller: widget.controller,
                                initiallyExpanded: true,
                                builder: (context, r, ui) {
                                  _rawActiveStepBuilds++;
                                  _scheduleFlush();
                                  return ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxHeight: 160,
                                    ),
                                    child: SingleChildScrollView(
                                      primary: false,
                                      reverse: true,
                                      child: Text(
                                        r.content,
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11.5,
                                          height: 1.5,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              )
                            else if (step is ToolCallStep)
                              ToolCall.builder(
                                step: step,
                                controller: widget.controller,
                                builder: (context, t, _) {
                                  _rawActiveStepBuilds++;
                                  _scheduleFlush();
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 5),
                                    child: Text(
                                      '· ${t.label} [${t.status.name}]',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 11.5,
                                        height: 1.4,
                                        color: t.status == StepStatus.failed
                                            ? cs.error
                                            : cs.onSurface,
                                      ),
                                    ),
                                  );
                                },
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Text(
                                  '· ${step.displayLabel}',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11.5,
                                    height: 1.4,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.notifier,
    required this.color,
  });

  final String label;
  final ValueNotifier<int> notifier;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF14141A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF1F1F28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 9.5,
                height: 1.25,
                color: Color(0xFFA1A1AA),
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<int>(
              valueListenable: notifier,
              builder: (context, count, _) => Text(
                '$count',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 20,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: color,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.strong = false,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool strong;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final background = selected
        ? cs.secondary
        : strong
            ? cs.primary
            : cs.surface;
    final foreground = selected
        ? cs.onSecondary
        : strong
            ? cs.onPrimary
            : cs.onSurface;
    final border = selected
        ? cs.secondary
        : strong
            ? cs.primary
            : cs.outlineVariant;

    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 15, color: foreground),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                    color: foreground,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
