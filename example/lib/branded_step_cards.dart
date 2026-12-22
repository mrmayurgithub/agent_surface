import 'package:agent_surface/presets.dart';
import 'package:flutter/widgets.dart';

import 'demo_steps.dart';

/// Partial-ejection `stepBuilder` passed to `AssistantHost(stepBuilder: ...)`.
///
/// Demonstrates the core moat: keep `AssistantPill`, `ReasoningAccordion`, and
/// the sheet chrome out of the box, while ejecting ONLY tool cards and custom
/// [FlightMatchStep] cards into rich airline-branded UI.
Widget? buildBrandedPartialEjectionStep(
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
  // Return null to keep default ReasoningAccordion & ErrorStep presets!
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
      builder: (context, live, elapsed) {
        final isRunning = live.status == StepStatus.running;
        final isFailed = live.status == StepStatus.failed;
        final progress = live.progress;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isFailed
                  ? theme.errorColor.withValues(alpha: 0.45)
                  : brand.color.withValues(alpha: isRunning ? 0.45 : 0.22),
            ),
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
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: brand.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        brand.code,
                        style: theme.textStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: brand.color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        live.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AgentStepStatusIcon(status: live.status, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      formatAgentDuration(elapsed, precise: isRunning),
                      style: theme.textStyle(
                        fontSize: 11.5,
                        tabularNumbers: true,
                        color: theme.textMutedColor,
                      ),
                    ),
                  ],
                ),
                if (progress != null && isRunning)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 5,
                        child: Stack(
                          children: <Widget>[
                            Container(
                              color: brand.color.withValues(alpha: 0.14),
                            ),
                            FractionallySizedBox(
                              widthFactor: progress.clamp(0.0, 1.0),
                              child: Container(color: brand.color),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (isFailed && live.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      live.error.toString(),
                      style: theme.textStyle(
                        fontSize: 12,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            theme.accentColor.withValues(alpha: 0.14),
            theme.successColor.withValues(alpha: 0.10),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.accentColor.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'TOP MATCH · ${step.onTimePercent}% ON-TIME',
                    style: theme.textStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: theme.accentColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${step.airline} ${step.flightCode}',
                    style: theme.textStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${step.departure} → ${step.arrival} · Save ₹${step.savingsInr}',
                    style: theme.textStyle(
                      fontSize: 12.5,
                      color: theme.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.accentColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '₹${step.priceInr}',
                style: theme.textStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.brightness == Brightness.dark
                      ? const Color(0xFF09090B)
                      : const Color(0xFFFFFFFF),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

({String code, Color color}) _brandFor(
  String toolName,
  Color fallback, {
  required bool isDark,
}) {
  if (toolName.contains('indigo')) {
    return (
      code: '6E',
      color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
    );
  }
  if (toolName.contains('air_india')) {
    return (
      code: 'AI',
      color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
    );
  }
  if (toolName.contains('akasa')) {
    return (
      code: 'QP',
      color: isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
    );
  }
  return (code: 'TOOL', color: fallback);
}
