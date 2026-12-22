import 'package:flutter/widgets.dart';

import '../../core.dart';

/// Optional builder to replace the run-level status indicator (e.g. with a
/// custom animated indicator or brand mark) in `AssistantPill` and sheet
/// headers. Return `null` to fall back to the default [AgentPulseDot].
typedef AgentRunIndicatorBuilder = Widget? Function(
  BuildContext context,
  AgentRunStatus status,
  double size,
);

/// Optional builder to replace individual [StepStatus] icons (e.g. with
/// custom icon widgets) in `ReasoningAccordion` and `AgentStepTimeline`.
/// Return `null` to fall back to the default glyph.
typedef AgentStepStatusIconBuilder = Widget? Function(
  BuildContext context,
  StepStatus status,
  double size,
);

/// Optional formatter for elapsed duration labels (e.g. `"4s"`, `"2.3s"`).
typedef AgentDurationFormatter = String Function(
  Duration duration, {
  bool precise,
});

/// Localizable UI and accessibility strings for `agent_surface` presets.
@immutable
final class AgentSurfaceStrings {
  const AgentSurfaceStrings({
    this.stop = 'Stop',
    this.retry = 'Retry',
    this.working = 'Working…',
    this.starting = 'Starting…',
    this.agentActivity = 'Agent Activity',
    this.waiting = 'Waiting…',
    this.reasoningInterrupted = 'Reasoning interrupted',
    this.sheetSemanticsLabel = 'Agent activity sheet',
    this.dismissSheetSemanticsLabel = 'Dismiss agent activity sheet',
    this.collapseSheetSemanticsLabel = 'Collapse agent activity sheet',
    this.stopRunSemanticsLabel = 'Stop agent run',
    this.retryRunSemanticsLabel = 'Retry agent run',
    this.dismissStatusSemanticsLabel = 'Dismiss agent status',
    this.thinkingLabel = _defaultThinkingLabel,
    this.thoughtForLabel = _defaultThoughtForLabel,
    this.stoppedThinkingLabel = _defaultStoppedThinkingLabel,
    this.stepCountLabel = _defaultStepCountLabel,
    this.showEarlierStepsLabel = _defaultShowEarlierStepsLabel,
    this.durationFormatter,
  });

  const AgentSurfaceStrings.english() : this();

  final String stop;
  final String retry;
  final String working;
  final String starting;
  final String agentActivity;
  final String waiting;
  final String reasoningInterrupted;
  final String sheetSemanticsLabel;
  final String dismissSheetSemanticsLabel;
  final String collapseSheetSemanticsLabel;
  final String stopRunSemanticsLabel;
  final String retryRunSemanticsLabel;
  final String dismissStatusSemanticsLabel;
  final String Function(String formattedElapsed, String? summary) thinkingLabel;
  final String Function(String formattedElapsed, String? summary) thoughtForLabel;
  final String Function(String formattedElapsed) stoppedThinkingLabel;
  final String Function(int count) stepCountLabel;
  final String Function(int hiddenCount, int nextBatch) showEarlierStepsLabel;

  /// Optional custom/localized duration formatter used by the presets.
  final AgentDurationFormatter? durationFormatter;

  static String _defaultThinkingLabel(String elapsed, String? summary) {
    if (summary != null && summary.isNotEmpty) return '$summary · $elapsed';
    return 'Thinking… $elapsed';
  }

  static String _defaultThoughtForLabel(String elapsed, String? summary) {
    if (summary != null && summary.isNotEmpty) return '$summary ($elapsed)';
    return 'Thought for $elapsed';
  }

  static String _defaultStoppedThinkingLabel(String elapsed) =>
      'Stopped thinking ($elapsed)';

  static String _defaultStepCountLabel(int count) =>
      '$count ${count == 1 ? 'step' : 'steps'}';

  static String _defaultShowEarlierStepsLabel(int hiddenCount, int nextBatch) {
    if (nextBatch >= hiddenCount) {
      return 'Show $hiddenCount earlier ${hiddenCount == 1 ? 'step' : 'steps'}';
    }
    return 'Show $nextBatch earlier ($hiddenCount hidden)';
  }
}

/// Design tokens for `agent_surface` presets.
///
/// Does not import Material or Cupertino. Automatically adapts to system
/// brightness when no [AgentSurfaceTheme] ancestor is provided.
@immutable
final class AgentSurfaceThemeData {
  const AgentSurfaceThemeData({
    required this.brightness,
    required this.surfaceColor,
    required this.elevatedSurfaceColor,
    required this.pillBackgroundColor,
    required this.pillForegroundColor,
    required this.borderColor,
    required this.textPrimaryColor,
    required this.textSecondaryColor,
    required this.textMutedColor,
    required this.accentColor,
    required this.successColor,
    required this.errorColor,
    required this.warningColor,
    required this.scrimColor,
    this.pillRadius = 999.0,
    this.sheetRadius = 24.0,
    this.cardRadius = 14.0,
    this.borderWidth = 1.0,
    this.pillDecoration,
    this.sheetDecoration,
    this.runIndicatorBuilder,
    this.stepStatusIconBuilder,
    this.fontFamily,
    this.strings = const AgentSurfaceStrings.english(),
  });

