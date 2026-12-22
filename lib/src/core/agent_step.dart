import 'dart:collection';
import 'package:meta/meta.dart';

/// Overall lifecycle status of an [AgentRunController] run.
enum AgentRunStatus {
  /// No active run; initial or reset state.
  idle,

  /// The agent is actively thinking or executing tools.
  running,

  /// Paused waiting for human-in-the-loop input (reserved for v0.2 approvals).
  waitingForUser,

  /// The run finished successfully.
  completed,

  /// The run terminated due to an unrecovered error.
  failed,

  /// The run was cancelled by the user or host application.
  cancelled,
}

/// Lifecycle status of an individual [AgentStep].
enum StepStatus {
  /// Scheduled to run, not yet started.
  queued,

  /// Actively executing or streaming deltas.
  running,

  /// Waiting for user confirmation or input.
  waitingForUser,

  /// Completed successfully.
  done,

  /// Failed with an error.
  failed,

  /// Cancelled before completion.
  cancelled,
}

/// Immutable, extensible base class for steps in an agent run timeline.
///
/// Built-in subtypes are [ReasoningStep], [ToolCallStep], and [ErrorStep].
/// Teams can subclass [AgentStep] to render custom domain steps in headless
/// or preset timelines without breaking exhaustiveness across minor releases.
@immutable
abstract class AgentStep {
  const AgentStep({
    required this.id,
    required this.status,
    required this.startedAt,
    this.endedAt,
  });

  /// Unique identifier for this step within a run.
  final String id;

  /// Current lifecycle status of this step.
  final StepStatus status;

  /// Timestamp when the step started.
  final DateTime startedAt;

  /// Timestamp when the step reached a terminal state, or `null` if active.
  final DateTime? endedAt;

  /// Short human-readable label used for automatic headline derivation.
  String get displayLabel;

  /// Whether this step is still in progress.
  bool get isActive =>
      status == StepStatus.queued ||
      status == StepStatus.running ||
      status == StepStatus.waitingForUser;

  /// Whether this step has finished (done, failed, or cancelled).
  bool get isTerminal => !isActive;

  /// Elapsed duration measured against [endedAt] if finished, or [now] if active.
  Duration elapsedAt(DateTime now) {
    final end = endedAt ?? now;
    final diff = end.difference(startedAt);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Convenience elapsed duration using `DateTime.now()` when still active.
  Duration get elapsed => elapsedAt(DateTime.now());

  /// Returns a copy of this step marked cancelled at [endedAt].
  AgentStep markCancelled(DateTime endedAt);
}

/// A streaming or completed chain-of-thought / reasoning step.
@immutable
final class ReasoningStep extends AgentStep {
  const ReasoningStep({
    required super.id,
    required super.status,
    required super.startedAt,
    super.endedAt,
    this.summary,
    this.content = '',
  });

  /// Optional short summary shown in collapsed headers (e.g. "Comparing routes").
  final String? summary;

  /// Accumulated reasoning text streamed so far.
  final String content;

  @override
  String get displayLabel {
    final s = summary?.trim();
    if (s != null && s.isNotEmpty) return s;
    return status == StepStatus.running ? 'Thinking…' : 'Thought';
  }

  ReasoningStep copyWith({
    StepStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    bool clearEndedAt = false,
    String? summary,
    bool clearSummary = false,
    String? content,
  }) {
    return ReasoningStep(
      id: id,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      summary: clearSummary ? null : (summary ?? this.summary),
      content: content ?? this.content,
    );
  }

  @override
  ReasoningStep markCancelled(DateTime endedAt) {
    if (isTerminal) return this;
    return copyWith(status: StepStatus.cancelled, endedAt: endedAt);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReasoningStep &&
            other.id == id &&
            other.status == status &&
            other.startedAt == startedAt &&
            other.endedAt == endedAt &&
            other.summary == summary &&
            other.content == content);
  }

  @override
  int get hashCode =>
      Object.hash(id, status, startedAt, endedAt, summary, content);
}

/// A tool invocation step (e.g. searching flights, querying a database).
@immutable
final class ToolCallStep extends AgentStep {
  ToolCallStep({
    required super.id,
    required this.name,
    required super.status,
    required super.startedAt,
    super.endedAt,
    String? label,
    Map<String, Object?>? args,
    this.result,
    this.error,
    this.progress,
  })  : label = label ?? name,
        args = args == null
            ? const <String, Object?>{}
            : UnmodifiableMapView<String, Object?>(
                Map<String, Object?>.of(args),
              );

  /// Machine-readable tool identifier (e.g. `search_flights`).
  final String name;

  /// Human-readable label shown in UI (e.g. `Searching IndiGo flights…`).
  final String label;

  /// Immutable arguments passed to the tool.
  final Map<String, Object?> args;

  /// Optional tool result once completed.
  final Object? result;

  /// Optional error if the tool failed.
  final Object? error;

  /// Optional normalized progress in `[0.0, 1.0]`.
  final double? progress;

  @override
  String get displayLabel => label;

  ToolCallStep copyWith({
    String? label,
    StepStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    bool clearEndedAt = false,
    Map<String, Object?>? args,
    Object? result,
    bool clearResult = false,
    Object? error,
    bool clearError = false,
    double? progress,
    bool clearProgress = false,
  }) {
    return ToolCallStep(
      id: id,
      name: name,
      label: label ?? this.label,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      args: args ?? this.args,
      result: clearResult ? null : (result ?? this.result),
      error: clearError ? null : (error ?? this.error),
      progress: clearProgress ? null : (progress ?? this.progress),
    );
  }

  @override
  ToolCallStep markCancelled(DateTime endedAt) {
    if (isTerminal) return this;
    return copyWith(status: StepStatus.cancelled, endedAt: endedAt);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ToolCallStep &&
            other.id == id &&
            other.name == name &&
            other.label == label &&
            other.status == status &&
            other.startedAt == startedAt &&
            other.endedAt == endedAt &&
            other.result == result &&
            other.error == error &&
            other.progress == progress &&
            _mapEquals(other.args, args));
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        label,
        status,
        startedAt,
        endedAt,
        result,
        error,
        progress,
        Object.hashAllUnordered(
          args.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// An error step recorded in the run timeline.
@immutable
final class ErrorStep extends AgentStep {
  const ErrorStep({
    required super.id,
    required this.message,
    required super.startedAt,
    super.endedAt,
    this.code,
    this.recoverable = true,
  }) : super(status: StepStatus.failed);

  /// Human-readable error message.
  final String message;

  /// Optional machine-readable error code.
  final String? code;

  /// Whether the agent or user can retry/recover from this error.
  final bool recoverable;

  @override
  String get displayLabel => message;

  @override
  ErrorStep markCancelled(DateTime endedAt) => this;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ErrorStep &&
            other.id == id &&
            other.message == message &&
            other.code == code &&
            other.recoverable == recoverable &&
            other.startedAt == startedAt &&
            other.endedAt == endedAt);
  }

  @override
  int get hashCode =>
      Object.hash(id, message, code, recoverable, startedAt, endedAt);
}

bool _mapEquals(Map<String, Object?> a, Map<String, Object?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
