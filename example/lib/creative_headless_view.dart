import 'package:agent_surface/headless.dart';
import 'package:flutter/material.dart';

import 'demo_steps.dart';

/// Headless workspace built on `AgentStatus.builder`, `AgentTimeline.builder`,
/// `ReasoningStream.builder`, and `ToolCall.builder`.
///
/// Owns the layout, typography, and controls while the controller supplies
/// status, steps, elapsed time, and progress.
final class CreativeHeadlessView extends StatelessWidget {
  const CreativeHeadlessView({
    super.key,
    required this.controller,
    required this.onRunSearch,
    required this.onRetry,
    required this.onRunError,
  });

  final AgentRunController controller;
  final VoidCallback onRunSearch;
  final VoidCallback onRetry;
  final VoidCallback onRunError;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 150),
      children: <Widget>[
        _RunBar(
          controller: controller,
          onRun: onRunSearch,
          onError: onRunError,
        ),
        const SizedBox(height: 18),
        AgentTimeline.builder(
          controller: controller,
          builder: (context, state, steps) {
            if (steps.isEmpty) {
              return _EmptyState(onRunSearch: onRunSearch);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _FeedHeader(stepCount: steps.length),
                const SizedBox(height: 10),
                for (final step in steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: switch (step) {
                      ReasoningStep() => _ReasoningCard(
                          step: step,
                          controller: controller,
                        ),
                      ToolCallStep() => _ToolCard(
                          step: step,
                          controller: controller,
                        ),
                      FlightMatchStep() => _MatchBanner(step: step),
                      ErrorStep() => _ErrorCard(
                          step: step,
                          onRetry: onRetry,
                        ),
                      _ => _PlainStep(step: step),
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

final class _RunBar extends StatelessWidget {
  const _RunBar({
    required this.controller,
    required this.onRun,
    required this.onError,
  });

  final AgentRunController controller;
  final VoidCallback onRun;
  final VoidCallback onError;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AgentStatus.builder(
      controller: controller,
      liveElapsed: true,
      builder: (context, state, elapsed) {
        final running = state.isRunning;
        final statusColor = switch (state.status) {
          AgentRunStatus.running => cs.secondary,
          AgentRunStatus.completed => cs.tertiary,
          AgentRunStatus.failed => cs.error,
          AgentRunStatus.waitingForUser => cs.tertiary,
          AgentRunStatus.cancelled || AgentRunStatus.idle =>
            cs.onSurfaceVariant,
        };
        final statusLabel = switch (state.status) {
          AgentRunStatus.idle => 'IDLE',
          AgentRunStatus.running => 'RUNNING',
          AgentRunStatus.waitingForUser => 'WAITING',
          AgentRunStatus.completed => 'DONE',
          AgentRunStatus.failed => 'FAILED',
          AgentRunStatus.cancelled => 'CANCELLED',
        };
        final headline = state.activeHeadline.isEmpty
            ? 'Flight Concierge'
            : state.activeHeadline;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? <Color>[const Color(0xFF15151B), const Color(0xFF0D0D12)]
                  : <Color>[const Color(0xFFFFFFFF), const Color(0xFFF1F5F9)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: statusColor.withValues(alpha: running ? 0.42 : 0.22),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _StatusDot(color: statusColor, active: running),
                  const SizedBox(width: 7),
                  Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: statusColor,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.timer_outlined,
                    size: 13,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    formatAgentDuration(elapsed, precise: running),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                headline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Compares fares, baggage rules, and punctuality across airlines.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              _RunControls(
                running: running,
                onPrimary: running ? controller.cancelRun : onRun,
                onError: running ? null : onError,
                errorColor: cs.error,
                onErrorColor: cs.onError,
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _RunControls extends StatelessWidget {
  const _RunControls({
    required this.running,
    required this.onPrimary,
    required this.onError,
    required this.errorColor,
    required this.onErrorColor,
  });

  final bool running;
  final VoidCallback onPrimary;
  final VoidCallback? onError;
  final Color errorColor;
  final Color onErrorColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.2;

    final primary = FilledButton(
      onPressed: onPrimary,
      style: FilledButton.styleFrom(
        backgroundColor: running ? errorColor : cs.primary,
        foregroundColor: running ? onErrorColor : cs.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: _RunButtonLabel(
        icon: running ? Icons.stop_rounded : Icons.play_arrow_rounded,
        label: running ? 'Stop' : 'Run',
      ),
    );
    final secondary = OutlinedButton(
      onPressed: onError,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: const _RunButtonLabel(
        icon: Icons.warning_amber_rounded,
        label: 'Error',
      ),
    );

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          primary,
          const SizedBox(height: 8),
          secondary,
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(flex: 3, child: primary),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: secondary),
        ],
      ),
    );
  }
}

final class _RunButtonLabel extends StatelessWidget {
  const _RunButtonLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 18),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

final class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.color, required this.active});

  final Color color;
  final bool active;

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

final class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.active) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = widget.active ? _controller.value : 0.0;
        return SizedBox(
          width: 18,
          height: 18,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                if (widget.active)
                  Container(
                    width: 9 + (t * 7),
                    height: 9 + (t * 7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withValues(alpha: 0.18 - (t * 0.1)),
                    ),
                  ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: widget.color.withValues(alpha: 0.45),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _FeedHeader extends StatelessWidget {
  const _FeedHeader({required this.stepCount});

  final int stepCount;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Text(
          'ACTIVITY',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: cs.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        Text(
          '$stepCount ${stepCount == 1 ? 'step' : 'steps'}',
          style: TextStyle(
            fontSize: 10.5,
            color: cs.onSurfaceVariant,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

final class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRunSearch});

  final VoidCallback onRunSearch;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: cs.secondary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.auto_awesome,
              size: 21,
              color: cs.secondary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Ask for a flight',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Start a run to watch reasoning, airline checks, and the best '
            'match arrive in order.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          _SuggestionTile(
            icon: Icons.payments_outlined,
            title: 'Cheapest non-stop to Delhi',
            subtitle: 'Compare IndiGo, Akasa, and Air India',
            onTap: onRunSearch,
          ),
          const SizedBox(height: 8),
          _SuggestionTile(
            icon: Icons.wb_sunny_outlined,
            title: 'Morning departures',
            subtitle: 'Before 09:00 from Bengaluru',
            onTap: onRunSearch,
          ),
          const SizedBox(height: 8),
          _SuggestionTile(
            icon: Icons.verified_outlined,
            title: 'Refundable fares only',
            subtitle: 'Flexible changes and cancellation',
            onTap: onRunSearch,
          ),
        ],
      ),
    );
  }
}

final class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 17, color: cs.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_rounded,
                size: 15,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _ReasoningCard extends StatelessWidget {
  const _ReasoningCard({required this.step, required this.controller});

  final ReasoningStep step;
  final AgentRunController controller;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ReasoningStream.builder(
      step: step,
      controller: controller,
      initiallyExpanded: true,
      builder: (context, r, ui) {
        final running = r.status == StepStatus.running;
        final words = r.content.trim().isEmpty
            ? 0
            : r.content.trim().split(RegExp(r'\s+')).length;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: ui.toggle,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: cs.secondary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.psychology_alt_outlined,
                        size: 15,
                        color: cs.secondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'REASONING',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            r.summary ?? 'Reasoning',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ui.formattedElapsed,
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: ui.isExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (ui.isExpanded) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text(
                              'TRANSCRIPT',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '$words words',
                              style: TextStyle(
                                fontSize: 10,
                                color: cs.onSurfaceVariant,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (r.content.trim().isEmpty)
                          Text(
                            running
                                ? 'Waiting for the first tokens…'
                                : 'No reasoning text was streamed.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: cs.onSurfaceVariant,
                            ),
                          )
                        else
                          Text(
                            '${r.content.trim()}${running ? ' ▍' : ''}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              height: 1.55,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.step, required this.controller});

  final ToolCallStep step;
  final AgentRunController controller;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolCall.builder(
      step: step,
      controller: controller,
      builder: (context, tool, elapsed) {
        final running = tool.status == StepStatus.running;
        final failed = tool.status == StepStatus.failed;
        final tint = _toolTint(tool.name, cs);
        final borderColor = failed
            ? cs.error.withValues(alpha: 0.4)
            : running
                ? tint.withValues(alpha: 0.3)
                : cs.outlineVariant;
        final progress = tool.progress;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: tint.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Text(
                      _toolCode(tool.name),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                        color: tint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          tool.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _toolStateLabel(tool),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: cs.onSurfaceVariant,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ToolGlyph(
                    status: tool.status,
                    color: tint,
                    progress: progress,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    formatAgentDuration(elapsed, precise: running),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: cs.onSurfaceVariant,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
              if (running) ...<Widget>[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 4,
                    child: Stack(
                      children: <Widget>[
                        ColoredBox(color: cs.outlineVariant),
                        FractionallySizedBox(
                          widthFactor: (progress ?? 0.35).clamp(0.0, 1.0),
                          child: ColoredBox(color: tint),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (failed && tool.error != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  tool.error.toString(),
                  style: TextStyle(fontSize: 11.5, color: cs.error),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

final class _ToolGlyph extends StatelessWidget {
  const _ToolGlyph({
    required this.status,
    required this.color,
    required this.progress,
  });

  final StepStatus status;
  final Color color;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return switch (status) {
      StepStatus.running => SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            value: (progress ?? 0.35).clamp(0.0, 1.0),
            strokeWidth: 2,
            color: color,
            backgroundColor: cs.outlineVariant,
          ),
        ),
      StepStatus.done => Icon(
          Icons.check_circle_rounded,
          size: 16,
          color: cs.tertiary,
        ),
      StepStatus.failed => Icon(
          Icons.error_outline_rounded,
          size: 16,
          color: cs.error,
        ),
      StepStatus.cancelled => Icon(
          Icons.remove_circle_outline_rounded,
          size: 16,
          color: cs.onSurfaceVariant,
        ),
      StepStatus.queued || StepStatus.waitingForUser => Icon(
          Icons.schedule_rounded,
          size: 16,
          color: cs.onSurfaceVariant,
        ),
    };
  }
}

final class _MatchBanner extends StatelessWidget {
  const _MatchBanner({required this.step});

  final FlightMatchStep step;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            cs.secondary.withValues(alpha: 0.16),
            cs.tertiary.withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.secondary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: cs.secondary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'BEST MATCH',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: cs.secondary,
                  ),
                ),
              ),
              _HeadlessPill(
                label: '${step.onTimePercent}% on-time',
                color: cs.tertiary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cs.secondary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: cs.secondary.withValues(alpha: 0.26),
                  ),
                ),
                child: Text(
                  step.flightCode.split('-').first,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: cs.secondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${step.airline} ${step.flightCode}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${step.departure} → ${step.arrival} · Non-stop',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    _inr(step.priceInr),
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: cs.onSurface,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'per adult',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _HeadlessPill(
                label: 'Saves ${_inr(step.savingsInr)}',
                color: cs.tertiary,
              ),
              _HeadlessPill(label: 'Non-stop', color: cs.onSurfaceVariant),
            ],
          ),
        ],
      ),
    );
  }
}

final class _HeadlessPill extends StatelessWidget {
  const _HeadlessPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

final class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.step, required this.onRetry});

  final ErrorStep step;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.error.withValues(alpha: 0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline_rounded, size: 18, color: cs.error),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Run failed',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  step.message,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (step.code != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    step.code!,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: cs.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

final class _PlainStep extends StatelessWidget {
  const _PlainStep({required this.step});

  final AgentStep step;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text(
        step.displayLabel,
        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
      ),
    );
  }
}

String _toolStateLabel(ToolCallStep step) {
  return switch (step.status) {
    StepStatus.queued => 'Queued',
    StepStatus.running => step.progress == null
        ? 'Running'
        : 'Running · ${(step.progress! * 100).round()}%',
    StepStatus.waitingForUser => 'Waiting',
    StepStatus.done => 'Completed',
    StepStatus.failed => 'Failed',
    StepStatus.cancelled => 'Cancelled',
  };
}

String _toolCode(String name) {
  final normalized = name.toLowerCase();
  if (normalized.contains('indigo')) return '6E';
  if (normalized.contains('air_india')) return 'AI';
  if (normalized.contains('akasa')) return 'QP';
  if (normalized.contains('coupon')) return 'CP';
  if (normalized.contains('baggage')) return 'BG';
  if (normalized.contains('ontime')) return 'OT';
  if (normalized.contains('seat')) return 'ST';
  if (normalized.contains('refund')) return 'RF';
  return 'FX';
}

Color _toolTint(String name, ColorScheme cs) {
  final normalized = name.toLowerCase();
  if (normalized.contains('indigo')) return cs.secondary;
  if (normalized.contains('air_india')) return cs.error;
  if (normalized.contains('akasa')) {
    return cs.brightness == Brightness.dark
        ? const Color(0xFFFB923C)
        : const Color(0xFFC2410C);
  }
  return cs.onSurfaceVariant;
}

String _inr(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return '₹$digits';
  final lastThree = digits.substring(digits.length - 3);
  final head = digits.substring(0, digits.length - 3);
  final buffer = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) buffer.write(',');
    buffer.write(head[i]);
  }
  return '₹$buffer,$lastThree';
}
