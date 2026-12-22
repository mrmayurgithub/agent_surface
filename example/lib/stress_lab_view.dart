import 'package:agent_surface/headless.dart';
import 'package:flutter/material.dart';

/// Performance & Edge-Case Stress Lab proving granular 120fps rebuilds,
/// parallel tool bursts, cancel-restart safety, and 1.4x font scaling.
final class StressLabView extends StatefulWidget {
  const StressLabView({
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
  State<StressLabView> createState() => _StressLabViewState();
}

final class _StressLabViewState extends State<StressLabView> {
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 130),
      children: <Widget>[
        // Live Rebuild Telemetry HUD — updates independently via ValueNotifiers
        // so measuring rebuilds never causes extra rebuilds!
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF27272A)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Text(
                    'LIVE REBUILD TELEMETRY',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: Color(0xFF34D399),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _resetCounters,
                    child: const Text(
                      'ZERO',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: Color(0xFFA1A1AA),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  _MetricTile(
                    label: 'Timeline',
                    notifier: _timelineBuilds,
                    color: const Color(0xFF38BDF8),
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
              const SizedBox(height: 10),
              const Text(
                'Run the 600-Token Storm below: Active Step climbs to 600+ while Timeline & Status stay flat!',
                style: TextStyle(fontSize: 11.5, color: Color(0xFFA1A1AA)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Stress triggers.
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton.icon(
              onPressed: () {
                _resetCounters();
                widget.onRunTokenStorm();
              },
              icon: const Icon(Icons.bolt, size: 17),
              label: const Text('600-Token Storm'),
            ),
            FilledButton.tonalIcon(
              onPressed: () {
                _resetCounters();
                widget.onRunParallelBurst();
              },
              icon: const Icon(Icons.call_split, size: 17),
              label: const Text('8x Parallel Burst'),
            ),
            OutlinedButton.icon(
              onPressed: widget.onRunCancelRestart,
              icon: const Icon(Icons.replay, size: 16),
              label: const Text('Long Text + Cancel/Restart'),
            ),
            FilterChip(
              selected: widget.largeFontScale,
              onSelected: (_) => widget.onToggleLargeFont(),
              label: const Text('1.4x Font Scale'),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Instrumented Status + Timeline probe widgets.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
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
                  return Text(
                    state.activeHeadline.isEmpty
                        ? 'Idle — trigger a stress test above'
                        : state.activeHeadline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              AgentTimeline.builder(
                controller: widget.controller,
                builder: (context, state, steps) {
                  _rawTimelineBuilds++;
                  _scheduleFlush();
                  if (steps.isEmpty) {
                    return Text(
                      'No active steps.',
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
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
                                constraints: const BoxConstraints(maxHeight: 180),
                                child: SingleChildScrollView(
                                  reverse: true,
                                  child: Text(
                                    r.content,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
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
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• ${t.label} [${t.status.name}]',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              );
                            },
                          ),
                    ],
                  );
                },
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181B),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                color: Color(0xFFA1A1AA),
              ),
            ),
            const SizedBox(height: 3),
            ValueListenableBuilder<int>(
              valueListenable: notifier,
              builder: (context, count, _) => Text(
                '$count',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
