import 'dart:async';

import 'agent_event.dart';
import 'agent_run_state.dart';
import 'agent_step.dart';

/// Clock function returning the current timestamp (injectable for tests).
typedef AgentClock = DateTime Function();

/// Listener callback with no Flutter dependency.
typedef AgentListener = void Function();

/// Listener callback invoked when a specific [AgentStep] updates.
typedef AgentStepListener = void Function(AgentStep step);

/// Optional custom formatter for automatic headlines (useful for localization).
typedef AgentHeadlineFormatter = String Function(
  AgentRunStatus status,
  List<AgentStep> steps,
);

/// Thrown by [AgentRunController.trackTool] when a tool cannot be started
/// because the controller is disposed or the target run is no longer active.
final class AgentRunInactiveException implements Exception {
  const AgentRunInactiveException(this.message);

  final String message;

  @override
  String toString() => 'AgentRunInactiveException: $message';
}

/// Progress and cooperative cancellation handle passed to
/// [AgentRunController.trackTool].
final class ToolProgressReporter {
  ToolProgressReporter._({
    required void Function(double? progress, String? label) onReport,
    required bool Function() isCancelled,
  })  : _onReport = onReport,
        _isCancelled = isCancelled;

  final void Function(double? progress, String? label) _onReport;
  final bool Function() _isCancelled;

  /// Whether the originating run has been cancelled, completed, reset, or
  /// superseded by a newer run.
  bool get isCancelled => _isCancelled();

  /// Updates the tool step's normalized progress (`0.0` to `1.0`) and/or label.
  void report({double? progress, String? label}) {
    if (_isCancelled()) return;
    _onReport(progress, label);
  }
}

/// Pure-Dart state machine and controller for an agent run.
///
/// Supports:
/// - Imperative manual control (`startRun`, `appendReasoning`, `startToolCall`,
///   `trackTool`, `completeRun`, `cancelRun`, `reset`).
/// - Run-isolated stream binding via [bindEvents].
/// - Granular subscriptions ([addStructureListener], [addStatusListener],
///   [addStepListener]) so high-frequency token streaming never triggers
///   full-timeline rebuilds.
/// - Run-ID guards so late events from cancelled/superseded runs are ignored.
final class AgentRunController {
  AgentRunController({
    AgentClock? clock,
    this.headlineFormatter,
    this.reasoningCoalesceInterval,
    this.onCancel,
  })  : assert(
          reasoningCoalesceInterval == null ||
              reasoningCoalesceInterval > Duration.zero,
          'reasoningCoalesceInterval must be null or greater than Duration.zero.',
        ),
        _clock = clock ?? DateTime.now;

  final AgentClock _clock;

  /// Optional callback invoked with the run ID when [cancelRun] cancels an
  /// active run or when [startRun] supersedes an active run
  /// (ideal for triggering HTTP `CancelToken` / `AbortController` hooks).
  final void Function(String runId)? onCancel;

  /// Returns the current timestamp from the controller's configured clock.
  DateTime now() => _clock();

  /// Optional localization/custom formatter for automatically derived headlines.
  final AgentHeadlineFormatter? headlineFormatter;

  /// Optional coalescing window for high-frequency `appendReasoning` deltas
  /// (e.g. `Duration(milliseconds: 16)` to cap immutable snapshot materialization
  /// at ~60Hz). When `null`, deltas publish synchronously.
  final Duration? reasoningCoalesceInterval;

  Timer? _coalesceTimer;
  final Set<String> _dirtyReasoningIds = <String>{};

  final List<AgentStep> _steps = <AgentStep>[];
  final Map<String, int> _stepIndexById = <String, int>{};
  final Map<String, StringBuffer> _reasoningBuffers = <String, StringBuffer>{};

  final Set<AgentListener> _listeners = <AgentListener>{};
  final Set<AgentListener> _structureListeners = <AgentListener>{};
  final Set<AgentListener> _statusListeners = <AgentListener>{};
  final Map<String, Set<AgentStepListener>> _stepListeners =
      <String, Set<AgentStepListener>>{};

  final StreamController<AgentRunState> _stateStreamController =
      StreamController<AgentRunState>.broadcast();

  StreamSubscription<AgentEvent>? _boundEventSub;
  int _bindingGeneration = 0;

  int _runCounter = 0;
  int _stepCounter = 0;
  int _structureVersion = 0;
  int _statusVersion = 0;

  String? _activeReasoningId;
  bool _disposed = false;

  AgentRunState _state = AgentRunState.idle();

