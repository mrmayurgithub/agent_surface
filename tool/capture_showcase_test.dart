import 'dart:io';
import 'dart:ui' as ui;

import 'package:agent_surface/presets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const String _sansFamily = 'ShowcaseSans';
const String _monoFamily = 'ShowcaseMono';

/// Deterministic manual clock so elapsed timers stay crisp and reproducible.
final class _ManualClock {
  _ManualClock(this._now);
  DateTime _now;

  DateTime now() => _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }
}

/// Custom domain step used in the showcase to demonstrate subclassing [AgentStep].
@immutable
final class _ShowcaseSubstitutionStep extends AgentStep {
  const _ShowcaseSubstitutionStep({
    required super.id,
    required super.status,
    required super.startedAt,
    required this.unavailableItem,
    required this.replacementItem,
    required this.reason,
    required this.priceLabel,
    super.endedAt,
  });

  final String unavailableItem;
  final String replacementItem;
  final String reason;
  final String priceLabel;

  @override
  String get displayLabel => 'Substituted $replacementItem ($priceLabel)';

  @override
  _ShowcaseSubstitutionStep markCancelled(DateTime now) {
    if (isTerminal) return this;
    return _ShowcaseSubstitutionStep(
      id: id,
      status: StepStatus.cancelled,
      startedAt: startedAt,
      endedAt: endedAt ?? now,
      unavailableItem: unavailableItem,
      replacementItem: replacementItem,
      reason: reason,
      priceLabel: priceLabel,
    );
  }
}

Future<void> _loadFonts() async {
  final sansLoader = FontLoader(_sansFamily);
  final flutterRoot = _resolveFlutterRoot();
  final robotoFiles = <String>[
    '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Light.ttf',
    '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf',
    '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf',
  ];

  var loadedSans = false;
  for (final path in robotoFiles) {
    final file = File(path);
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      sansLoader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      loadedSans = true;
    }
  }
  if (!loadedSans) {
    final sf = File('/System/Library/Fonts/SFNS.ttf');
    if (sf.existsSync()) {
      final bytes = sf.readAsBytesSync();
      sansLoader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    }
  }
  await sansLoader.load();

  final monoFile = File('/System/Library/Fonts/SFNSMono.ttf');
  if (monoFile.existsSync()) {
    final monoLoader = FontLoader(_monoFamily);
    final bytes = monoFile.readAsBytesSync();
    monoLoader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await monoLoader.load();
  }
}

String _resolveFlutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  final which = Process.runSync('which', <String>['flutter']);
  if (which.exitCode == 0) {
    final bin = File(which.stdout.toString().trim()).resolveSymbolicLinksSync();
    return File(bin).parent.parent.path;
  }
  return '/Users/mayuragarwal/developer/sdks/flutter';
}

Future<Uint8List> _captureBoundary(
  WidgetTester tester,
  GlobalKey key, {
  required double pixelRatio,
}) async {
  Uint8List? pngBytes;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    pngBytes = byteData!.buffer.asUint8List();
  });
  return pngBytes!;
}

void _savePng(String path, Uint8List bytes) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes, flush: true);
}

