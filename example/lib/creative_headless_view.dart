import 'package:agent_surface/headless.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'demo_steps.dart';
import 'grocery_catalog.dart';

/// Headless workspace built only on `AgentStatus.builder`,
/// `AgentTimeline.builder`, `ReasoningStream.builder`, and `ToolCall.builder`.
final class CreativeHeadlessView extends StatelessWidget {
  const CreativeHeadlessView({
    super.key,
    required this.controller,
    required this.cart,
    required this.onRunBuild,
    required this.onRetry,
    required this.onRunError,
    required this.onOpenCart,
  });

  final AgentRunController controller;
  final BasketCart cart;
  final VoidCallback onRunBuild;
  final VoidCallback onRetry;
  final VoidCallback onRunError;
  final VoidCallback onOpenCart;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 160),
      children: <Widget>[
        _RunBar(
          controller: controller,
          onRun: onRunBuild,
          onError: onRunError,
        ),
        const SizedBox(height: 12),
        _CartSummaryStrip(cart: cart, onOpenCart: onOpenCart),
        const SizedBox(height: 18),
        AgentTimeline.builder(
          controller: controller,
          builder: (context, state, steps) {
            if (steps.isEmpty) {
              return _EmptyState(onRunBuild: onRunBuild);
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
                      SubstitutionStep() => _SubstitutionBanner(step: step),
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
            ? 'Paneer butter masala for 4'
            : state.activeHeadline;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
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
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: statusColor.withValues(alpha: running ? 0.42 : 0.22),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor,
                    ),
                  ),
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
                  fontSize: 17,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Checks dairy, vegetables, and pantry aisles and updates the cart.',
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
  });

  final bool running;
  final VoidCallback onPrimary;
  final VoidCallback? onError;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.2;

    final primary = FilledButton(
      onPressed: onPrimary,
      style: FilledButton.styleFrom(
        backgroundColor: running ? cs.error : cs.primary,
        foregroundColor: running ? cs.onError : cs.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: Text(
        running ? 'Stop' : 'Build cart',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final secondary = OutlinedButton(
      onPressed: onError,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: const Text(
        'Simulate failure',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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

    return Row(
      children: <Widget>[
        Expanded(child: primary),
        const SizedBox(width: 8),
        Expanded(child: secondary),
      ],
    );
  }
}

final class _CartSummaryStrip extends StatelessWidget {
  const _CartSummaryStrip({
    required this.cart,
    required this.onOpenCart,
  });

  final BasketCart cart;
  final VoidCallback onOpenCart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final count = cart.totalQuantity;
        final total = cart.totalInr;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.shopping_basket_outlined,
                size: 18,
                color: cs.onSurface,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  count == 0
                      ? 'Cart is empty'
                      : '$count ${count == 1 ? 'item' : 'items'} · ${formatInr(total)}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenCart,
                child: const Text('View cart'),
              ),
            ],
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
            fontSize: 11,
            color: cs.onSurfaceVariant,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

final class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRunBuild});

  final VoidCallback onRunBuild;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Ready to assemble ingredients',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap Build cart to run the Paneer butter masala for 4 workflow using only headless builders.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRunBuild,
            child: const Text('Start Paneer butter masala for 4'),
          ),
        ],
      ),
    );
  }
}

final class _ReasoningCard extends StatelessWidget {
  const _ReasoningCard({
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
      autoCollapseOnDone: false,
      builder: (context, current, ui) {
        final title = current.summary ??
            (current.isActive ? 'Thinking…' : 'Thought process');
        return Container(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: ui.toggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.notes_rounded,
                        size: 16,
                        color: cs.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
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
                      Icon(
                        ui.isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              if (ui.isExpanded && current.content.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      current.content,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _ToolCard extends StatelessWidget {
  const _ToolCard({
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
      builder: (context, current, elapsed) {
        final running = current.status == StepStatus.running;
        final failed = current.status == StepStatus.failed;
        final done = current.status == StepStatus.done;
        final color = failed
            ? cs.error
            : done
                ? cs.tertiary
                : cs.secondary;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: failed ? cs.error.withValues(alpha: 0.45) : cs.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    failed
                        ? Icons.error_outline_rounded
                        : done
                            ? Icons.check_circle_outline_rounded
                            : Icons.sync_rounded,
                    size: 16,
                    color: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      current.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatAgentDuration(elapsed, precise: running),
                    style: TextStyle(
                      fontSize: 11,
                      color: cs.onSurfaceVariant,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
              if (current.progress != null && running)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: current.progress!.clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: cs.outlineVariant,
                      color: color,
                    ),
                  ),
                ),
              if (failed && current.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    current.error.toString(),
                    style: TextStyle(fontSize: 12, color: cs.error),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _SubstitutionBanner extends StatelessWidget {
  const _SubstitutionBanner({required this.step});

  final SubstitutionStep step;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.secondary.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'SUBSTITUTION',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: cs.secondary,
                ),
              ),
              const Spacer(),
              Text(
                formatInr(step.priceInr),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Unavailable: ${step.unavailableItem}',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            step.replacementItem,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            step.reason,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

final class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.step,
    required this.onRetry,
  });

  final ErrorStep step;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            step.message,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: cs.onSurface,
            ),
          ),
          if (step.recoverable) ...<Widget>[
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Text(
        step.displayLabel,
        style: TextStyle(fontSize: 12.5, color: cs.onSurface),
      ),
    );
  }
}