  /// Current immutable snapshot of the agent run.
  AgentRunState get state => _state;

  /// Broadcast stream of state snapshots (emits on every state transition).
  Stream<AgentRunState> get stream => _stateStreamController.stream;

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;

  // ---------------------------------------------------------------------------
  // Granular Listener Registration
  // ---------------------------------------------------------------------------

  /// Notified on any change to [state].
  void addListener(AgentListener listener) {
    _assertNotDisposed();
    _listeners.add(listener);
  }

  void removeListener(AgentListener listener) {
    _listeners.remove(listener);
  }

  /// Notified when a run starts or resets, when a step is added, when error
  /// steps are removed by [resumeRun], or when a step is replaced with a
  /// different runtime type.
  void addStructureListener(AgentListener listener) {
    _assertNotDisposed();
    _structureListeners.add(listener);
  }

  void removeStructureListener(AgentListener listener) {
    _structureListeners.remove(listener);
  }

  /// Notified only when run [AgentRunState.status], [AgentRunState.activeHeadline],
  /// timing, or error changes.
  void addStatusListener(AgentListener listener) {
    _assertNotDisposed();
    _statusListeners.add(listener);
  }

  void removeStatusListener(AgentListener listener) {
    _statusListeners.remove(listener);
  }

  /// Notified only when the step matching [stepId] changes.
  void addStepListener(String stepId, AgentStepListener listener) {
    _assertNotDisposed();
    _stepListeners.putIfAbsent(stepId, () => <AgentStepListener>{}).add(listener);
  }

  void removeStepListener(String stepId, AgentStepListener listener) {
    final set = _stepListeners[stepId];
    if (set == null) return;
    set.remove(listener);
    if (set.isEmpty) {
      _stepListeners.remove(stepId);
    }
  }

  // ---------------------------------------------------------------------------
  // Run Lifecycle API
  // ---------------------------------------------------------------------------

  /// Starts a fresh run, clearing any previous steps, and returns its `runId`.
  ///
  /// Pass an explicit [runId] to correlate with backend trace IDs
  /// (OpenTelemetry, Langfuse, etc.). If a previous run was still active,
  /// [onCancel] is invoked with the superseded run's ID after the new run
  /// starts.
  String startRun({String? runId, String? headline}) {
    _assertNotDisposed();
    final supersededRunId = _state.isRunning ? _state.runId : null;
    _detachBoundStream();
    final nextId = _startRunInternal(runId: runId, headline: headline);
    if (supersededRunId != null) {
      onCancel?.call(supersededRunId);
    }
    return nextId;
  }

  String _startRunInternal({String? runId, String? headline}) {
    _runCounter++;
    _stepCounter = 0;
    final effectiveRunId = (runId != null && runId.trim().isNotEmpty)
        ? runId.trim()
        : 'run_$_runCounter';
    final now = _clock();

    _steps.clear();
    _stepIndexById.clear();
    _reasoningBuffers.clear();
    _dirtyReasoningIds.clear();
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    _activeReasoningId = null;

    _commit(
      runId: effectiveRunId,
      status: AgentRunStatus.running,
      explicitHeadline: headline,
      clearExplicitHeadline: headline == null,
      startedAt: now,
      clearEndedAt: true,
      clearError: true,
      structureChanged: true,
      statusChanged: true,
    );
    return effectiveRunId;
  }

  /// Overrides or clears the compact headline displayed by status surfaces.
  ///
  /// Passing `null` or empty string restores automatic headline derivation.
  void setHeadline(String? headline, {String? runId}) {
    if (!_canMutateActiveRun(runId)) return;
    final normalized = headline?.trim();
    final isEmpty = normalized == null || normalized.isEmpty;
    _commit(
      explicitHeadline: isEmpty ? null : normalized,
      clearExplicitHeadline: isEmpty,
      statusChanged: true,
    );
  }

  /// Marks the active run as completed.
  ///
  /// Automatically finalizes all still-active steps (reasoning and tools as
  /// `done`, custom active steps via `markCancelled`) so no step timers or
  /// pulsing indicators remain stuck running after completion.
  void completeRun({String? headline, String? runId}) {
    if (!_canMutateActiveRun(runId)) return;
    flushReasoning();
    final now = _clock();
    final updatedSteps = <AgentStep>[];

    for (var i = 0; i < _steps.length; i++) {
      final step = _steps[i];
      if (!step.isActive) continue;
      if (step is ReasoningStep) {
        final finished = step.copyWith(status: StepStatus.done, endedAt: now);
        _steps[i] = finished;
        _reasoningBuffers.remove(step.id);
        updatedSteps.add(finished);
      } else if (step is ToolCallStep) {
        final finished = step.copyWith(
          status: StepStatus.done,
          endedAt: now,
          progress: step.progress != null ? 1.0 : null,
        );
        _steps[i] = finished;
        updatedSteps.add(finished);
      } else {
        final finalized = step.markCancelled(now);
        _steps[i] = finalized;
        updatedSteps.add(finalized);
      }
    }
    _activeReasoningId = null;

    _commit(
      status: AgentRunStatus.completed,
      explicitHeadline: headline,
      clearExplicitHeadline: headline == null,
      endedAt: now,
      statusChanged: true,
      updatedSteps: updatedSteps,
    );
  }

