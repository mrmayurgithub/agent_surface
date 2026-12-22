import 'dart:async';

import 'package:agent_surface/core.dart';

/// Custom domain [AgentStep] subclass demonstrating Layer 0 extensibility.
///
/// Works seamlessly in both Layer 1 (`AgentStepView<FlightMatchStep>.builder`)
/// and Layer 2 (`AgentStepTimeline(stepBuilder: ...)`).
final class FlightMatchStep extends AgentStep {
  const FlightMatchStep({
    required super.id,
    required super.status,
    required super.startedAt,
    super.endedAt,
    required this.airline,
    required this.flightCode,
    required this.departure,
    required this.arrival,
    required this.priceInr,
    required this.savingsInr,
    required this.onTimePercent,
  });

  final String airline;
  final String flightCode;
  final String departure;
  final String arrival;
  final int priceInr;
  final int savingsInr;
  final int onTimePercent;

  @override
  String get displayLabel => '$airline $flightCode · ₹$priceInr';

  @override
  FlightMatchStep markCancelled(DateTime endedAt) {
    if (isTerminal) return this;
    return FlightMatchStep(
      id: id,
      status: StepStatus.cancelled,
      startedAt: startedAt,
      endedAt: endedAt,
      airline: airline,
      flightCode: flightCode,
      departure: departure,
      arrival: arrival,
      priceInr: priceInr,
      savingsInr: savingsInr,
      onTimePercent: onTimePercent,
    );
  }
}

/// Realistic simulated agent workflows driving a single [AgentRunController].
final class FlightAgentSimulator {
  FlightAgentSimulator(this.controller);

  final AgentRunController controller;

  /// Realistic consumer flight search using `trackTool`, streaming reasoning,
  /// parallel tools, and a custom [FlightMatchStep].
  Future<void> runFlightSearch({bool simulateError = false}) async {
    final runId = controller.startRun(
      headline: 'Planning your BLR → DEL trip…',
    );

    final r1 = controller.startReasoning(
      summary: 'Analyzing preferences',
      runId: runId,
    );
    const thought1 =
        'Filtering for non-stop morning departures from Bengaluru (BLR) to '
        'New Delhi (DEL) under ₹6,500 with strong on-time reliability. '
        'Querying IndiGo, Air India, and Akasa Air in parallel.';
    for (final word in thought1.split(' ')) {
      await Future<void>.delayed(const Duration(milliseconds: 42));
      if (!_isActive(runId)) return;
      controller.appendReasoning('$word ', id: r1, runId: runId);
    }
    controller.finishReasoning(id: r1, runId: runId);

    // Clear explicit headline so smart auto-headline shows "Running 3 tools…".
    controller.setHeadline(null, runId: runId);

    await Future.wait<void>(<Future<void>>[
      _trackAirline(
        runId: runId,
        name: 'search_indigo',
        startLabel: 'Checking IndiGo fares…',
        doneLabel: 'IndiGo · 4 morning flights found',
        stepMs: 220,
      ),
      _trackAirline(
        runId: runId,
        name: 'search_air_india',
        startLabel: 'Checking Air India availability…',
        doneLabel: 'Air India · 2 non-stop flights found',
        stepMs: 300,
        shouldFail: simulateError,
      ),
      _trackAirline(
        runId: runId,
        name: 'search_akasa',
        startLabel: 'Checking Akasa Air prices…',
        doneLabel: 'Akasa Air · 3 flights found',
        stepMs: 250,
      ),
    ]);

    if (!_isActive(runId)) return;

    if (simulateError) {
      controller.failRun(
        'Air India GDS timed out after 3 retries. You can retry or view IndiGo & Akasa results.',
        code: 'UPSTREAM_TIMEOUT',
        runId: runId,
      );
      return;
    }

    controller.setHeadline('Comparing 9 flights…', runId: runId);
    final r2 = controller.startReasoning(
      summary: 'Ranking best value',
      runId: runId,
    );
    const thought2 =
        'IndiGo 6E-2134 departs at 07:15 AM (2h 45m non-stop) for ₹5,420 with '
        '94% on-time score — saving ₹880 over Air India and ₹470 over Akasa.';
    for (final word in thought2.split(' ')) {
      await Future<void>.delayed(const Duration(milliseconds: 35));
      if (!_isActive(runId)) return;
      controller.appendReasoning('$word ', id: r2, runId: runId);
    }
    controller.finishReasoning(id: r2, runId: runId);

    // Add a custom domain step!
    final now = DateTime.now();
    controller.addStep(
      FlightMatchStep(
        id: 'match_best',
        status: StepStatus.done,
        startedAt: now,
        endedAt: now,
        airline: 'IndiGo',
        flightCode: '6E-2134',
        departure: '07:15',
        arrival: '10:00',
        priceInr: 5420,
        savingsInr: 880,
        onTimePercent: 94,
      ),
      runId: runId,
    );

    controller.completeRun(
      headline: 'Best match: IndiGo 6E-2134 · ₹5,420',
      runId: runId,
    );
  }

