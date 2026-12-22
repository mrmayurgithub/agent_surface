import 'package:meta/meta.dart';

import 'agent_step.dart';

/// Typed event protocol accepted by `AgentRunController.bindEvents`.
///
/// Custom backends can emit these directly in `v0.1.0`, and provider stream
/// adapters (OpenAI, Anthropic, Gemini, AG-UI) will emit them in `v0.2.0`.
@immutable
sealed class AgentEvent {
  const AgentEvent();
}

final class RunStartedEvent extends AgentEvent {
  const RunStartedEvent({this.headline});
  final String? headline;
}

final class HeadlineUpdatedEvent extends AgentEvent {
  const HeadlineUpdatedEvent(this.headline);
  final String? headline;
}

final class ReasoningStartedEvent extends AgentEvent {
  const ReasoningStartedEvent({this.id, this.summary});
  final String? id;
  final String? summary;
}

final class ReasoningDeltaEvent extends AgentEvent {
  const ReasoningDeltaEvent(this.delta, {this.id});
  final String delta;
  final String? id;
}

final class ReasoningFinishedEvent extends AgentEvent {
  const ReasoningFinishedEvent({this.id, this.summary});
  final String? id;
  final String? summary;
}

final class ToolCallStartedEvent extends AgentEvent {
  const ToolCallStartedEvent({
    this.id,
    required this.name,
    this.label,
    this.args,
  });

  final String? id;
  final String name;
  final String? label;
  final Map<String, Object?>? args;
}

final class ToolCallUpdatedEvent extends AgentEvent {
  const ToolCallUpdatedEvent(this.id, {this.progress, this.label});
  final String id;
  final double? progress;
  final String? label;
}

final class ToolCallFinishedEvent extends AgentEvent {
  const ToolCallFinishedEvent(this.id, {this.result});
  final String id;
  final Object? result;
}

final class ToolCallFailedEvent extends AgentEvent {
  const ToolCallFailedEvent(this.id, this.error);
  final String id;
  final Object error;
}

final class StepAddedEvent extends AgentEvent {
  const StepAddedEvent(this.step);
  final AgentStep step;
}

final class StepUpdatedEvent extends AgentEvent {
  const StepUpdatedEvent(this.step);
  final AgentStep step;
}

final class RunCompletedEvent extends AgentEvent {
  const RunCompletedEvent({this.headline});
  final String? headline;
}

final class RunFailedEvent extends AgentEvent {
  const RunFailedEvent(this.error, {this.code, this.recoverable = true});
  final Object error;
  final String? code;
  final bool recoverable;
}

final class RunCancelledEvent extends AgentEvent {
  const RunCancelledEvent();
}