  /// Marks the active run as failed and appends an [ErrorStep] to the timeline.
  void failRun(
    Object error, {
    String? code,
    bool recoverable = true,
    String? runId,
  }) {
    if (!_canMutateActiveRun(runId)) return;
    flushReasoning();
    final now = _clock();
    final updatedSteps = <AgentStep>[];

    for (var i = 0; i < _steps.length; i++) {
      final step = _steps[i];
      if (step.isActive) {
        final cancelled = step.markCancelled(now);
        _steps[i] = cancelled;
        _reasoningBuffers.remove(step.id);
        updatedSteps.add(cancelled);
      }
    }
    _activeReasoningId = null;

    final errorStep = ErrorStep(
      id: _nextStepId('error'),
      message: error.toString(),
      code: code,
      recoverable: recoverable,
      startedAt: now,
      endedAt: now,
    );
    _insertStep(errorStep);

    _commit(
      status: AgentRunStatus.failed,
      clearExplicitHeadline: true,
      endedAt: now,
      error: error,
      structureChanged: true,
      statusChanged: true,
      updatedSteps: <AgentStep>[...updatedSteps, errorStep],
    );
  }

  /// Resumes a [AgentRunStatus.failed] or [AgentRunStatus.cancelled] run in
  /// place, preserving existing steps, and returns its `runId`.
  ///
  /// Returns an empty string if the controller is disposed or the current run
  /// is not failed or cancelled. When [removeErrorSteps] is `true` (default),
  /// prior [ErrorStep] entries are removed from the timeline.
  String resumeRun({
    String? headline,
    bool removeErrorSteps = true,
  }) {
    if (_disposed) return '';
    if (_state.status != AgentRunStatus.failed &&
        _state.status != AgentRunStatus.cancelled) {
      return '';
    }
    final activeRunId = _state.runId;
    if (activeRunId == null) return '';

    _detachBoundStream();
    var removedAny = false;
    if (removeErrorSteps) {
      final before = _steps.length;
      _steps.removeWhere((s) => s is ErrorStep);
      removedAny = _steps.length != before;
      if (removedAny) {
        _stepIndexById.clear();
        for (var i = 0; i < _steps.length; i++) {
          _stepIndexById[_steps[i].id] = i;
        }
      }
    }

    _commit(
      status: AgentRunStatus.running,
      explicitHeadline: headline,
      clearExplicitHeadline: headline == null,
      clearEndedAt: true,
      clearError: true,
      structureChanged: removedAny,
      statusChanged: true,
    );
    return activeRunId;
  }

  /// Cancels the active run, detaches any bound event stream, and marks all
  /// in-flight steps as cancelled.
  ///
  /// Late deltas or tool completions for the cancelled run are safely ignored.
  /// Note: cancelling the UI controller cannot roll back already-started
  /// external side effects; check `progress.isCancelled` cooperatively inside
  /// `trackTool` actions.
  void cancelRun({String? runId}) {
    if (!_canMutateActiveRun(runId)) return;
    final cancelledRunId = _state.runId;
    flushReasoning();
    _detachBoundStream();
    final now = _clock();
    final updatedSteps = <AgentStep>[];

    for (var i = 0; i < _steps.length; i++) {
      final step = _steps[i];
      if (step.isActive) {
        final cancelled = step.markCancelled(now);
        _steps[i] = cancelled;
        _reasoningBuffers.remove(step.id);
        updatedSteps.add(cancelled);
      }
    }
    _activeReasoningId = null;

    _commit(
      status: AgentRunStatus.cancelled,
      clearExplicitHeadline: true,
      endedAt: now,
      statusChanged: true,
      updatedSteps: updatedSteps,
    );
    if (cancelledRunId != null) {
      onCancel?.call(cancelledRunId);
    }
  }

