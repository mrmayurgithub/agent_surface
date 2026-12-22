import 'package:agent_surface/presets.dart';
import 'package:flutter/widgets.dart';

import 'demo_steps.dart';

/// Custom `stepBuilder` passed to `AssistantHost(stepBuilder: ...)`.
///
/// Replaces only tool cards and [FlightMatchStep] cards with airline-coded
/// UI. Reasoning, errors, the pill, and the sheet chrome keep their presets.
Widget? buildCustomStepCard(
  BuildContext context,
  AgentStep step,
  int index,
) {
  if (step is FlightMatchStep) {
    return _BrandedFlightMatchCard(step: step);
  }
  if (step is ToolCallStep) {
    return _BrandedAirlineToolCard(step: step);
  }
  // Return null to keep the default ReasoningAccordion and ErrorStep presets.
  return null;
}

final class _BrandedAirlineToolCard extends StatelessWidget {
  const _BrandedAirlineToolCard({required this.step});

  final ToolCallStep step;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final brand = _brandFor(step.name, theme.accentColor, isDark: isDark);

    return ToolCall.builder(
      step: step,
      builder: (context, current, elapsed) {
        final isRunning = current.status == StepStatus.running;
        final isFailed = current.status == StepStatus.failed;
        final progress = current.progress;
        final borderColor = isFailed
            ? theme.errorColor.withValues(alpha: 0.45)
            : isRunning
                ? brand.color.withValues(alpha: 0.38)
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
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: brand.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: brand.color.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Text(
                        brand.code,
                        style: theme.textStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: brand.color,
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
                            _statusLabel(current, isRunning),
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
                              child: ColoredBox(color: brand.color),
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

final class _BrandedFlightMatchCard extends StatelessWidget {
  const _BrandedFlightMatchCard({required this.step});

  final FlightMatchStep step;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final brand = _brandFor(step.airline, theme.accentColor, isDark: isDark);
    final onPrice = isDark ? const Color(0xFF06121F) : const Color(0xFFFFFFFF);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            theme.accentColor.withValues(alpha: 0.13),
            theme.successColor.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.accentColor.withValues(alpha: 0.36)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.accentColor,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'TOP MATCH',
                      style: theme.textStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: theme.accentColor,
                      ),
                    ),
                  ],
                ),
                _MatchPill(
                  label: '${step.onTimePercent}% on-time',
                  color: theme.successColor,
                  background: theme.successColor.withValues(alpha: 0.14),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: brand.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: brand.color.withValues(alpha: 0.26),
                    ),
                  ),
                  child: Text(
                    step.flightCode.split('-').first,
                    style: theme.textStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                      color: brand.color,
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
                        '${step.airline} ${step.flightCode}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${step.departure} → ${step.arrival} · Non-stop',
                        style: theme.textStyle(
                          fontSize: 11.5,
                          tabularNumbers: true,
                          color: theme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.accentColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _inr(step.priceInr),
                    style: theme.textStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      tabularNumbers: true,
                      color: onPrice,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _MatchPill(
                  label: 'Save ${_inr(step.savingsInr)}',
                  color: theme.successColor,
                  background: theme.successColor.withValues(alpha: 0.14),
                ),
                _MatchPill(
                  label: 'Non-stop',
                  color: theme.textSecondaryColor,
                  background: theme.borderColor.withValues(alpha: 0.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final class _MatchPill extends StatelessWidget {
  const _MatchPill({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: theme.textStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          tabularNumbers: true,
          color: color,
        ),
      ),
    );
  }
}

String _statusLabel(ToolCallStep step, bool isRunning) {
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

({String code, Color color}) _brandFor(
  String hint,
  Color fallback, {
  required bool isDark,
}) {
  final normalized = hint.toLowerCase();
  if (normalized.contains('indigo')) {
    return (
      code: '6E',
      color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
    );
  }
  if (normalized.contains('air_india') ||
      normalized.contains('air india')) {
    return (
      code: 'AI',
      color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
    );
  }
  if (normalized.contains('akasa')) {
    return (
      code: 'QP',
      color: isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
    );
  }
  return (code: 'TOOL', color: fallback);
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
