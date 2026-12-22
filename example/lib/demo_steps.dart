import 'dart:async';

import 'package:agent_surface/core.dart';

import 'grocery_catalog.dart';

/// Custom domain [AgentStep] subclass showing an out-of-stock substitution.
///
/// Works in both headless builders and preset timelines.
final class SubstitutionStep extends AgentStep {
  const SubstitutionStep({
    required super.id,
    required super.status,
    required super.startedAt,
    super.endedAt,
    required this.unavailableItem,
    required this.replacementItem,
    required this.priceInr,
    required this.reason,
  });

  final String unavailableItem;
  final String replacementItem;
  final int priceInr;
  final String reason;

  @override
  String get displayLabel =>
      'Replaced $unavailableItem with $replacementItem · ${formatInr(priceInr)}';

  @override
  SubstitutionStep markCancelled(DateTime endedAt) {
    if (isTerminal) return this;
    return SubstitutionStep(
      id: id,
      status: StepStatus.cancelled,
      startedAt: startedAt,
      endedAt: endedAt,
      unavailableItem: unavailableItem,
      replacementItem: replacementItem,
      priceInr: priceInr,
      reason: reason,
    );
  }
}

/// Simulated grocery cart workflows driving an [AgentRunController] and
/// [BasketCart].
final class GroceryAgentSimulator {
  GroceryAgentSimulator(
    this.controller,
    this.cart, {
    this.stepDelayScale = 1.0,
  });

  static const String pantryToolStepId = 'tool_pantry';

  final AgentRunController controller;
  final BasketCart cart;

  /// Scales simulated delays (set to a small fraction in fast widget tests).
  final double stepDelayScale;

  Duration _scaled(int milliseconds) {
    final ms = (milliseconds * stepDelayScale).round();
    return Duration(milliseconds: ms < 1 ? 1 : ms);
  }

  /// Runs the ~10-second "Paneer butter masala for 4" cart-building workflow.
  Future<void> runGroceryBuild({bool simulateError = false}) async {
    cart.clearAgentItems();
    final runId = controller.startRun(
      headline: 'Building cart for Paneer butter masala…',
    );

    // 1. Streamed reasoning (~2.2s): plan ingredients for 4 servings.
    final r1 = controller.startReasoning(
      summary: 'Planning ingredients for 4',
      runId: runId,
    );
    const thought1 =
        'Paneer butter masala for 4 needs 400 g paneer, 100 g butter, 200 ml '
        'fresh cream, 1 kg tomatoes, 500 g onions, 100 g cashews, ginger-garlic '
        'paste, and kasuri methi. Checking dairy, vegetables, and pantry.';
    for (final word in thought1.split(' ')) {
      await Future<void>.delayed(_scaled(55));
      if (!_isActive(runId)) return;
      controller.appendReasoning('$word ', id: r1, runId: runId);
    }
    if (!_isActive(runId)) return;
    controller.finishReasoning(id: r1, runId: runId);

    // Clear explicit headline so automatic derivation shows active tools.
    controller.setHeadline(null, runId: runId);

    // 2. Parallel tool calls with staggered finish times (~4.8s total).
    var pantryFailed = false;
    await Future.wait<void>(<Future<void>>[
      _runVegetablesTool(runId),
      _runDairyTool(runId),
      _runPantryTool(
        runId,
        shouldFail: simulateError,
        onFailed: () => pantryFailed = true,
      ),
    ]);

    if (!_isActive(runId)) return;

    if (pantryFailed) {
      controller.failRun(
        'Pantry inventory did not respond. Retry to finish cashews, ginger-garlic paste, and kasuri methi.',
        code: 'PANTRY_UNAVAILABLE',
        runId: runId,
      );
      return;
    }

    await _finishSubstitutionAndComplete(runId);
  }

  /// Retries only the failed pantry search in place via `resumeRun`, replacing
  /// the failed pantry step in the timeline and keeping earlier cart items.
  Future<void> retryGroceryBuild() async {
    final hasFailedPantry = controller.state.status == AgentRunStatus.failed &&
        controller.state.steps.any(
          (s) =>
              s is ToolCallStep &&
              s.id == pantryToolStepId &&
              s.status == StepStatus.failed,
        );
    if (!hasFailedPantry) {
      await runGroceryBuild();
      return;
    }

    final runId = controller.resumeRun(
      headline: 'Retrying pantry items…',
    );
    if (runId.isEmpty) {
      await runGroceryBuild();
      return;
    }

    await _runPantryTool(runId, shouldFail: false);
    if (!_isActive(runId)) return;

    await _finishSubstitutionAndComplete(runId);
  }

