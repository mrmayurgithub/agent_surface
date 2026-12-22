import 'package:flutter/widgets.dart';

import '../../headless.dart';
import 'agent_glyphs.dart';
import 'agent_surface_theme.dart';
import 'reasoning_accordion.dart';

/// Optional per-step override callback for [AgentStepTimeline].
///
/// Return a custom [Widget] to override that specific step, or return `null` to
/// keep the default preset rendering.
typedef AgentStepOverrideBuilder = Widget? Function(
  BuildContext context,
  AgentStep step,
  int index,
);

/// Vertical activity timeline built on [AgentTimeline.builder],
/// [AgentStatus.builder], [AgentStepView.builder], [ReasoningAccordion], and
/// [ToolCall.builder].
final class AgentStepTimeline extends StatelessWidget {
  const AgentStepTimeline({
    super.key,
    this.controller,
    this.stepBuilder,
    this.toolSubtitleBuilder,
    this.emptyBuilder,
    this.onRetry,
    this.onReasoningExpandedChanged,
    this.expandActiveReasoning = false,
    this.showConnectors = false,
    this.animateEntries = true,
    this.spacing = 10.0,
  });

  /// Explicit controller override; falls back to [AgentRunScope.of].
  final AgentRunController? controller;

  /// Override any individual step by returning a widget; return `null` for the
  /// default.
  final AgentStepOverrideBuilder? stepBuilder;

  /// Optional subtitle rendered under a default [ToolCallStep] label (e.g. to
  /// display a 1-line `step.result` summary without overriding the whole tile).
  final Widget? Function(BuildContext context, ToolCallStep step)?
      toolSubtitleBuilder;

  /// Optional widget rendered when the run has no steps yet.
  final WidgetBuilder? emptyBuilder;

  /// Optional retry callback rendered on recoverable [ErrorStep] cards.
  final VoidCallback? onRetry;

  /// Optional callback forwarded to [ReasoningAccordion.onExpandedChanged].
  final ValueChanged<bool>? onReasoningExpandedChanged;

  /// Whether newly created reasoning steps start expanded.
  final bool expandActiveReasoning;

  /// When `true`, draws a vertical connector rail between steps.
  final bool showConnectors;

  /// When `true` (default), newly added steps fade and slide in.
  /// Set to `false` if your custom `stepBuilder` brings its own entrance
  /// animation to avoid double-animating.
  final bool animateEntries;