/// Stylized dark studio canvas with subtle top-center ambient glow.
final class _DarkStudioCanvas extends StatelessWidget {
  const _DarkStudioCanvas({
    required this.child,
    this.padding = const EdgeInsets.all(28),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.0, -0.65),
            radius: 1.35,
            colors: <Color>[
              Color(0xFF172033),
              Color(0xFF0C1018),
              Color(0xFF07090E),
            ],
            stops: <double>[0.0, 0.55, 1.0],
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

AgentSurfaceThemeData _darkTheme() {
  return AgentSurfaceThemeData.dark(
    fontFamily: _sansFamily,
    accentColor: const Color(0xFF60A5FA),
    strings: const AgentSurfaceStrings(agentActivity: 'Basket assistant'),
  );
}

AgentSurfaceThemeData _lightTheme() {
  return AgentSurfaceThemeData.light(
    fontFamily: _sansFamily,
    accentColor: const Color(0xFF2563EB),
    strings: const AgentSurfaceStrings(agentActivity: 'Basket assistant'),
  );
}

Widget? _customStepBuilder(
  BuildContext context,
  AgentStep step,
  int index, {
  bool expandPlanning = false,
}) {
  final theme = AgentSurfaceTheme.of(context);
  if (expandPlanning &&
      step is ReasoningStep &&
      step.summary == 'Planning ingredients') {
    return ReasoningAccordion(
      step: step,
      initiallyExpanded: true,
      autoCollapseOnDone: true,
    );
  }
  if (step is ReasoningStep && step.summary == 'Substituting fresh cream') {
    return ReasoningAccordion(
      step: step,
      initiallyExpanded: true,
      autoCollapseOnDone: false,
    );
  }
  if (step is _ShowcaseSubstitutionStep) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            theme.warningColor.withValues(alpha: 0.14),
            theme.accentColor.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.warningColor.withValues(alpha: 0.42)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'SUBSTITUTION',
                    style: theme.textStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: theme.warningColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.replacementItem,
                    style: theme.textStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Replaced ${step.unavailableItem} · ${step.reason}',
                    style: theme.textStyle(
                      fontSize: 11,
                      color: theme.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: theme.accentColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                step.priceLabel,
                style: theme.textStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  tabularNumbers: true,
                  color: const Color(0xFF06121F),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  if (step is ToolCallStep) {
    final badge = _aisleBadge(step.name);
    return ToolCall.builder(
      step: step,
      builder: (context, current, elapsed) {
        final isRunning = current.status == StepStatus.running;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.elevatedSurfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isRunning
                  ? badge.color.withValues(alpha: 0.45)
                  : theme.borderColor,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badge.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: badge.color.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        badge.code,
                        style: theme.textStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: badge.color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        current.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AgentStepStatusIcon(status: current.status, size: 14),
                    const SizedBox(width: 5),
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
                if (current.progress != null && isRunning)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 4,
                        child: Stack(
                          children: <Widget>[
                            Positioned.fill(
                              child: ColoredBox(color: theme.borderColor),
                            ),
                            Positioned.fill(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: current.progress!.clamp(0.0, 1.0),
                                  heightFactor: 1.0,
                                  child: ColoredBox(color: badge.color),
                                ),
                              ),
                            ),
                          ],
                        ),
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
  return null;
}

({String code, Color color}) _aisleBadge(String toolName) {
  if (toolName.contains('dairy')) {
    return (code: 'DAIRY', color: const Color(0xFF60A5FA));
  }
  if (toolName.contains('veg')) {
    return (code: 'PRODUCE', color: const Color(0xFF34D399));
  }
  return (code: 'PANTRY', color: const Color(0xFFFBBF24));
}

Widget _buildSheetFooter(
  BuildContext context,
  AgentRunState state,
  VoidCallback collapse,
) {
  if (state.status != AgentRunStatus.completed) return const SizedBox.shrink();
  final theme = AgentSurfaceTheme.of(context);
  return Container(
    height: 40,
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(11),
    ),
    alignment: Alignment.center,
    child: Text(
      'View cart · ₹586',
      style: theme.textStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF090D16),
      ),
    ),
  );
}

AgentRunController _buildCompletedShowcaseController() {
  final clock = _ManualClock(DateTime(2026, 12, 22, 12, 0, 0));
  final controller = AgentRunController(clock: clock.now);
  final runId = controller.startRun();

  controller.startReasoning(summary: 'Planning ingredients', runId: runId);
  controller.appendReasoning(
    'Paneer butter masala for 4: paneer 400 g, tomatoes 1 kg, onions 500 g, butter 100 g, cream 200 ml, cashews, ginger-garlic paste, kasuri methi.',
    runId: runId,
  );
  clock.advance(const Duration(seconds: 1));
  controller.finishReasoning(runId: runId);

  final dairy = controller.startToolCall(
    name: 'search_dairy',
    label: 'Dairy: Paneer, Butter (200 ml cream out)',
    runId: runId,
  );
  final veg = controller.startToolCall(
    name: 'search_vegetables',
    label: 'Produce: Tomatoes 1 kg, Onions 500 g',
    runId: runId,
  );
  final pantry = controller.startToolCall(
    name: 'search_pantry',
    label: 'Pantry: Cashews, Ginger-garlic, Kasuri methi',
    runId: runId,
  );
  clock.advance(const Duration(seconds: 2));
  controller.finishToolCall(veg, runId: runId);
  controller.finishToolCall(dairy, runId: runId);
  controller.finishToolCall(pantry, runId: runId);

  controller.startReasoning(
    summary: 'Substituting fresh cream',
    runId: runId,
  );
  controller.appendReasoning(
    '200 ml pack is out of stock. Two 100 ml packs match the exact 200 ml needed.',
    runId: runId,
  );
  clock.advance(const Duration(seconds: 1));
  controller.finishReasoning(runId: runId);

  controller.addStep(
    _ShowcaseSubstitutionStep(
      id: 'sub-cream',
      status: StepStatus.done,
      startedAt: clock.now(),
      endedAt: clock.now(),
      unavailableItem: 'Fresh cream 200 ml',
      replacementItem: 'Fresh cream 100 ml × 2',
      reason: 'Exact 200 ml for 4 servings',
      priceLabel: '₹84',
    ),
    runId: runId,
  );

  controller.completeRun(headline: 'Cart ready: 9 items · ₹586', runId: runId);
  return controller;
}

Widget _buildHeadlessColumn(AgentRunController controller) {
  return AgentRunScope(
    controller: controller,
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Top compact status bar (not a sheet, not a pill)
          AgentStatus.builder(
            builder: (context, state, elapsed) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'DONE',
                        style: TextStyle(
                          inherit: false,
                          fontFamily: _monoFamily,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF052E16),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.activeHeadline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          inherit: false,
                          fontFamily: _sansFamily,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFF8FAFC),
                        ),
                      ),
                    ),
                    Text(
                      formatAgentDuration(elapsed),
                      style: const TextStyle(
                        inherit: false,
                        fontFamily: _monoFamily,
                        fontSize: 10.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          // Horizontal phase progress bar (completely different geometry)
          Row(
            children: <Widget>[
              for (final phase in const <String>['Plan', 'Aisles', 'Swap']) ...<Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF86EFAC)),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF16A34A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          phase,
                          style: const TextStyle(
                            inherit: false,
                            fontFamily: _sansFamily,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (phase != 'Swap') const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 12),
          // Minimal connected editorial log using AgentTimeline.builder
          Expanded(
            child: AgentTimeline.builder(
              builder: (context, state, steps) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (var i = 0; i < steps.length; i++)
                      _HeadlessRow(
                        step: steps[i],
                        isLast: i == steps.length - 1,
                      ),
                  ],
                );
              },
            ),
          ),
          // Custom inline summary footer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '9 items · 1 substitution',
                    style: TextStyle(
                      inherit: false,
                      fontFamily: _sansFamily,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E40AF),
                    ),
                  ),
                ),
                Text(
                  'View · ₹586',
                  style: TextStyle(
                    inherit: false,
                    fontFamily: _sansFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

final class _HeadlessRow extends StatelessWidget {
  const _HeadlessRow({required this.step, required this.isLast});
  final AgentStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final (dotColor, title, sub) = switch (step) {
      ReasoningStep s => (
          const Color(0xFF7C3AED),
          s.summary ?? 'Reasoning',
          s.content,
        ),
      ToolCallStep s => (
          const Color(0xFF0284C7),
          s.label,
          '',
        ),
      _ShowcaseSubstitutionStep s => (
          const Color(0xFFD97706),
          '${s.replacementItem} (${s.priceLabel})',
          'Replaced ${s.unavailableItem}',
        ),
      _ => (const Color(0xFF64748B), step.displayLabel, ''),
    };

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    inherit: false,
                    fontFamily: _sansFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      inherit: false,
                      fontFamily: _sansFamily,
                      fontSize: 10,
                      color: Color(0xFF475569),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('capture hero GIF frames and presets_sheet.png', (tester) async {
    tester.view.physicalSize = const Size(760, 520);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final clock = _ManualClock(DateTime(2026, 12, 22, 12, 0, 0));
    final controller = AgentRunController(
      clock: clock.now,
    );
    final pillController = AssistantPillController();
    final boundaryKey = GlobalKey();
    addTearDown(() async {
      await controller.dispose();
      pillController.dispose();
    });

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: _DarkStudioCanvas(
          padding: const EdgeInsets.symmetric(horizontal: 120, vertical: 16),
          child: AgentSurfaceTheme(
            data: _darkTheme(),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF0E131D),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF263044)),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 36,
                    offset: Offset(0, 18),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: AssistantHost(
                controller: controller,
                pillController: pillController,
                stepBuilder: (context, step, index) => _customStepBuilder(
                  context,
                  step,
                  index,
                  expandPlanning: true,
                ),
                sheetFooterBuilder: _buildSheetFooter,
                sheetMaxHeightFactor: 0.96,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF60A5FA),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'BASKET',
                            style: TextStyle(
                              inherit: false,
                              fontFamily: _sansFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Paneer butter masala for 4',
                        style: TextStyle(
                          inherit: false,
                          fontFamily: _sansFamily,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFF8FAFC),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'AssistantHost stays mounted while you browse.',
                        style: TextStyle(
                          inherit: false,
                          fontFamily: _sansFamily,
                          fontSize: 12.5,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final framesDir = Directory('build/showcase_frames');
    if (framesDir.existsSync()) framesDir.deleteSync(recursive: true);
    framesDir.createSync(recursive: true);

    var frameIndex = 0;
    final durationsMs = <int>[];
    Future<void> snap({
      int count = 1,
      Duration step = const Duration(milliseconds: 40),
      int? holdMs,
    }) async {
      for (var i = 0; i < count; i++) {
        clock.advance(step);
        await tester.pump(step);
        final bytes = await _captureBoundary(
          tester,
          boundaryKey,
          pixelRatio: 1.5,
        );
        final name = 'frame_${frameIndex.toString().padLeft(3, '0')}.png';
        _savePng('${framesDir.path}/$name', bytes);
        durationsMs.add(holdMs ?? step.inMilliseconds);
        frameIndex++;
      }
    }

    // 1) Start run -> collapsed pill glides in smoothly (14 frames @ 40ms = 0.56s)
    final runId = controller.startRun();
    controller.startReasoning(summary: 'Planning ingredients', runId: runId);
    await snap(count: 14);

    // 2) Expand sheet smoothly (10 frames @ 40ms = 0.40s)
    pillController.expand();
    await snap(count: 10);

    // 3) Stream reasoning tokens smoothly (16 frames @ 40ms = 0.64s)
    const chunks = <String>[
      'Paneer butter masala for 4: ',
      '400 g paneer, ',
      '1 kg tomatoes, ',
      '500 g onions, ',
      '100 g butter, ',
      '200 ml fresh cream, ',
      'cashews, ginger-garlic paste, ',
      'kasuri methi.',
    ];
    for (final chunk in chunks) {
      controller.appendReasoning(chunk, runId: runId);
      await snap(count: 2);
    }
    controller.finishReasoning(runId: runId);
    // Let accordion collapse smoothly (8 frames @ 40ms = 0.32s)
    await snap(count: 8);

    // 4) Parallel tool calls with smooth per-frame progress interpolation
    final dairyId = controller.startToolCall(
      name: 'search_dairy',
      label: 'Checking dairy aisle…',
      runId: runId,
    );
    final vegId = controller.startToolCall(
      name: 'search_vegetables',
      label: 'Checking vegetables…',
      runId: runId,
    );
    final pantryId = controller.startToolCall(
      name: 'search_pantry',
      label: 'Checking pantry…',
      runId: runId,
    );
    await snap(count: 4);

    var vegDone = false;
    var dairyDone = false;
    const totalProgressFrames = 26;
    for (var i = 1; i <= totalProgressFrames; i++) {
      final t = i / totalProgressFrames;
      final vegP = (t * 1.45).clamp(0.0, 1.0);
      final dairyP = (t * 1.15).clamp(0.0, 1.0);
      final pantryP = t.clamp(0.0, 1.0);

      if (!vegDone && vegP >= 1.0) {
        vegDone = true;
        controller.updateToolCall(
          vegId,
          label: 'Produce: Tomatoes 1 kg, Onions 500 g',
          runId: runId,
        );
        controller.finishToolCall(vegId, runId: runId);
      } else if (!vegDone) {
        controller.updateToolCall(vegId, progress: vegP, runId: runId);
      }

      if (!dairyDone && dairyP >= 1.0) {
        dairyDone = true;
        controller.updateToolCall(
          dairyId,
          label: 'Dairy: Paneer, Butter (200 ml cream out)',
          runId: runId,
        );
        controller.finishToolCall(dairyId, runId: runId);
      } else if (!dairyDone) {
        controller.updateToolCall(dairyId, progress: dairyP, runId: runId);
      }

      if (i == totalProgressFrames) {
        controller.updateToolCall(
          pantryId,
          label: 'Pantry: Cashews, Ginger-garlic, Kasuri methi',
          runId: runId,
        );
        controller.finishToolCall(pantryId, runId: runId);
      } else {
        controller.updateToolCall(pantryId, progress: pantryP, runId: runId);
      }
      await snap(count: 1);
    }
    await snap(count: 4);

    // 5) Substitution step + completion + smooth footer entrance
    controller.addStep(
      _ShowcaseSubstitutionStep(
        id: 'sub-cream',
        status: StepStatus.done,
        startedAt: clock.now(),
        endedAt: clock.now(),
        unavailableItem: 'Fresh cream 200 ml',
        replacementItem: 'Fresh cream 100 ml × 2',
        reason: 'Exact 200 ml for 4 servings',
        priceLabel: '₹84',
      ),
      runId: runId,
    );
    await snap(count: 8);

    controller.completeRun(headline: 'Cart ready: 9 items · ₹586', runId: runId);
    // Smooth footer entrance (8 frames @ 40ms), then hold cleanly on final frame.
    await snap(count: 8);
    await snap(count: 1, holdMs: 1800);

    File('${framesDir.path}/durations.txt')
        .writeAsStringSync(durationsMs.join('\n'));

    // Save high-DPI static poster of the final completed sheet for pub.dev screenshots
    final posterBytes = await _captureBoundary(
      tester,
      boundaryKey,
      pixelRatio: 2.0,
    );
    _savePng('doc/assets/presets_sheet.png', posterBytes);
  });

  testWidgets('capture layers_overview.png', (tester) async {
    tester.view.physicalSize = const Size(1120, 630);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final c1 = _buildCompletedShowcaseController();
    final c2 = _buildCompletedShowcaseController();
    final c3 = _buildCompletedShowcaseController();
    final boundaryKey = GlobalKey();
    addTearDown(() async {
      await c1.dispose();
      await c2.dispose();
      await c3.dispose();
    });

    Widget columnShell({
      required String title,
      required String tag,
      required String subtitle,
      required Widget body,
    }) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    inherit: false,
                    fontFamily: _sansFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFF8FAFC),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Text(
                    tag,
                    style: const TextStyle(
                      inherit: false,
                      fontFamily: _monoFamily,
                      fontSize: 10,
                      color: Color(0xFF93C5FD),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                inherit: false,
                fontFamily: _sansFamily,
                fontSize: 11.5,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: body),
          ],
        ),
      );
    }

    Widget presetCard(AgentRunController c, {AgentStepOverrideBuilder? stepBuilder}) {
      final theme = _darkTheme();
      return AgentRunScope(
        controller: c,
        child: AgentSurfaceTheme(
          data: theme,
          child: Container(
          decoration: BoxDecoration(
            color: theme.surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.borderColor),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AgentStatus.builder(
                controller: c,
                builder: (context, state, elapsed) {
                  return Row(
                    children: <Widget>[
                      const AgentStepStatusIcon(status: StepStatus.done, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.activeHeadline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        formatAgentDuration(elapsed),
                        style: theme.textStyle(
                          fontSize: 11,
                          tabularNumbers: true,
                          color: theme.textMutedColor,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: AgentStepTimeline(
                    controller: c,
                    stepBuilder: stepBuilder,
                    animateEntries: false,
                    spacing: 8,
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      );
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: _DarkStudioCanvas(
          padding: const EdgeInsets.fromLTRB(32, 26, 32, 28),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              columnShell(
                title: '1. Presets',
                tag: 'presets.dart',
                subtitle: 'Drop-in timeline with default cards',
                body: presetCard(c1),
              ),
              const SizedBox(width: 20),
              columnShell(
                title: '2. Custom steps',
                tag: 'stepBuilder',
                subtitle: 'Keep the sheet, swap specific cards',
                body: presetCard(c2, stepBuilder: _customStepBuilder),
              ),
              const SizedBox(width: 20),
              columnShell(
                title: '3. Headless',
                tag: 'headless.dart',
                subtitle: 'Any layout, zero preset widgets',
                body: _buildHeadlessColumn(c3),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final bytes = await _captureBoundary(tester, boundaryKey, pixelRatio: 1.5);
    _savePng('doc/assets/layers_overview.png', bytes);
  });

  testWidgets('capture states_and_themes.png', (tester) async {
    tester.view.physicalSize = const Size(1080, 608);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final boundaryKey = GlobalKey();
    final controllers = <AgentRunController>[];
    addTearDown(() async {
      for (final c in controllers) {
        await c.dispose();
      }
    });

    AgentRunController makeRunning() {
      final clock = _ManualClock(DateTime(2026, 12, 22, 12, 0, 0));
      final c = AgentRunController(clock: clock.now);
      final id = c.startRun(headline: 'Checking dairy aisle…');
      c.startReasoning(summary: 'Planning ingredients', runId: id);
      c.appendReasoning(
        'Checking 400 g paneer, 100 g butter, and 200 ml fresh cream.',
        runId: id,
      );
      clock.advance(const Duration(milliseconds: 800));
      final tool = c.startToolCall(
        name: 'search_dairy',
        label: 'Checking dairy aisle…',
        runId: id,
      );
      clock.advance(const Duration(milliseconds: 1200));
      c.updateToolCall(tool, progress: 0.68, runId: id);
      controllers.add(c);
      return c;
    }

    AgentRunController makeDone() {
      final clock = _ManualClock(DateTime(2026, 12, 22, 12, 0, 0));
      final c = AgentRunController(clock: clock.now);
      final id = c.startRun();
      clock.advance(const Duration(seconds: 4));
      c.completeRun(headline: 'Cart ready: 9 items · ₹586', runId: id);
      controllers.add(c);
      return c;
    }

    AgentRunController makeFailed() {
      final clock = _ManualClock(DateTime(2026, 12, 22, 12, 0, 0));
      final c = AgentRunController(clock: clock.now);
      final id = c.startRun();
      clock.advance(const Duration(seconds: 2));
      c.failRun('Pantry service unavailable', runId: id);
      controllers.add(c);
      return c;
    }

    AgentRunController makeCancelled() {
      final clock = _ManualClock(DateTime(2026, 12, 22, 12, 0, 0));
      final c = AgentRunController(clock: clock.now);
      c.startRun(headline: 'Checking pantry…');
      clock.advance(const Duration(seconds: 1));
      c.cancelRun();
      controllers.add(c);
      return c;
    }

    Widget themePanel({
      required String title,
      required AgentSurfaceThemeData theme,
      required Color panelBg,
      required Color panelBorder,
      required Color titleColor,
    }) {
      final running = makeRunning();
      final done = makeDone();
      final failed = makeFailed();
      final cancelled = makeCancelled();

      Widget pillPreview(AgentRunController c) {
        return SizedBox(
          height: 54,
          child: AssistantPill(
            controller: c,
            alignment: Alignment.centerLeft,
            margin: EdgeInsets.zero,
          ),
        );
      }

      return Expanded(
        child: AgentSurfaceTheme(
          data: theme,
          child: Container(
            decoration: BoxDecoration(
              color: panelBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: panelBorder),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    inherit: false,
                    fontFamily: _sansFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 12),
                pillPreview(running),
                pillPreview(done),
                pillPreview(failed),
                pillPreview(cancelled),
                const SizedBox(height: 14),
                AgentStepTimeline(
                  controller: running,
                  expandActiveReasoning: true,
                  animateEntries: false,
                  spacing: 8,
                ),
              ],
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: _DarkStudioCanvas(
          padding: const EdgeInsets.all(28),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              themePanel(
                title: 'Dark theme',
                theme: _darkTheme(),
                panelBg: const Color(0xFF0E1420),
                panelBorder: const Color(0xFF243045),
                titleColor: const Color(0xFFF8FAFC),
              ),
              const SizedBox(width: 24),
              themePanel(
                title: 'Light theme',
                theme: _lightTheme(),
                panelBg: const Color(0xFFF1F5F9),
                panelBorder: const Color(0xFFCBD5E1),
                titleColor: const Color(0xFF0F172A),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    final bytes = await _captureBoundary(tester, boundaryKey, pixelRatio: 1.5);
    _savePng('doc/assets/states_and_themes.png', bytes);
  });
}