  Future<void> _runVegetablesTool(String runId) async {
    try {
      await controller.trackTool<String>(
        name: 'search_vegetables',
        label: 'Checking vegetables…',
        runId: runId,
        action: (progress) async {
          progress.report(progress: 0.25);
          await Future<void>.delayed(_scaled(900));
          if (progress.isCancelled || !_isActive(runId)) return '';
          cart.setAgentItem(BasketCatalog.tomatoes);

          progress.report(
            progress: 0.65,
            label: 'Adding tomatoes and onions…',
          );
          await Future<void>.delayed(_scaled(1000));
          if (progress.isCancelled || !_isActive(runId)) return '';
          cart.setAgentItem(BasketCatalog.onions);

          progress.report(
            progress: 1.0,
            label: 'Vegetables · Tomatoes 1 kg, Onions 500 g',
          );
          return 'Tomatoes 1 kg, Onions 500 g';
        },
      );
    } catch (_) {
      // Tool failure or cancellation is recorded by trackTool.
    }
  }

  Future<void> _runDairyTool(String runId) async {
    try {
      await controller.trackTool<String>(
        name: 'search_dairy',
        label: 'Checking dairy aisle…',
        runId: runId,
        action: (progress) async {
          progress.report(progress: 0.2);
          await Future<void>.delayed(_scaled(1200));
          if (progress.isCancelled || !_isActive(runId)) return '';
          cart.setAgentItem(BasketCatalog.paneer);

          progress.report(
            progress: 0.6,
            label: 'Adding paneer and butter…',
          );
          await Future<void>.delayed(_scaled(1300));
          if (progress.isCancelled || !_isActive(runId)) return '';
          cart.setAgentItem(BasketCatalog.butter);

          progress.report(
            progress: 0.9,
            label: 'Checking fresh cream stock…',
          );
          await Future<void>.delayed(_scaled(900));
          if (progress.isCancelled || !_isActive(runId)) return '';

          progress.report(
            progress: 1.0,
            label: 'Dairy · Paneer, Butter (200 ml cream out of stock)',
          );
          return 'Paneer 400 g, Butter 100 g';
        },
      );
    } catch (_) {
      // Tool failure or cancellation is recorded by trackTool.
    }
  }

  /// Uses explicit [pantryToolStepId] with `startToolCall` so retrying via
  /// `resumeRun` replaces the failed pantry step in place with no duplicate.
  Future<void> _runPantryTool(
    String runId, {
    required bool shouldFail,
    VoidCallback? onFailed,
  }) async {
    final stepId = controller.startToolCall(
      id: pantryToolStepId,
      name: 'search_pantry',
      label: 'Checking pantry staples…',
      runId: runId,
    );
    if (stepId.isEmpty) return;

    controller.updateToolCall(stepId, progress: 0.25, runId: runId);
    await Future<void>.delayed(_scaled(1500));
    if (!_isActive(runId)) return;

    if (shouldFail) {
      controller.failToolCall(
        stepId,
        TimeoutException('Pantry inventory timed out'),
        runId: runId,
      );
      onFailed?.call();
      return;
    }

    cart.setAgentItem(BasketCatalog.cashews);
    controller.updateToolCall(
      stepId,
      progress: 0.55,
      label: 'Adding cashews and ginger-garlic paste…',
      runId: runId,
    );
    await Future<void>.delayed(_scaled(1500));
    if (!_isActive(runId)) return;

    cart.setAgentItem(BasketCatalog.gingerGarlicPaste);
    controller.updateToolCall(
      stepId,
      progress: 0.85,
      label: 'Adding kasuri methi…',
      runId: runId,
    );
    await Future<void>.delayed(_scaled(1400));
    if (!_isActive(runId)) return;

    cart.setAgentItem(BasketCatalog.kasuriMethi);
    controller.updateToolCall(
      stepId,
      progress: 1.0,
      label: 'Pantry · Cashews, Ginger-garlic paste, Kasuri methi',
      runId: runId,
    );
    controller.finishToolCall(
      stepId,
      result: 'Cashews 100 g, Ginger-garlic paste, Kasuri methi',
      runId: runId,
    );
  }

