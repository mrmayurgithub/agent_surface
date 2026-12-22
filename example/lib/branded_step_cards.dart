import 'package:agent_surface/presets.dart';
import 'package:flutter/widgets.dart';

import 'demo_steps.dart';
import 'grocery_catalog.dart';

/// Custom `stepBuilder` passed to `AssistantHost(stepBuilder: ...)`.
///
/// Overrides only tool calls and [SubstitutionStep] cards with Basket aisle
/// styling. Reasoning, errors, the pill, and the sheet chrome keep presets.
Widget? buildCustomStepCard(
  BuildContext context,
  AgentStep step,
  int index,
) {
  if (step is ReasoningStep && step.summary == 'Substituting fresh cream') {
    return ReasoningAccordion(
      step: step,
      initiallyExpanded: true,
      autoCollapseOnDone: false,
    );
  }
  if (step is SubstitutionStep) {
    return _CustomSubstitutionCard(step: step);
  }
  if (step is ToolCallStep) {
    return _CustomAisleToolCard(step: step);
  }
  return null;
}

final class _CustomAisleToolCard extends StatelessWidget {
  const _CustomAisleToolCard({required this.step});

  final ToolCallStep step;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final aisle = _aisleBadgeFor(step.name, theme.accentColor, isDark: isDark);

    return ToolCall.builder(
      step: step,
      builder: (context, current, elapsed) {
        final isRunning = current.status == StepStatus.running;
        final isFailed = current.status == StepStatus.failed;
        final progress = current.progress;
        final borderColor = isFailed
            ? theme.errorColor.withValues(alpha: 0.45)
            : isRunning
                ? aisle.color.withValues(alpha: 0.38)
                : theme.borderColor;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: aisle.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: aisle.color.withValues(alpha: 0.24),
                        ),
                      ),
                      child: Text(
                        aisle.code,
                        style: theme.textStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: aisle.color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            current.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _statusLabel(current),
                            style: theme.textStyle(
                              fontSize: 10.5,
                              tabularNumbers: true,
                              color: theme.textMutedColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AgentStepStatusIcon(status: current.status, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      formatAgentDuration(elapsed, precise: isRunning),
                      style: theme.textStyle(
                        fontSize: 10.5,
                        tabularNumbers: true,
                        color: theme.textMutedColor,
                      ),
                    ),
                  ],
                ),
                if (progress != null && isRunning)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 4,
                        child: Stack(
                          children: <Widget>[
                            ColoredBox(color: theme.borderColor),
                            FractionallySizedBox(
                              widthFactor: progress.clamp(0.0, 1.0),
                              child: ColoredBox(color: aisle.color),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (isFailed && current.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      current.error.toString(),
                      style: theme.textStyle(
                        fontSize: 11.5,
                        color: theme.errorColor,
                      ),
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

final class _CustomSubstitutionCard extends StatelessWidget {
  const _CustomSubstitutionCard({required this.step});

  final SubstitutionStep step;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onPrice = isDark ? const Color(0xFF06121F) : const Color(0xFFFFFFFF);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            theme.warningColor.withValues(alpha: 0.12),
            theme.accentColor.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.warningColor.withValues(alpha: 0.36)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.warningColor,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'SUBSTITUTION',
                  style: theme.textStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: theme.warningColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Out of stock: ${step.unavailableItem}',
                        style: theme.textStyle(
                          fontSize: 11.5,
                          color: theme.textMutedColor,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.replacementItem,
                        style: theme.textStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step.reason,
                        style: theme.textStyle(
                          fontSize: 11.5,
                          color: theme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: theme.accentColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    formatInr(step.priceInr),
                    style: theme.textStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      tabularNumbers: true,
                      color: onPrice,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _statusLabel(ToolCallStep step) {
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

({String code, Color color}) _aisleBadgeFor(
  String toolName,
  Color fallback, {
  required bool isDark,
}) {
  final normalized = toolName.toLowerCase();
  if (normalized.contains('dairy') || normalized.contains('cream')) {
    return (
      code: 'DAIRY',
      color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
    );
  }
  if (normalized.contains('vegetable') || normalized.contains('produce')) {
    return (
      code: 'PRODUCE',
      color: isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
    );
  }
  if (normalized.contains('pantry') || normalized.contains('staple')) {
    return (
      code: 'PANTRY',
      color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
    );
  }
  return (code: 'STORE', color: fallback);
}
