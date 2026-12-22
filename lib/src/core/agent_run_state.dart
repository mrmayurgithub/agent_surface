import 'dart:collection';
import 'package:meta/meta.dart';

import 'agent_step.dart';

/// Immutable snapshot of an [AgentRunController]'s current run state.
@immutable
final class AgentRunState {
  AgentRunState({
    required this.runId,
    required this.status,
    required List<AgentStep> steps,
    required this.activeHeadline,
    this.explicitHeadline,
    this.startedAt,
    this.endedAt,
    this.error,
    this.structureVersion = 0,
    this.statusVersion = 0,
  }) : steps = UnmodifiableListView<AgentStep>(List<AgentStep>.of(steps));

  /// Initial idle state with no steps.
  factory AgentRunState.idle() => AgentRunState(
        runId: null,
        status: AgentRunStatus.idle,
        steps: const <AgentStep>[],
        activeHeadline: '',
      );

  /// Identifier of the current run, or `null` when idle.
  final String? runId;

  /// Current lifecycle status of the run.
  final AgentRunStatus status;

  /// Ordered, immutable list of steps in the current run.
  final UnmodifiableListView<AgentStep> steps;

  /// Headline shown in compact status surfaces (e.g. `AssistantPill`).
  ///
  /// Automatically derived from active steps unless [explicitHeadline] is set.
  final String activeHeadline;

  /// Optional explicit headline set by the caller via `setHeadline`.
  final String? explicitHeadline;

  /// Timestamp when the current run started.
  final DateTime? startedAt;

  /// Timestamp when the current run ended, or `null` while active.
  final DateTime? endedAt;

  /// Optional terminal error when [status] is [AgentRunStatus.failed].
  final Object? error;

  /// Increments when a run starts or resets, when a step is added, when error
  /// steps are removed by `resumeRun`, or when a step is replaced with a
  /// different runtime type.
  final int structureVersion;

  /// Increments when [status], [activeHeadline], [startedAt], [endedAt], or
  /// [error] changes.
  final int statusVersion;

  /// Whether a run is currently in progress.
  bool get isRunning =>
      status == AgentRunStatus.running ||
      status == AgentRunStatus.waitingForUser;

  /// Whether the controller is idle with no active or finished run.
  bool get isIdle => status == AgentRunStatus.idle;

  /// Number of steps currently active.
  int get activeStepCount => steps.where((s) => s.isActive).length;

  /// Elapsed duration of the run measured at [now] if still active.
  Duration elapsedAt(DateTime now) {
    final start = startedAt;
    if (start == null) return Duration.zero;
    final end = endedAt ?? now;
    final diff = end.difference(start);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Convenience elapsed duration using `DateTime.now()` when active.
  Duration get elapsed => elapsedAt(DateTime.now());

  /// Looks up a step by [id], or returns `null` if not found.
  AgentStep? stepById(String id) {
    for (final step in steps) {
      if (step.id == id) return step;
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AgentRunState) return false;
    if (other.runId != runId ||
        other.status != status ||
        other.activeHeadline != activeHeadline ||
        other.explicitHeadline != explicitHeadline ||
        other.startedAt != startedAt ||
        other.endedAt != endedAt ||
        other.error != error ||
        other.structureVersion != structureVersion ||
        other.statusVersion != statusVersion ||
        other.steps.length != steps.length) {
      return false;
    }
    for (var i = 0; i < steps.length; i++) {
      if (other.steps[i] != steps[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        runId,
        status,
        activeHeadline,
        explicitHeadline,
        startedAt,
        endedAt,
        error,
        structureVersion,
        statusVersion,
        Object.hashAll(steps),
      );
}
