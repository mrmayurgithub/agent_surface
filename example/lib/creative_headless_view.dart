import 'package:agent_surface/headless.dart';
import 'package:flutter/material.dart';

import 'demo_steps.dart';

/// Bespoke YC-startup editorial UI built 100% on Layer 1 (`headless.dart`).
///
/// Uses ZERO Layer 2 preset widgets — proves creative design teams have
/// complete freedom over typography, layout, motion, and brand personality.
final class CreativeHeadlessView extends StatelessWidget {
  const CreativeHeadlessView({
    super.key,
    required this.controller,
    required this.onRunSearch,
    required this.onRunError,
  });

  final AgentRunController controller;
  final VoidCallback onRunSearch;
  final VoidCallback onRunError;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: <Widget>[
        // Dynamic-Island-inspired top status capsule built strictly on AgentStatus.builder.
        AgentStatus.builder(
          controller: controller,
          liveElapsed: true,
          builder: (context, state, elapsed) {
            final running = state.isRunning;
            final accent = switch (state.status) {
              AgentRunStatus.running => const Color(0xFF8B5CF6),
              AgentRunStatus.completed => const Color(0xFF10B981),
              AgentRunStatus.failed => const Color(0xFFEF4444),
              _ => const Color(0xFFA1A1AA),
            };
            final statusLabel = switch (state.status) {
              AgentRunStatus.idle => 'IDLE',
              AgentRunStatus.running => 'RUNNING',
              AgentRunStatus.waitingForUser => 'WAITING',
              AgentRunStatus.completed => 'DONE',
              AgentRunStatus.failed => 'FAILED',
              AgentRunStatus.cancelled => 'CANCELLED',
            };

            return AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? <Color>[
                          const Color(0xFF18181B),
                          accent.withValues(alpha: running ? 0.22 : 0.10),
                        ]
                      : <Color>[
                          const Color(0xFF0F172A),
                          const Color(0xFF1E1B4B),
                        ],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: accent.withValues(alpha: running ? 0.65 : 0.25),
                  width: 1.2,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: accent.withValues(alpha: running ? 0.22 : 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: accent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatAgentDuration(elapsed, precise: running),
                        style: const TextStyle(
                          fontSize: 12,
                          fontFeatures: <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                          color: Color(0xFFA1A1AA),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    state.activeHeadline.isEmpty
                        ? 'Flight Concierge'
                        : state.activeHeadline,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: Color(0xFFFAFAFA),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Compares fares, punctuality, and baggage rules across airlines.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFFA1A1AA),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF8B5CF6),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: onRunSearch,
                        icon: const Icon(Icons.auto_awesome, size: 16),
                        label: const Text('Run Concierge'),
                      ),
                      const SizedBox(width: 8),
                      if (running)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFFCA5A5),
                            side: const BorderSide(color: Color(0x55FCA5A5)),
                          ),
                          onPressed: controller.cancelRun,
                          child: const Text('Stop'),
                        )
                      else
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white70,
                            side: const BorderSide(color: Colors.white24),
                          ),
                          onPressed: onRunError,
                          child: const Text('Test Error'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),

        const SizedBox(height: 18),

        // Editorial step feed built strictly on AgentTimeline.builder.
        AgentTimeline.builder(
          controller: controller,
          builder: (context, state, steps) {
            if (steps.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(
                  children: <Widget>[
                    Icon(Icons.layers_outlined, size: 32, color: cs.primary),
                    const SizedBox(height: 10),
                    Text(
                      'Tap "Run Concierge" above',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Start a search to watch live reasoning and airline fare checks.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final step in steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: switch (step) {
                      ReasoningStep() => _EditorialReasoningCard(
                          step: step,
                          controller: controller,
                        ),
                      ToolCallStep() => _EditorialToolPill(
                          step: step,
                          controller: controller,
                        ),
                      FlightMatchStep() => _EditorialMatchBanner(step: step),
                      ErrorStep() => Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cs.errorContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            step.message,
                            style: TextStyle(
                              color: cs.onErrorContainer,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      _ => Text(step.displayLabel),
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

final class _EditorialReasoningCard extends StatelessWidget {
  const _EditorialReasoningCard({
    required this.step,
    required this.controller,
  });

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
        final words = r.content.trim().isEmpty
            ? 0
            : r.content.trim().split(RegExp(r'\s+')).length;
        return GestureDetector(
          onTap: ui.toggle,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.psychology_alt_outlined,
                      size: 18,
                      color: Color(0xFF8B5CF6),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.summary ?? 'Reasoning',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Text(
                      '$words words · ${ui.formattedElapsed}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      ui.isExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
                if (ui.isExpanded && r.content.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    '${r.content.trim()}${r.status == StepStatus.running ? ' ▍' : ''}',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: cs.onSurfaceVariant,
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

final class _EditorialToolPill extends StatelessWidget {
  const _EditorialToolPill({
    required this.step,
    required this.controller,
  });

  final ToolCallStep step;
  final AgentRunController controller;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ToolCall.builder(
      step: step,
      controller: controller,
      builder: (context, t, elapsed) {
        final running = t.status == StepStatus.running;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: t.status == StepStatus.failed
                  ? cs.error
                  : cs.outlineVariant,
            ),
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 20,
                height: 20,
                child: running
                    ? CircularProgressIndicator(
                        value: t.progress,
                        strokeWidth: 2.4,
                        color: const Color(0xFF8B5CF6),
                      )
                    : Icon(
                        t.status == StepStatus.failed
                            ? Icons.error_outline
                            : Icons.check_circle,
                        size: 20,
                        color: t.status == StepStatus.failed
                            ? cs.error
                            : const Color(0xFF10B981),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      t.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (t.status == StepStatus.failed && t.error != null)
                      Text(
                        t.error.toString(),
                        style: TextStyle(fontSize: 11.5, color: cs.error),
                      ),
                  ],
                ),
              ),
              Text(
                formatAgentDuration(elapsed, precise: running),
                style: TextStyle(
                  fontSize: 11.5,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _EditorialMatchBanner extends StatelessWidget {
  const _EditorialMatchBanner({required this.step});

  final FlightMatchStep step;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF4F46E5), Color(0xFF7C3AED)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'CONCIERGE RECOMMENDATION',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${step.airline} ${step.flightCode} · ${step.departure} → ${step.arrival}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  '${step.onTimePercent}% on-time · Save ₹${step.savingsInr}',
                  style: const TextStyle(fontSize: 12.5, color: Colors.white70),
                ),
              ],
            ),
          ),
          Text(
            '₹${step.priceInr}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
