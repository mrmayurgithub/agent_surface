import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../headless.dart';
import 'agent_glyphs.dart';
import 'agent_surface_theme.dart';

/// Collapsible *"Thinking… 2.4s"* → *"Thought for 4s"* preset built on
/// [ReasoningStream.builder].
///
/// Overridable via [headerBuilder] and [contentBuilder].
final class ReasoningAccordion extends StatelessWidget {
  const ReasoningAccordion({
    super.key,
    ReasoningStep? step,
    String? stepId,
    this.controller,
    this.initiallyExpanded = false,
    this.autoCollapseOnDone = true,
    this.onExpandedChanged,
    this.headerBuilder,
    this.contentBuilder,
  })  : assert(
          step != null || stepId != null,
          'Provide either `step` or `stepId` to ReasoningAccordion.',
        ),
        _step = step,
        _stepId = stepId;

  final ReasoningStep? _step;
  final String? _stepId;
  final AgentRunController? controller;
  final bool initiallyExpanded;
  final bool autoCollapseOnDone;
  final ValueChanged<bool>? onExpandedChanged;

  /// Optional override for the clickable header row.
  final Widget Function(
    BuildContext context,
    ReasoningStep step,
    ReasoningStreamUiState ui,
  )? headerBuilder;

  /// Optional override for the expanded reasoning body.
  final Widget Function(
    BuildContext context,
    ReasoningStep step,
    ReasoningStreamUiState ui,
  )? contentBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return ReasoningStream.builder(
      step: _step,
      stepId: _stepId,
      controller: controller,
      initiallyExpanded: initiallyExpanded,
      autoCollapseOnDone: autoCollapseOnDone,
      onExpandedChanged: onExpandedChanged,
      builder: (context, step, ui) {
        final isRunning = step.status == StepStatus.running;
        final headerText = _buildHeaderLabel(step, ui, theme.strings);
        final hasContent = step.content.trim().isNotEmpty;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.elevatedSurfaceColor,
            borderRadius: BorderRadius.circular(theme.cardRadius),
            border: Border.all(color: theme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (headerBuilder != null)
                headerBuilder!(context, step, ui)
              else
                _ReasoningHeaderAction(
                  enabled: hasContent,
                  expanded: hasContent ? ui.isExpanded : null,
                  label: headerText,
                  borderRadius: BorderRadius.circular(theme.cardRadius),
                  focusColor: theme.accentColor,
                  onTap: hasContent ? ui.toggle : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: <Widget>[
                          AgentStepStatusIcon(status: step.status, size: 15),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              headerText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                tabularNumbers: true,
                                color: isRunning
                                    ? theme.textPrimaryColor
                                    : theme.textSecondaryColor,
                              ),
                            ),
                          ),
                          if (hasContent) ...<Widget>[
                            const SizedBox(width: 6),
                            AgentChevron(
                              color: theme.textMutedColor,
                              turns: ui.isExpanded ? 0.5 : 0.0,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              AnimatedSize(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: ui.isExpanded && hasContent
                    ? (contentBuilder != null
                        ? contentBuilder!(context, step, ui)
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                            child: Container(
                              padding: const EdgeInsets.only(top: 8),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(color: theme.borderColor),
                                ),
                              ),
                              child: Text(
                                step.content.trim(),
                                style: theme.textStyle(
                                  fontSize: 12.5,
                                  height: 1.48,
                                  color: theme.textSecondaryColor,
                                ),
                              ),
                            ),
                          ))
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }

  String _buildHeaderLabel(
    ReasoningStep step,
    ReasoningStreamUiState ui,
    AgentSurfaceStrings strings,
  ) {
    final summary = step.summary?.trim();
    final elapsedText = strings.durationFormatter != null
        ? strings.durationFormatter!(
            ui.elapsed,
            precise: step.status == StepStatus.running,
          )
        : ui.formattedElapsed;
    switch (step.status) {
      case StepStatus.running:
        return strings.thinkingLabel(elapsedText, summary);
      case StepStatus.done:
        return strings.thoughtForLabel(elapsedText, summary);
      case StepStatus.cancelled:
        return strings.stoppedThinkingLabel(elapsedText);
      case StepStatus.failed:
        return strings.reasoningInterrupted;
      case StepStatus.queued:
      case StepStatus.waitingForUser:
        return (summary != null && summary.isNotEmpty)
            ? summary
            : strings.waiting;
    }
  }
}

final class _ReasoningHeaderAction extends StatefulWidget {
  const _ReasoningHeaderAction({
    required this.enabled,
    required this.label,
    required this.borderRadius,
    required this.focusColor,
    required this.child,
    this.expanded,
    this.onTap,
  });

  final bool enabled;
  final bool? expanded;
  final String label;
  final BorderRadius borderRadius;
  final Color focusColor;
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_ReasoningHeaderAction> createState() => _ReasoningHeaderActionState();
}

final class _ReasoningHeaderActionState extends State<_ReasoningHeaderAction> {
  static const Map<ShortcutActivator, Intent> _shortcuts =
      <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  bool _focused = false;

  void _invoke() {
    if (widget.enabled) widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    return Semantics(
      button: active,
      expanded: widget.expanded,
      label: widget.label,
      onTap: active ? _invoke : null,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: active,
        mouseCursor: active ? SystemMouseCursors.click : MouseCursor.defer,
        shortcuts: _shortcuts,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _invoke();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) {
              _invoke();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: active ? _invoke : null,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: _focused && active
                ? BoxDecoration(
                    borderRadius: widget.borderRadius,
                    border: Border.all(color: widget.focusColor, width: 2),
                  )
                : const BoxDecoration(),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