  factory AgentSurfaceThemeData.light({
    Color accentColor = const Color(0xFF2563EB),
    String? fontFamily,
    BoxDecoration? pillDecoration,
    BoxDecoration? sheetDecoration,
    AgentRunIndicatorBuilder? runIndicatorBuilder,
    AgentStepStatusIconBuilder? stepStatusIconBuilder,
    AgentSurfaceStrings strings = const AgentSurfaceStrings.english(),
  }) {
    return AgentSurfaceThemeData(
      brightness: Brightness.light,
      surfaceColor: const Color(0xFFFFFFFF),
      elevatedSurfaceColor: const Color(0xFFF8FAFC),
      pillBackgroundColor: const Color(0xFF0F172A),
      pillForegroundColor: const Color(0xFFF8FAFC),
      borderColor: const Color(0xFFE2E8F0),
      textPrimaryColor: const Color(0xFF0F172A),
      textSecondaryColor: const Color(0xFF475569),
      textMutedColor: const Color(0xFF64748B),
      accentColor: accentColor,
      successColor: const Color(0xFF16A34A),
      errorColor: const Color(0xFFDC2626),
      warningColor: const Color(0xFFD97706),
      scrimColor: const Color(0x520F172A),
      pillDecoration: pillDecoration,
      sheetDecoration: sheetDecoration,
      runIndicatorBuilder: runIndicatorBuilder,
      stepStatusIconBuilder: stepStatusIconBuilder,
      fontFamily: fontFamily,
      strings: strings,
    );
  }

  factory AgentSurfaceThemeData.dark({
    Color accentColor = const Color(0xFF60A5FA),
    String? fontFamily,
    BoxDecoration? pillDecoration,
    BoxDecoration? sheetDecoration,
    AgentRunIndicatorBuilder? runIndicatorBuilder,
    AgentStepStatusIconBuilder? stepStatusIconBuilder,
    AgentSurfaceStrings strings = const AgentSurfaceStrings.english(),
  }) {
    return AgentSurfaceThemeData(
      brightness: Brightness.dark,
      surfaceColor: const Color(0xFF111827),
      elevatedSurfaceColor: const Color(0xFF1F2937),
      pillBackgroundColor: const Color(0xFF1E293B),
      pillForegroundColor: const Color(0xFFF8FAFC),
      borderColor: const Color(0xFF334155),
      textPrimaryColor: const Color(0xFFF8FAFC),
      textSecondaryColor: const Color(0xFFCBD5E1),
      textMutedColor: const Color(0xFF94A3B8),
      accentColor: accentColor,
      successColor: const Color(0xFF22C55E),
      errorColor: const Color(0xFFF87171),
      warningColor: const Color(0xFFFBBF24),
      scrimColor: const Color(0x80020617),
      pillDecoration: pillDecoration,
      sheetDecoration: sheetDecoration,
      runIndicatorBuilder: runIndicatorBuilder,
      stepStatusIconBuilder: stepStatusIconBuilder,
      fontFamily: fontFamily,
      strings: strings,
    );
  }

  final Brightness brightness;
  final Color surfaceColor;
  final Color elevatedSurfaceColor;
  final Color pillBackgroundColor;
  final Color pillForegroundColor;
  final Color borderColor;
  final Color textPrimaryColor;
  final Color textSecondaryColor;
  final Color textMutedColor;
  final Color accentColor;
  final Color successColor;
  final Color errorColor;
  final Color warningColor;
  final Color scrimColor;
  final double pillRadius;
  final double sheetRadius;
  final double cardRadius;
  final double borderWidth;
  final BoxDecoration? pillDecoration;
  final BoxDecoration? sheetDecoration;

  /// Optional custom indicator (e.g. a custom animated indicator) for
  /// [AssistantPill] and expanded sheet headers.
  final AgentRunIndicatorBuilder? runIndicatorBuilder;

  /// Optional custom status icon builder (e.g. custom icon widgets) for
  /// [AgentStepStatusIcon].
  final AgentStepStatusIconBuilder? stepStatusIconBuilder;

  final String? fontFamily;
  final AgentSurfaceStrings strings;

  TextStyle textStyle({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    bool tabularNumbers = false,
  }) {
    return TextStyle(
      // Break inheritance from MaterialApp's root fallback debug DefaultTextStyle
      // (which uses monospace and a yellow underline above Scaffold) so presets
      // always render in native sans-serif or the configured fontFamily.
      inherit: false,
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? textPrimaryColor,
      height: height,
      letterSpacing: letterSpacing,
      decoration: TextDecoration.none,
      fontFeatures: tabularNumbers
          ? const <FontFeature>[FontFeature.tabularFigures()]
          : null,
    );
  }