  /// Resets the controller back to [AgentRunStatus.idle], detaches any bound
  /// event stream, and clears all steps.
  void reset() {
    if (_disposed) return;
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    _dirtyReasoningIds.clear();
    _detachBoundStream();
    _steps.clear();
    _stepIndexById.clear();
    _reasoningBuffers.clear();
    _activeReasoningId = null;

    _commit(
      runId: null,
      clearRunId: true,
      status: AgentRunStatus.idle,
      clearExplicitHeadline: true,
      clearStartedAt: true,
      clearEndedAt: true,
      clearError: true,
      structureChanged: true,
      statusChanged: true,
    );
  }

  // ---------------------------------------------------------------------------
  // Reasoning Step API
  // ---------------------------------------------------------------------------

  /// Starts a new [ReasoningStep] and returns its step ID.
  ///
  /// If the controller is currently idle and [runId] is `null`, automatically
  /// starts a run.
  String startReasoning({String? id, String? summary, String? runId}) {
    if (_disposed) return '';
    if (_state.isIdle && runId == null) {
      _startRunInternal();
    }
    if (!_canMutateActiveRun(runId)) return '';

    final stepId = id ?? _nextStepId('reasoning');
    final now = _clock();
    final step = ReasoningStep(
      id: stepId,
      status: StepStatus.running,
      startedAt: now,
      summary: summary,
    );

    _reasoningBuffers[stepId] = StringBuffer();
    _activeReasoningId = stepId;
    _insertStep(step);

    _commit(
      structureChanged: true,
      statusChanged: true,
      updatedSteps: <AgentStep>[step],
    );
    return stepId;
  }

  /// Appends streaming text [delta] to a [ReasoningStep].
  ///
  /// When [id] is omitted, targets the currently active reasoning step. If no
  /// reasoning step is active (or the controller is idle), a reasoning step is
  /// started first.
  ///
  /// Appending to an existing reasoning step notifies only that step's
  /// listeners and general listeners; it does not notify structure or status
  /// listeners. Starting a reasoning step also notifies structure and status
  /// listeners.
  void appendReasoning(String delta, {String? id, String? runId}) {
    if (_disposed || delta.isEmpty) return;
    if (_state.isIdle && runId == null) {
      _startRunInternal();
    }
    if (!_canMutateActiveRun(runId)) return;

    final targetId = id ?? _activeReasoningId;
    if (targetId == null || !_stepIndexById.containsKey(targetId)) {
      final createdId = startReasoning(id: id, runId: runId);
      if (createdId.isEmpty) return;
      appendReasoning(delta, id: createdId, runId: runId);
      return;
    }

    final index = _stepIndexById[targetId]!;
    final existing = _steps[index];
    if (existing is! ReasoningStep || existing.isTerminal) return;

    final buffer = _reasoningBuffers.putIfAbsent(
      targetId,
      () => StringBuffer(existing.content),
    );
    buffer.write(delta);

    final interval = reasoningCoalesceInterval;
    if (interval != null) {
      _dirtyReasoningIds.add(targetId);
      _coalesceTimer ??= Timer(interval, flushReasoning);
      return;
    }

    final updated = existing.copyWith(content: buffer.toString());
    _steps[index] = updated;

    _commit(
      structureChanged: false,
      statusChanged: false,
      updatedSteps: <AgentStep>[updated],
    );
  }

  /// Immediately publishes any buffered reasoning deltas accumulated under
  /// [reasoningCoalesceInterval].
  void flushReasoning() {
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    if (_disposed || _dirtyReasoningIds.isEmpty) {
      _dirtyReasoningIds.clear();
      return;
    }
    final updatedSteps = <AgentStep>[];
    for (final stepId in _dirtyReasoningIds) {
      final index = _stepIndexById[stepId];
      final buffer = _reasoningBuffers[stepId];
      if (index == null || buffer == null) continue;
      final existing = _steps[index];
      if (existing is! ReasoningStep || existing.isTerminal) continue;
      final updated = existing.copyWith(content: buffer.toString());
      _steps[index] = updated;
      updatedSteps.add(updated);
    }
    _dirtyReasoningIds.clear();
    if (updatedSteps.isNotEmpty) {
      _commit(
        structureChanged: false,
        statusChanged: false,
        updatedSteps: updatedSteps,
      );
    }
  }