  /// Vertical gap between timeline items.
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);

    return AgentTimeline.builder(
      controller: controller,
      builder: (context, state, steps) {
        if (steps.isEmpty) {
          if (emptyBuilder != null) return emptyBuilder!(context);
          return AgentStatus.builder(
            controller: controller,
            builder: (context, liveState, _) {
              if (!liveState.isRunning) return const SizedBox.shrink();
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 72),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: <Widget>[
                      theme.runIndicatorBuilder
                              ?.call(context, liveState.status, 13) ??
                          AgentPulseDot(color: theme.accentColor, size: 7),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          liveState.activeHeadline.isEmpty
                              ? theme.strings.starting
                              : liveState.activeHeadline,
                          style: theme.textStyle(
                            fontSize: 13,
                            color: theme.textSecondaryColor,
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var i = 0; i < steps.length; i++)
              _buildRowWithOptionalEntrance(context, theme, steps[i], i),
          ],
        );
      },
    );
  }

  Widget _buildRowWithOptionalEntrance(
    BuildContext context,
    AgentSurfaceThemeData theme,
    AgentStep step,
    int index,
  ) {
    final row = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (index > 0)
          showConnectors
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(start: 19),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      width: 1.5,
                      height: spacing,
                      color: theme.borderColor,
                    ),
                  ),
                )
              : SizedBox(height: spacing),
        _buildStepItem(context, step, index),
      ],
    );
    if (!animateEntries) return row;
    return _AnimatedStepEntrance(
      key: ValueKey<String>('entrance_${step.id}'),
      child: row,
    );
  }

  Widget _buildStepItem(BuildContext context, AgentStep step, int index) {
    if (stepBuilder != null) {
      return AgentStepView<AgentStep>.builder(
        key: ValueKey<String>(step.id),
        stepId: step.id,
        initialStep: step,
        controller: controller,
        builder: (context, liveStep) {
          final custom = stepBuilder!(context, liveStep, index);
          if (custom != null) return custom;
          return _buildDefaultStep(context, liveStep);
        },
      );
    }
    return _buildDefaultStep(context, step);
  }

  Widget _buildDefaultStep(BuildContext context, AgentStep step) {
    if (step is ReasoningStep) {
      return ReasoningAccordion(
        key: ValueKey<String>(step.id),
        step: step,
        controller: controller,
        initiallyExpanded: expandActiveReasoning && step.isActive,
        onExpandedChanged: onReasoningExpandedChanged,
      );
    }

    if (step is ToolCallStep) {
      return _ToolCallPresetTile(
        key: ValueKey<String>(step.id),
        step: step,
        controller: controller,
        subtitleBuilder: toolSubtitleBuilder,
      );
    }

    if (step is ErrorStep) {
      return AgentStepView<ErrorStep>.builder(
        key: ValueKey<String>(step.id),
        stepId: step.id,
        initialStep: step,
        controller: controller,
        builder: (context, liveError) => _ErrorPresetTile(
          step: liveError,
          onRetry: onRetry,
        ),
      );
    }

    // Fallback for custom user-defined AgentStep subclasses.
    return AgentStepView<AgentStep>.builder(
      key: ValueKey<String>(step.id),
      stepId: step.id,
      initialStep: step,
      controller: controller,
      builder: (context, liveStep) {
        final theme = AgentSurfaceTheme.of(context);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.elevatedSurfaceColor,
            borderRadius: BorderRadius.circular(theme.cardRadius),
            border: Border.all(color: theme.borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: <Widget>[
                AgentStepStatusIcon(status: liveStep.status, size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    liveStep.displayLabel,
                    style: theme.textStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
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

final class _ToolCallPresetTile extends StatelessWidget {
  const _ToolCallPresetTile({
    super.key,
    required this.step,
    this.controller,
    this.subtitleBuilder,
  });

  final ToolCallStep step;
  final AgentRunController? controller;
  final Widget? Function(BuildContext context, ToolCallStep step)?
      subtitleBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);

    return ToolCall.builder(
      step: step,
      controller: controller,
      builder: (context, liveStep, elapsed) {
        final durationFormatter =
            theme.strings.durationFormatter ?? formatAgentDuration;
        final durationLabel = durationFormatter(
          elapsed,
          precise: liveStep.status == StepStatus.running,
        );
        final progress = liveStep.progress;
        final subtitle = subtitleBuilder?.call(context, liveStep);

        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.surfaceColor,
            borderRadius: BorderRadius.circular(theme.cardRadius),
            border: Border.all(
              color: liveStep.status == StepStatus.failed
                  ? theme.errorColor.withValues(alpha: 0.45)
                  : theme.borderColor,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    AgentStepStatusIcon(status: liveStep.status, size: 16),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            liveStep.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: liveStep.status == StepStatus.cancelled
                                  ? theme.textMutedColor
                                  : theme.textPrimaryColor,
                            ),
                          ),
                          if (subtitle != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: subtitle,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 32),
                      child: Text(
                        durationLabel,
                        textAlign: TextAlign.end,
                        style: theme.textStyle(
                          fontSize: 11.5,
                          tabularNumbers: true,
                          color: theme.textMutedColor,
                        ),
                      ),
                    ),
                  ],
                ),
                if (progress != null && liveStep.status == StepStatus.running)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: RepaintBoundary(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: SizedBox(
                          height: 4,
                          child: Stack(
                            children: <Widget>[
                              Container(color: theme.borderColor),
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                  end: progress.clamp(0.0, 1.0),
                                ),
                                duration: (MediaQuery.maybeDisableAnimationsOf(
                                            context) ??
                                        false)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                builder: (context, value, _) =>
                                    FractionallySizedBox(
                                  widthFactor: value,
                                  child: Container(color: theme.accentColor),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (liveStep.status == StepStatus.failed &&
                    liveStep.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      liveStep.error.toString(),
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

final class _AnimatedStepEntrance extends StatefulWidget {
  const _AnimatedStepEntrance({super.key, required this.child});

  final Widget child;

  @override
  State<_AnimatedStepEntrance> createState() => _AnimatedStepEntranceState();
}

final class _AnimatedStepEntranceState extends State<_AnimatedStepEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(_curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.value = 1.0;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

final class _ErrorPresetTile extends StatelessWidget {
  const _ErrorPresetTile({required this.step, this.onRetry});

  final ErrorStep step;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.errorColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(theme.cardRadius),
        border: Border.all(color: theme.errorColor.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            const AgentStepStatusIcon(
              status: StepStatus.failed,
              size: 16,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                step.message,
                style: theme.textStyle(
                  fontSize: 13,
                  color: theme.errorColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (step.recoverable && onRetry != null) ...<Widget>[
              const SizedBox(width: 8),
              Semantics(
                button: true,
                excludeSemantics: true,
                label: theme.strings.retryRunSemanticsLabel,
                onTap: onRetry,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRetry,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: theme.errorColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          theme.strings.retry,
                          style: theme.textStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.errorColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
