import 'package:flutter/widgets.dart';

import '../../core.dart';

/// Provides an [AgentRunController] to descendant headless and preset widgets.
///
/// Widgets in `agent_surface` accept an explicit `controller:` parameter and fall
/// back to `AgentRunScope.of(context)` when omitted.
final class AgentRunScope extends InheritedWidget {
  const AgentRunScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final AgentRunController controller;

  /// Returns the nearest ancestor [AgentRunController], or throws if none found.
  static AgentRunController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AgentRunScope>();
    if (scope == null) {
      throw FlutterError.fromParts(<DiagnosticsNode>[
        ErrorSummary('No AgentRunScope found in context.'),
        ErrorDescription(
          'Pass an explicit `controller:` to the widget or wrap an ancestor '
          'with `AgentRunScope(controller: controller, child: ...)`.',
        ),
      ]);
    }
    return scope.controller;
  }

  /// Returns the nearest ancestor [AgentRunController], or `null` if absent.
  static AgentRunController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AgentRunScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(AgentRunScope oldWidget) {
    return !identical(controller, oldWidget.controller);
  }
}

/// Internal helper to resolve an explicit or scoped [AgentRunController].
AgentRunController resolveAgentController(
  BuildContext context,
  AgentRunController? explicit,
) {
  return explicit ?? AgentRunScope.of(context);
}

/// Formats an elapsed duration cleanly for agent UI labels.
///
/// - While active: `"0.4s"`, `"2.3s"`, `"1m 12s"`
/// - When finished: `"<1s"`, `"4s"`, `"1m 12s"`
String formatAgentDuration(Duration duration, {bool precise = false}) {
  if (duration.isNegative) return precise ? '0.0s' : '<1s';
  final totalSeconds = duration.inMilliseconds / 1000.0;
  if (duration.inMinutes >= 1) {
    final minutes = duration.inMinutes;
    final remSeconds = duration.inSeconds % 60;
    return '${minutes}m ${remSeconds}s';
  }
  if (precise) {
    return '${totalSeconds.toStringAsFixed(1)}s';
  }
  if (duration.inSeconds < 1) {
    return '<1s';
  }
  return '${duration.inSeconds}s';
}