  AgentSurfaceThemeData copyWith({
    Brightness? brightness,
    Color? surfaceColor,
    Color? elevatedSurfaceColor,
    Color? pillBackgroundColor,
    Color? pillForegroundColor,
    Color? borderColor,
    Color? textPrimaryColor,
    Color? textSecondaryColor,
    Color? textMutedColor,
    Color? accentColor,
    Color? successColor,
    Color? errorColor,
    Color? warningColor,
    Color? scrimColor,
    double? pillRadius,
    double? sheetRadius,
    double? cardRadius,
    double? borderWidth,
    BoxDecoration? pillDecoration,
    BoxDecoration? sheetDecoration,
    AgentRunIndicatorBuilder? runIndicatorBuilder,
    AgentStepStatusIconBuilder? stepStatusIconBuilder,
    String? fontFamily,
    AgentSurfaceStrings? strings,
  }) {
    return AgentSurfaceThemeData(
      brightness: brightness ?? this.brightness,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      elevatedSurfaceColor: elevatedSurfaceColor ?? this.elevatedSurfaceColor,
      pillBackgroundColor: pillBackgroundColor ?? this.pillBackgroundColor,
      pillForegroundColor: pillForegroundColor ?? this.pillForegroundColor,
      borderColor: borderColor ?? this.borderColor,
      textPrimaryColor: textPrimaryColor ?? this.textPrimaryColor,
      textSecondaryColor: textSecondaryColor ?? this.textSecondaryColor,
      textMutedColor: textMutedColor ?? this.textMutedColor,
      accentColor: accentColor ?? this.accentColor,
      successColor: successColor ?? this.successColor,
      errorColor: errorColor ?? this.errorColor,
      warningColor: warningColor ?? this.warningColor,
      scrimColor: scrimColor ?? this.scrimColor,
      pillRadius: pillRadius ?? this.pillRadius,
      sheetRadius: sheetRadius ?? this.sheetRadius,
      cardRadius: cardRadius ?? this.cardRadius,
      borderWidth: borderWidth ?? this.borderWidth,
      pillDecoration: pillDecoration ?? this.pillDecoration,
      sheetDecoration: sheetDecoration ?? this.sheetDecoration,
      runIndicatorBuilder: runIndicatorBuilder ?? this.runIndicatorBuilder,
      stepStatusIconBuilder:
          stepStatusIconBuilder ?? this.stepStatusIconBuilder,
      fontFamily: fontFamily ?? this.fontFamily,
      strings: strings ?? this.strings,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AgentSurfaceThemeData &&
            other.brightness == brightness &&
            other.surfaceColor == surfaceColor &&
            other.elevatedSurfaceColor == elevatedSurfaceColor &&
            other.pillBackgroundColor == pillBackgroundColor &&
            other.pillForegroundColor == pillForegroundColor &&
            other.borderColor == borderColor &&
            other.textPrimaryColor == textPrimaryColor &&
            other.textSecondaryColor == textSecondaryColor &&
            other.textMutedColor == textMutedColor &&
            other.accentColor == accentColor &&
            other.successColor == successColor &&
            other.errorColor == errorColor &&
            other.warningColor == warningColor &&
            other.scrimColor == scrimColor &&
            other.pillRadius == pillRadius &&
            other.sheetRadius == sheetRadius &&
            other.cardRadius == cardRadius &&
            other.borderWidth == borderWidth &&
            other.pillDecoration == pillDecoration &&
            other.sheetDecoration == sheetDecoration &&
            other.runIndicatorBuilder == runIndicatorBuilder &&
            other.stepStatusIconBuilder == stepStatusIconBuilder &&
            other.fontFamily == fontFamily &&
            other.strings == strings);
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
        brightness,
        surfaceColor,
        elevatedSurfaceColor,
        pillBackgroundColor,
        pillForegroundColor,
        borderColor,
        textPrimaryColor,
        textSecondaryColor,
        textMutedColor,
        accentColor,
        successColor,
        errorColor,
        warningColor,
        scrimColor,
        pillRadius,
        sheetRadius,
        cardRadius,
        borderWidth,
        pillDecoration,
        sheetDecoration,
        runIndicatorBuilder,
        stepStatusIconBuilder,
        fontFamily,
        strings,
      ]);
}

/// Inherited theme provider for `agent_surface` presets.
final class AgentSurfaceTheme extends InheritedWidget {
  const AgentSurfaceTheme({
    super.key,
    required this.data,
    required super.child,
  });

  final AgentSurfaceThemeData data;

  /// Resolves the nearest [AgentSurfaceThemeData], or derives light/dark defaults
  /// from [MediaQuery.platformBrightnessOf].
  static AgentSurfaceThemeData of(BuildContext context) {
    final inherited =
        context.dependOnInheritedWidgetOfExactType<AgentSurfaceTheme>();
    if (inherited != null) return inherited.data;
    final brightness = MediaQuery.maybePlatformBrightnessOf(context) ??
        Brightness.light;
    return brightness == Brightness.dark
        ? AgentSurfaceThemeData.dark()
        : AgentSurfaceThemeData.light();
  }

  @override
  bool updateShouldNotify(AgentSurfaceTheme oldWidget) => data != oldWidget.data;
}