  /// Marks a [ReasoningStep] as [StepStatus.done].
  ///
  /// When [id] is omitted, finalizes the currently active reasoning step.
  void finishReasoning({String? id, String? summary, String? runId}) {
    if (!_canMutateActiveRun(runId)) return;
    flushReasoning();
    final targetId = id ?? _activeReasoningId;
    if (targetId == null) return;
    final index = _stepIndexById[targetId];
    if (index == null) return;

    final existing = _steps[index];
    if (existing is! ReasoningStep || existing.isTerminal) return;

    final updated = existing.copyWith(
      status: StepStatus.done,
      endedAt: _clock(),
      summary: summary ?? existing.summary,
    );
    _steps[index] = updated;
    _reasoningBuffers.remove(targetId);
    if (_activeReasoningId == targetId) {
      _activeReasoningId = null;
    }

    _commit(
      structureChanged: false,
      statusChanged: true,
      updatedSteps: <AgentStep>[updated],
    );
  }

  // ---------------------------------------------------------------------------
  // Tool Call Step API
  // ---------------------------------------------------------------------------

  /// Starts a new [ToolCallStep] and returns its step ID.
  String startToolCall({
    String? id,
    required String name,
    String? label,
    Map<String, Object?>? args,
    String? runId,
  }) {
    if (_disposed) return '';
    if (_state.isIdle && runId == null) {
      _startRunInternal();
    }
    if (!_canMutateActiveRun(runId)) return '';

    final stepId = id ?? _nextStepId('tool');
    final step = ToolCallStep(
      id: stepId,
      name: name,
      label: label ?? name,
      status: StepStatus.running,
      startedAt: _clock(),
      args: args,
    );
    _insertStep(step);

    _commit(
      structureChanged: true,
      statusChanged: true,
      updatedSteps: <AgentStep>[step],
    );
    return stepId;
  }

  /// Updates an in-flight [ToolCallStep]'s [progress] (`0.0`..`1.0`) or [label].
  void updateToolCall(
    String id, {
    double? progress,
    String? label,
    String? runId,
  }) {
    if (!_canMutateActiveRun(runId)) return;
    final index = _stepIndexById[id];
    if (index == null) return;

    final existing = _steps[index];
    if (existing is! ToolCallStep || existing.isTerminal) return;

    final clampedProgress = (progress != null && progress.isFinite)
        ? progress.clamp(0.0, 1.0)
        : null;
    final labelChanged = label != null && label != existing.label;

    final updated = existing.copyWith(
      progress: clampedProgress,
      label: label,
    );
    _steps[index] = updated;

    _commit(
      structureChanged: false,
      statusChanged: labelChanged,
      updatedSteps: <AgentStep>[updated],
    );
  }

  /// Marks a [ToolCallStep] as [StepStatus.done] with an optional [result].
  void finishToolCall(String id, {Object? result, String? runId}) {
    if (!_canMutateActiveRun(runId)) return;
    final index = _stepIndexById[id];
    if (index == null) return;

    final existing = _steps[index];
    if (existing is! ToolCallStep || existing.isTerminal) return;

    final updated = existing.copyWith(
      status: StepStatus.done,
      endedAt: _clock(),
      result: result,
      progress: existing.progress != null ? 1.0 : null,
    );
    _steps[index] = updated;

    _commit(
      structureChanged: false,
      statusChanged: true,
      updatedSteps: <AgentStep>[updated],
    );
  }

  /// Marks a [ToolCallStep] as [StepStatus.failed] with [error].
  void failToolCall(String id, Object error, {String? runId}) {
    if (!_canMutateActiveRun(runId)) return;
    final index = _stepIndexById[id];
    if (index == null) return;

    final existing = _steps[index];
    if (existing is! ToolCallStep || existing.isTerminal) return;

    final updated = existing.copyWith(
      status: StepStatus.failed,
      endedAt: _clock(),
      error: error,
    );
    _steps[index] = updated;

    _commit(
      structureChanged: false,
      statusChanged: true,
      updatedSteps: <AgentStep>[updated],
    );
  }