  Future<void> _finishSubstitutionAndComplete(String runId) async {
    // 3. Streamed reasoning (~2.0s): explain cream substitution.
    controller.setHeadline('Selecting a cream substitute…', runId: runId);
    final r2 = controller.startReasoning(
      summary: 'Substituting fresh cream',
      runId: runId,
    );
    const thought2 =
        'Fresh cream 200 ml is out of stock. Two 100 ml packs match the '
        'exact 200 ml needed for 4 servings at ₹84 total without changing '
        'the recipe.';
    for (final word in thought2.split(' ')) {
      await Future<void>.delayed(_scaled(60));
      if (!_isActive(runId)) return;
      controller.appendReasoning('$word ', id: r2, runId: runId);
    }
    if (!_isActive(runId)) return;
    controller.finishReasoning(id: r2, runId: runId);

    // 4. Add substitute to cart and append custom SubstitutionStep.
    cart.setAgentItem(
      BasketCatalog.freshCream100,
      quantity: 2,
      substitutedFrom: 'Fresh cream 200 ml',
    );
    final now = DateTime.now();
    controller.addStep(
      SubstitutionStep(
        id: 'substitution_cream',
        status: StepStatus.done,
        startedAt: now,
        endedAt: now,
        unavailableItem: 'Fresh cream 200 ml',
        replacementItem: 'Fresh cream 100 ml × 2',
        priceInr: BasketCatalog.freshCream100.priceInr * 2,
        reason: 'Matches the 200 ml needed for 4 servings.',
      ),
      runId: runId,
    );

    // 5. Complete with computed cart count and total.
    controller.completeRun(
      headline:
          'Cart ready: ${cart.totalQuantity} items · ${formatInr(cart.totalInr)}',
      runId: runId,
    );
  }

  /// Streams 600 reasoning tokens to exercise timeline rebuild counts.
  Future<void> runTokenStorm() async {
    final runId = controller.startRun(
      headline: 'Streaming 600 tokens…',
    );
    final rId = controller.startReasoning(
      summary: 'Grocery reasoning stream',
      runId: runId,
    );
    const words = <String>[
      'paneer',
      'tomatoes',
      'onions',
      'butter',
      'fresh-cream',
      'cashews',
      'ginger-garlic',
      'kasuri-methi',
      'stock-check',
      'cart-total',
    ];
    for (var i = 0; i < 600; i++) {
      await Future<void>.delayed(_scaled(8));
      if (!_isActive(runId)) return;
      final token = words[i % words.length];
      controller.appendReasoning('$token ', id: rId, runId: runId);
    }
    controller.finishReasoning(id: rId, runId: runId);
    controller.completeRun(
      headline: 'Streamed 600 tokens',
      runId: runId,
    );
  }

  /// Fires 8 concurrent grocery tools to test scrolling, parallel headlines,
  /// and progress updates.
  Future<void> runParallelBurst() async {
    final runId = controller.startRun();
    final tools = <(String, String, int)>[
      ('search_dairy', 'Checking paneer and butter stock…', 180),
      ('search_produce', 'Checking tomatoes and onions…', 240),
      ('search_pantry', 'Checking cashews and spices…', 210),
      ('check_cream', 'Checking fresh cream pack sizes…', 270),
      ('check_bakery', 'Checking bakery aisle stock…', 200),
      ('check_beverages', 'Checking tea and coffee packs…', 290),
      ('check_staples', 'Checking rice and atta bags…', 230),
      ('check_totals', 'Calculating cart subtotal…', 260),
    ];

    await Future.wait<void>(
      tools.map((t) async {
        try {
          await controller.trackTool<String>(
            name: t.$1,
            label: t.$2,
            runId: runId,
            action: (progress) async {
              for (final fraction in const <double>[0.25, 0.55, 0.85]) {
                progress.report(progress: fraction);
                await Future<void>.delayed(_scaled(t.$3));
                if (progress.isCancelled) return '';
              }
              final doneLabel = '${t.$2.replaceAll('…', '')} ✓';
              progress.report(progress: 1.0, label: doneLabel);
              return doneLabel;
            },
          );
        } catch (_) {
          // Recorded by trackTool.
        }
      }),
    );
    if (!_isActive(runId)) return;
    controller.completeRun(
      headline: '8 parallel tools finished',
      runId: runId,
    );
  }

  /// Tests a long headline followed by a cancel and restart.
  Future<void> runLongHeadlineAndCancelRestart() async {
    final run1 = controller.startRun(
      headline:
          'Checking dairy, fresh produce, dry spices, and pack-size substitutions across Basket aisles for Paneer butter masala for 4…',
    );
    controller.startToolCall(
      name: 'search_pantry',
      label: 'Active pantry check that will be cancelled…',
      runId: run1,
    );
    await Future<void>.delayed(_scaled(900));
    if (!_isActive(run1)) return;

    controller.cancelRun(runId: run1);
    await Future<void>.delayed(_scaled(250));
    await runGroceryBuild();
  }

  bool _isActive(String runId) {
    return !controller.isDisposed &&
        controller.state.isRunning &&
        controller.state.runId == runId;
  }
}

typedef VoidCallback = void Function();