  /// High-frequency 600-token stream (~120Hz) to visually prove 0 timeline
  /// rebuilds during intense LLM streaming.
  Future<void> runTokenStorm() async {
    final runId = controller.startRun(
      headline: 'Streaming 600 tokens at ~120Hz…',
    );
    final rId = controller.startReasoning(
      summary: 'High-speed reasoning storm',
      runId: runId,
    );
    const words = <String>[
      'evaluating',
      'fare-buckets',
      'seat-map',
      'baggage-rules',
      'cancellation-fee',
      'on-time-history',
      'layover-risk',
      'weather-delta',
      'loyalty-points',
      'coupon-stack',
    ];
    for (var i = 0; i < 600; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 8));
      if (!_isActive(runId)) return;
      final token = words[i % words.length];
      controller.appendReasoning('$token ', id: rId, runId: runId);
    }
    controller.finishReasoning(id: rId, runId: runId);
    controller.completeRun(
      headline: 'Streamed 600 tokens · 0 timeline jank',
      runId: runId,
    );
  }

  /// Fires 8 concurrent tools + 2 reasoning steps to test scrolling, smart
  /// parallel headlines, and progress updates.
  Future<void> runParallelBurst() async {
    final runId = controller.startRun();
    final tools = <(String, String, int)>[
      ('search_indigo', 'Scanning IndiGo direct fares…', 180),
      ('search_air_india', 'Scanning Air India direct fares…', 240),
      ('search_akasa', 'Scanning Akasa Air promo fares…', 210),
      ('check_coupons', 'Testing 14 bank & UPI coupons…', 270),
      ('check_baggage', 'Comparing cabin + check-in limits…', 200),
      ('check_ontime', 'Pulling 30-day DGCA punctuality…', 290),
      ('check_seats', 'Inspecting window seat availability…', 230),
      ('check_refund', 'Checking zero-fee cancellation…', 260),
    ];

    await Future.wait<void>(
      tools.map(
        (t) => _trackAirline(
          runId: runId,
          name: t.$1,
          startLabel: t.$2,
          doneLabel: '${t.$2.replaceAll('…', '')} ✓',
          stepMs: t.$3,
        ),
      ),
    );
    if (!_isActive(runId)) return;
    controller.completeRun(
      headline: '8 parallel checks finished cleanly',
      runId: runId,
    );
  }

  /// Stress tests ultra-long headlines and rapid cancel -> instant restart.
  Future<void> runLongHeadlineAndCancelRestart() async {
    final run1 = controller.startRun(
      headline:
          'Comparing 42 multi-carrier non-stop & flexible-cancellation morning itineraries from Kempegowda International (BLR) to Indira Gandhi International (DEL)…',
    );
    controller.startToolCall(
      name: 'search_indigo',
      label: 'In-flight tool that will be cancelled mid-way…',
      runId: run1,
    );
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!_isActive(run1)) return;

    // Cancel and immediately start a brand-new run (tests run-ID guard!).
    controller.cancelRun(runId: run1);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await runFlightSearch();
  }

  Future<void> _trackAirline({
    required String runId,
    required String name,
    required String startLabel,
    required String doneLabel,
    required int stepMs,
    bool shouldFail = false,
  }) async {
    try {
      await controller.trackTool<String>(
        name: name,
        label: startLabel,
        runId: runId,
        action: (progress) async {
          for (final p in <double>[0.25, 0.55, 0.85]) {
            await Future<void>.delayed(Duration(milliseconds: stepMs));
            if (!_isActive(runId)) return 'cancelled';
            progress.report(progress: p);
          }
          await Future<void>.delayed(Duration(milliseconds: stepMs));
          if (!_isActive(runId)) return 'cancelled';
          if (shouldFail) {
            throw Exception('504 Gateway Timeout from airline GDS');
          }
          progress.report(progress: 1.0, label: doneLabel);
          return doneLabel;
        },
      );
    } catch (_) {
      // Captured cleanly by controller.trackTool -> ToolCallStep.failed.
    }
  }

  bool _isActive(String runId) {
    return !controller.isDisposed &&
        controller.state.runId == runId &&
        controller.state.isRunning;
  }
}