  /// Convenience helper that wraps an async [action] in a tracked [ToolCallStep].
  ///
  /// Validates [runId] and that the target run is active before invoking
  /// [action]. Throws [AgentRunInactiveException] if the controller is disposed
  /// or the target run is not active, preventing untracked side effects.
  ///
  /// Automatically records timing, progress, completion, and errors, and safely
  /// ignores late updates if the run is cancelled while [action] is in flight.
  Future<T> trackTool<T>({
    required String name,
    String? label,
    Map<String, Object?>? args,
    String? runId,
    required Future<T> Function(ToolProgressReporter progress) action,
  }) async {
    if (_disposed) {
      throw const AgentRunInactiveException(
        'Cannot run tool on a disposed AgentRunController.',
      );
    }
    if (_state.isIdle && runId == null) {
      _startRunInternal();
    }
    if (!_canMutateActiveRun(runId)) {
      throw AgentRunInactiveException(
        'Cannot start tool "$name": run "${runId ?? _state.runId}" is not active '
        '(current status: ${_state.status.name}).',
      );
    }

    final capturedRunId = _state.runId!;
    final stepId = startToolCall(
      name: name,
      label: label,
      args: args,
      runId: capturedRunId,
    );
    if (stepId.isEmpty) {
      throw AgentRunInactiveException(
        'Failed to start tool "$name" for run "$capturedRunId".',
      );
    }

    bool isCancelled() =>
        _disposed || !_state.isRunning || _state.runId != capturedRunId;

    final reporter = ToolProgressReporter._(
      onReport: (progress, updatedLabel) {
        updateToolCall(
          stepId,
          progress: progress,
          label: updatedLabel,
          runId: capturedRunId,
        );
      },
      isCancelled: isCancelled,
    );

    try {
      final result = await action(reporter);
      finishToolCall(stepId, result: result, runId: capturedRunId);
      return result;
    } catch (err) {
      failToolCall(stepId, err, runId: capturedRunId);
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Custom Step Extensibility API
  // ---------------------------------------------------------------------------

  /// Appends a custom [AgentStep] subclass to the active run.
  void addStep(AgentStep step, {String? runId}) {
    if (_disposed) return;
    if (_state.isIdle && runId == null) {
      _startRunInternal();
    }
    if (!_canMutateActiveRun(runId)) return;

    if (step is ReasoningStep && step.isActive) {
      _reasoningBuffers[step.id] = StringBuffer(step.content);
      _activeReasoningId = step.id;
    }
    _insertStep(step);
    _commit(
      structureChanged: true,
      statusChanged: true,
      updatedSteps: <AgentStep>[step],
    );
  }

  /// Replaces an existing step with the same `step.id`.
  ///
  /// Synchronizes internal reasoning buffers if replacing a [ReasoningStep]
  /// and notifies structural listeners if the step's runtime type changed.
  void updateStep(AgentStep step, {String? runId}) {
    if (!_canMutateActiveRun(runId)) return;
    final index = _stepIndexById[step.id];
    if (index == null) return;

    final previous = _steps[index];
    _steps[index] = step;

    if (step is ReasoningStep) {
      if (step.isTerminal) {
        _reasoningBuffers.remove(step.id);
        if (_activeReasoningId == step.id) {
          _activeReasoningId = null;
        }
      } else {
        _reasoningBuffers[step.id] = StringBuffer(step.content);
      }
    } else if (previous is ReasoningStep) {
      _reasoningBuffers.remove(previous.id);
      if (_activeReasoningId == previous.id) {
        _activeReasoningId = null;
      }
    }

    final typeChanged = previous.runtimeType != step.runtimeType;
    final statusChanged = previous.status != step.status ||
        previous.displayLabel != step.displayLabel;

    _commit(
      structureChanged: typeChanged,
      statusChanged: statusChanged,
      updatedSteps: <AgentStep>[step],
    );
  }

  // ---------------------------------------------------------------------------
  // Event Stream Binding
  // ---------------------------------------------------------------------------

  /// Binds a stream of [AgentEvent]s to this controller with run-scoped
  /// generation isolation.
  ///
  /// Cancels any previously bound stream. Calling [startRun], [cancelRun], or
  /// [reset] detaches this binding so delayed events from an old stream can
  /// never resurrect a reset run or corrupt a newer run.
  ///
  /// If [events] closes (`onDone`) while the bound run is still active without
  /// a terminal event, the run is automatically finalized (completed when
  /// [failOnUnexpectedClose] is `false`, or failed when `true`) so UI never
  /// hangs indefinitely in `running`.
  StreamSubscription<AgentEvent> bindEvents(
    Stream<AgentEvent> events, {
    bool failOnUnexpectedClose = false,
  }) {
    _assertNotDisposed();
    _detachBoundStream();
    final generation = ++_bindingGeneration;
    String? boundRunId = _state.isRunning ? _state.runId : null;

    final sub = events.listen(
      (event) {
        if (_disposed || _bindingGeneration != generation) return;
        boundRunId = _applyBoundEvent(event, boundRunId, fromBoundStream: true);
      },
      onError: (Object error, StackTrace _) {
        if (_disposed || _bindingGeneration != generation) return;
        if (_state.isIdle && boundRunId == null) {
          boundRunId = _startRunInternal();
        }
        if (_state.isRunning &&
            (boundRunId == null || _state.runId == boundRunId)) {
          failRun(error, runId: boundRunId);
        }
      },
      onDone: () {
        if (_disposed || _bindingGeneration != generation) return;
        if (_state.isRunning &&
            (boundRunId == null || _state.runId == boundRunId)) {
          if (failOnUnexpectedClose) {
            failRun(
              StateError('Agent event stream closed before completion.'),
              code: 'STREAM_CLOSED',
              runId: boundRunId,
            );
          } else {
            completeRun(runId: boundRunId);
          }
        }
      },
    );
    _boundEventSub = sub;
    return sub;
  }

  /// Applies a single [AgentEvent] synchronously.
  void applyEvent(AgentEvent event, {String? runId}) {
    if (_disposed) return;
    _applyBoundEvent(event, runId, fromBoundStream: false);
  }

  String? _applyBoundEvent(
    AgentEvent event,
    String? boundRunId, {
    required bool fromBoundStream,
  }) {
    switch (event) {
      case RunStartedEvent(:final headline):
        if (!fromBoundStream) {
          if (boundRunId != null &&
              _state.runId != null &&
              _state.runId != boundRunId) {
            return boundRunId;
          }
          _detachBoundStream();
        }
        return _startRunInternal(headline: headline);
      case HeadlineUpdatedEvent(:final headline):
        setHeadline(headline, runId: boundRunId);
        return boundRunId;
      case ReasoningStartedEvent(:final id, :final summary):
        startReasoning(id: id, summary: summary, runId: boundRunId);
        return boundRunId ?? _state.runId;
      case ReasoningDeltaEvent(:final delta, :final id):
        appendReasoning(delta, id: id, runId: boundRunId);
        return boundRunId ?? _state.runId;
      case ReasoningFinishedEvent(:final id, :final summary):
        finishReasoning(id: id, summary: summary, runId: boundRunId);
        return boundRunId;
      case ToolCallStartedEvent(:final id, :final name, :final label, :final args):
        startToolCall(
          id: id,
          name: name,
          label: label,
          args: args,
          runId: boundRunId,
        );
        return boundRunId ?? _state.runId;
      case ToolCallUpdatedEvent(:final id, :final progress, :final label):
        updateToolCall(id, progress: progress, label: label, runId: boundRunId);
        return boundRunId;
      case ToolCallFinishedEvent(:final id, :final result):
        finishToolCall(id, result: result, runId: boundRunId);
        return boundRunId;
      case ToolCallFailedEvent(:final id, :final error):
        failToolCall(id, error, runId: boundRunId);
        return boundRunId;
      case StepAddedEvent(:final step):
        addStep(step, runId: boundRunId);
        return boundRunId ?? _state.runId;
      case StepUpdatedEvent(:final step):
        updateStep(step, runId: boundRunId);
        return boundRunId;
      case RunCompletedEvent(:final headline):
        completeRun(headline: headline, runId: boundRunId);
        return boundRunId;
      case RunFailedEvent(:final error, :final code, :final recoverable):
        failRun(error, code: code, recoverable: recoverable, runId: boundRunId);
        return boundRunId;
      case RunCancelledEvent():
        cancelRun(runId: boundRunId);
        return boundRunId;
    }
  }

  // ---------------------------------------------------------------------------
  // Disposal
  // ---------------------------------------------------------------------------

  /// Releases all listeners, bound streams, and internal buffers.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _coalesceTimer?.cancel();
    _coalesceTimer = null;
    _dirtyReasoningIds.clear();
    _bindingGeneration++;
    await _boundEventSub?.cancel();
    _boundEventSub = null;
    _listeners.clear();
    _structureListeners.clear();
    _statusListeners.clear();
    _stepListeners.clear();
    _reasoningBuffers.clear();
    await _stateStreamController.close();
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  void _detachBoundStream() {
    _bindingGeneration++;
    final sub = _boundEventSub;
    _boundEventSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  void _assertNotDisposed() {
    if (_disposed) {
      throw StateError('AgentRunController has already been disposed.');
    }
  }

  bool _canMutateActiveRun(String? runId) {
    if (_disposed || !_state.isRunning) return false;
    if (runId != null && _state.runId != runId) return false;
    return true;
  }

  String _nextStepId(String prefix) {
    String candidate;
    do {
      _stepCounter++;
      candidate = '${prefix}_$_stepCounter';
    } while (_stepIndexById.containsKey(candidate));
    return candidate;
  }

  void _insertStep(AgentStep step) {
    final existingIndex = _stepIndexById[step.id];
    if (existingIndex != null) {
      final previous = _steps[existingIndex];
      if (previous is ReasoningStep && step is! ReasoningStep) {
        _reasoningBuffers.remove(previous.id);
        if (_activeReasoningId == previous.id) {
          _activeReasoningId = null;
        }
      }
      _steps[existingIndex] = step;
    } else {
      _stepIndexById[step.id] = _steps.length;
      _steps.add(step);
    }
  }

  String _deriveHeadline(
    AgentRunStatus status,
    String? explicitHeadline,
  ) {
    if (explicitHeadline != null && explicitHeadline.isNotEmpty) {
      return explicitHeadline;
    }
    if (headlineFormatter != null) {
      return headlineFormatter!(status, List<AgentStep>.unmodifiable(_steps));
    }

    switch (status) {
      case AgentRunStatus.idle:
        return '';
      case AgentRunStatus.completed:
        return 'Done';
      case AgentRunStatus.failed:
        return 'Something went wrong';
      case AgentRunStatus.cancelled:
        return 'Cancelled';
      case AgentRunStatus.waitingForUser:
        return 'Needs your approval';
      case AgentRunStatus.running:
        final activeTools = <ToolCallStep>[];
        ReasoningStep? activeReasoning;
        AgentStep? activeOther;

        for (final step in _steps) {
          if (!step.isActive) continue;
          if (step is ToolCallStep) {
            activeTools.add(step);
          } else if (step is ReasoningStep) {
            activeReasoning = step;
          } else {
            activeOther = step;
          }
        }

        if (activeTools.length > 1) {
          return 'Running ${activeTools.length} tools…';
        }
        if (activeTools.length == 1) {
          return activeTools.first.label;
        }
        if (activeOther != null) {
          return activeOther.displayLabel;
        }
        if (activeReasoning != null) {
          return activeReasoning.displayLabel;
        }
        return 'Working…';
    }
  }

  void _commit({
    String? runId,
    bool clearRunId = false,
    AgentRunStatus? status,
    String? explicitHeadline,
    bool clearExplicitHeadline = false,
    DateTime? startedAt,
    bool clearStartedAt = false,
    DateTime? endedAt,
    bool clearEndedAt = false,
    Object? error,
    bool clearError = false,
    bool structureChanged = false,
    bool statusChanged = false,
    List<AgentStep> updatedSteps = const <AgentStep>[],
  }) {
    final nextRunId = clearRunId ? null : (runId ?? _state.runId);
    final nextStatus = status ?? _state.status;
    final nextExplicit = clearExplicitHeadline
        ? null
        : (explicitHeadline ?? _state.explicitHeadline);
    final nextHeadline = (statusChanged || structureChanged)
        ? _deriveHeadline(nextStatus, nextExplicit)
        : _state.activeHeadline;
    final nextStartedAt =
        clearStartedAt ? null : (startedAt ?? _state.startedAt);
    final nextEndedAt = clearEndedAt ? null : (endedAt ?? _state.endedAt);
    final nextError = clearError ? null : (error ?? _state.error);

    final effectiveStatusChanged = statusChanged ||
        nextStatus != _state.status ||
        nextHeadline != _state.activeHeadline ||
        nextStartedAt != _state.startedAt ||
        nextEndedAt != _state.endedAt ||
        nextError != _state.error;

    if (structureChanged) _structureVersion++;
    if (effectiveStatusChanged) _statusVersion++;

    _state = AgentRunState(
      runId: nextRunId,
      status: nextStatus,
      steps: _steps,
      activeHeadline: nextHeadline,
      explicitHeadline: nextExplicit,
      startedAt: nextStartedAt,
      endedAt: nextEndedAt,
      error: nextError,
      structureVersion: _structureVersion,
      statusVersion: _statusVersion,
    );

    if (!_stateStreamController.isClosed) {
      _stateStreamController.add(_state);
    }

    if (structureChanged) {
      for (final listener in List<AgentListener>.of(_structureListeners)) {
        listener();
      }
    }
    if (effectiveStatusChanged) {
      for (final listener in List<AgentListener>.of(_statusListeners)) {
        listener();
      }
    }
    if (updatedSteps.isNotEmpty) {
      for (final step in updatedSteps) {
        final listeners = _stepListeners[step.id];
        if (listeners != null && listeners.isNotEmpty) {
          for (final listener in List<AgentStepListener>.of(listeners)) {
            listener(step);
          }
        }
      }
    }
    for (final listener in List<AgentListener>.of(_listeners)) {
      listener();
    }
  }
}
