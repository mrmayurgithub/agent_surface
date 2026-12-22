import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../headless.dart';
import 'agent_glyphs.dart';
import 'agent_step_timeline.dart';
import 'agent_surface_theme.dart';

/// Programmatic controller for expanding or collapsing an [AssistantPill].
final class AssistantPillController extends ChangeNotifier {
  bool _isExpanded = false;

  /// Whether the pill's sheet is currently expanded.
  bool get isExpanded => _isExpanded;

  /// Expands the activity sheet.
  void expand() => _setExpanded(true);

  /// Collapses the activity sheet.
  void collapse() => _setExpanded(false);

  /// Toggles between expanded and collapsed states.
  void toggle() => _setExpanded(!_isExpanded);

  void _setExpanded(bool value) {
    if (_isExpanded == value) return;
    _isExpanded = value;
    notifyListeners();
  }

  void _syncFromWidget(bool value) {
    if (_isExpanded == value) return;
    _isExpanded = value;
    notifyListeners();
  }
}

/// Custom builder for overriding the collapsed pill chrome in [AssistantPill].
typedef AssistantPillChromeBuilder = Widget Function(
  BuildContext context,
  AgentRunState state,
  Duration elapsed,
  VoidCallback expand,
);

/// Custom builder for overriding the expanded sheet in [AssistantPill].
typedef AssistantSheetBuilder = Widget Function(
  BuildContext context,
  AgentRunState state,
  VoidCallback collapse,
);

/// Optional sticky footer builder rendered at the bottom of the expanded sheet
/// (ideal for primary CTAs like `"Book IndiGo · ₹5,420"` or `"Apply Coupons"`).
typedef AssistantSheetFooterBuilder = Widget? Function(
  BuildContext context,
  AgentRunState state,
  VoidCallback collapse,
);

/// Floating status pill that hovers over an existing app and expands into an
/// interactive agent activity sheet.
///
/// Built on `AgentStatus.builder`, `AgentStepTimeline`, and
/// `package:flutter/widgets.dart`, without Material or Cupertino dependencies.
final class AssistantPill extends StatefulWidget {
  const AssistantPill({
    super.key,
    this.controller,
    this.pillController,
    this.alignment = Alignment.bottomCenter,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.bottomOffset = 0.0,
    this.sheetMaxHeightFactor = 0.68,
    this.showCancelButton = true,
    this.showConnectors = false,
    this.animateEntries = true,
    this.hideWhenIdle = true,
    this.maxVisibleSteps = 20,
    this.visibleStepIncrement = 20,
    this.stepBuilder,
    this.toolSubtitleBuilder,
    this.pillBuilder,
    this.sheetBuilder,
    this.sheetFooterBuilder,
    this.onPillTap,
    this.onRetry,
    this.onDismiss,
    this.onCancelTap,
    this.onExpandedChanged,
    this.onReasoningExpandedChanged,
  });

  /// Explicit controller override; falls back to [AgentRunScope.of].
  final AgentRunController? controller;

  /// Optional programmatic controller for `expand()` / `collapse()`.
  final AssistantPillController? pillController;

  /// Where the collapsed pill floats (defaults to [Alignment.bottomCenter]).
  final Alignment alignment;

  /// Outer margin around the floating pill.
  final EdgeInsets margin;

  /// Extra bottom clearance (e.g. above a bottom navigation bar).
  final double bottomOffset;

  /// Max height of the expanded sheet as a fraction of available host height.
  final double sheetMaxHeightFactor;

  /// Whether to show a "Stop" action in the expanded sheet while running.
  final bool showCancelButton;

  /// When `true`, renders vertical connectors between timeline steps.
  final bool showConnectors;

  /// When `true` (default), newly added timeline steps animate in.
  /// Set to `false` when bringing your own entrance animations in `stepBuilder`.
  final bool animateEntries;

  /// Maximum number of recent steps mounted in the expanded sheet at once.
  /// Defaults to `20`; earlier steps can be revealed in chunks of
  /// [visibleStepIncrement]. Set to `null` to mount all steps.
  final int? maxVisibleSteps;

  /// Number of earlier steps revealed per tap when [maxVisibleSteps] is active.
  final int visibleStepIncrement;

  /// Whether to hide the pill when [AgentRunStatus.idle].
  final bool hideWhenIdle;

  /// Optional per-step override forwarded to [AgentStepTimeline].
  final AgentStepOverrideBuilder? stepBuilder;

  /// Optional subtitle slot forwarded to [AgentStepTimeline.toolSubtitleBuilder].
  final Widget? Function(BuildContext context, ToolCallStep step)?
      toolSubtitleBuilder;

  /// Optional full override for the collapsed pill UI.
  final AssistantPillChromeBuilder? pillBuilder;

  /// Optional full override for the expanded sheet UI.
  final AssistantSheetBuilder? sheetBuilder;

  /// Optional sticky footer CTA rendered at the bottom of the expanded sheet.
  final AssistantSheetFooterBuilder? sheetFooterBuilder;

  /// Optional handler for tapping the collapsed pill (e.g. to navigate on done
  /// instead of expanding). Call the `expand` callback to open the sheet.
  final void Function(AgentRunState state, VoidCallback expand)? onPillTap;

  /// Optional retry handler rendered on recoverable [ErrorStep] cards.
  final VoidCallback? onRetry;

  /// Optional override for tapping dismiss (`×`) on a finished pill.
  /// Defaults to `controller.reset()`.
  final VoidCallback? onDismiss;

  /// Optional override for tapping `Stop` in the expanded sheet.
  /// Defaults to `controller.cancelRun()`.
  final VoidCallback? onCancelTap;

  /// Called when the sheet expands or collapses.
  final ValueChanged<bool>? onExpandedChanged;

  /// Called when a [ReasoningAccordion] inside the sheet expands or collapses.
  final ValueChanged<bool>? onReasoningExpandedChanged;

  @override
  State<AssistantPill> createState() => _AssistantPillState();
}

final class _AssistantPillState extends State<AssistantPill>
    with TickerProviderStateMixin {
  final FocusScopeNode _sheetFocusNode = FocusScopeNode(
    debugLabel: 'AssistantPillSheetFocusScope',
  );

  late final AnimationController _pillAnim;
  late final CurvedAnimation _pillCurve;
  late final Animation<Offset> _pillSlide;
  late final Animation<double> _pillScale;

  late final AnimationController _sheetAnim;
  late final CurvedAnimation _sheetCurve;
  late final Animation<Offset> _sheetSlide;

  AgentRunController? _controller;
  bool _reduceMotion = false;
  bool _expanded = false;
  bool _sheetMounted = false;
  bool _pillMounted = false;
  AgentRunState? _lastVisiblePillState;
  bool _dragging = false;
  double _dragOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _pillAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _pillCurve = CurvedAnimation(
      parent: _pillAnim,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _pillSlide = Tween<Offset>(
      begin: const Offset(0, 0.32),
      end: Offset.zero,
    ).animate(_pillCurve);
    _pillScale = Tween<double>(begin: 0.94, end: 1.0).animate(_pillCurve);
    _pillAnim.addStatusListener(_onPillAnimStatus);

    _sheetAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _sheetCurve = CurvedAnimation(
      parent: _sheetAnim,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _sheetSlide = Tween<Offset>(
      begin: const Offset(0, 1.05),
      end: Offset.zero,
    ).animate(_sheetCurve);
    _sheetAnim.addStatusListener(_onSheetAnimStatus);

    _expanded = widget.pillController?.isExpanded ?? false;
    _sheetMounted = _expanded;
    if (_expanded) {
      _sheetAnim.value = 1.0;
    }
    widget.pillController?.addListener(_onExternalPillControllerChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final nextController = widget.controller ?? AgentRunScope.of(context);
    if (!identical(nextController, _controller)) {
      _controller?.removeStatusListener(_onRunStatusChanged);
      _controller = nextController;
      nextController.addStatusListener(_onRunStatusChanged);
      _syncVisibilityForState(nextController.state, animate: false);
    }
  }

  @override
  void didUpdateWidget(AssistantPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextController = widget.controller ?? AgentRunScope.of(context);
    if (!identical(nextController, _controller)) {
      _controller?.removeStatusListener(_onRunStatusChanged);
      _controller = nextController;
      nextController.addStatusListener(_onRunStatusChanged);
      _syncVisibilityForState(nextController.state, animate: false);
    } else if (oldWidget.hideWhenIdle != widget.hideWhenIdle &&
        _controller != null) {
      _syncVisibilityForState(_controller!.state, animate: true);
    }

    if (!identical(oldWidget.pillController, widget.pillController)) {
      oldWidget.pillController?.removeListener(_onExternalPillControllerChanged);
      widget.pillController?.addListener(_onExternalPillControllerChanged);
      if (widget.pillController != null) {
        final nextExpanded = widget.pillController!.isExpanded;
        if (nextExpanded != _expanded) {
          _expanded = nextExpanded;
          if (nextExpanded) {
            _sheetMounted = true;
            _dragOffset = 0.0;
            _dragging = false;
            _animateSheet(true);
            _animatePill(false);
          } else {
            _animateSheet(false);
            if (_controller != null && !_isHidden(_controller!.state)) {
              _pillMounted = true;
              _animatePill(true);
            }
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (nextExpanded) {
              _sheetFocusNode.requestFocus();
            } else if (_sheetFocusNode.hasFocus) {
              _sheetFocusNode.unfocus();
            }
            widget.onExpandedChanged?.call(nextExpanded);
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _controller?.removeStatusListener(_onRunStatusChanged);
    widget.pillController?.removeListener(_onExternalPillControllerChanged);
    _pillAnim.removeStatusListener(_onPillAnimStatus);
    _sheetAnim.removeStatusListener(_onSheetAnimStatus);
    _pillCurve.dispose();
    _pillAnim.dispose();
    _sheetCurve.dispose();
    _sheetAnim.dispose();
    _sheetFocusNode.dispose();
    super.dispose();
  }

  bool _isHidden(AgentRunState state) => state.isIdle && widget.hideWhenIdle;

  void _onRunStatusChanged() {
    if (!mounted || _controller == null) return;
    _syncVisibilityForState(_controller!.state, animate: true);
    setState(() {});
  }

  void _syncVisibilityForState(AgentRunState state, {required bool animate}) {
    final hidden = _isHidden(state);
    if (!hidden) {
      _lastVisiblePillState = state;
      if (!_expanded) {
        _pillMounted = true;
        _animatePill(true, immediate: !animate);
      }
      return;
    }

    // Hidden (idle): collapse sheet and animate pill out.
    if (_expanded) {
      _expanded = false;
      widget.pillController?._syncFromWidget(false);
      if (_sheetFocusNode.hasFocus) _sheetFocusNode.unfocus();
      widget.onExpandedChanged?.call(false);
    }
    if (_sheetMounted) {
      _animateSheet(false, immediate: !animate);
    }
    if (_pillMounted) {
      if (_pillAnim.isDismissed) {
        _pillMounted = false;
        _lastVisiblePillState = null;
      } else {
        _animatePill(false, immediate: !animate);
      }
    }
  }

  void _animatePill(bool show, {bool immediate = false}) {
    if (show) {
      if (immediate || _reduceMotion) {
        _pillAnim.value = 1.0;
      } else {
        _pillAnim.forward();
      }
    } else {
      if (immediate || _reduceMotion) {
        _pillAnim.value = 0.0;
        if (_controller != null && _isHidden(_controller!.state)) {
          _pillMounted = false;
          _lastVisiblePillState = null;
        }
      } else {
        _pillAnim.reverse();
      }
    }
  }

  void _animateSheet(bool expand, {bool immediate = false}) {
    if (expand) {
      if (immediate || _reduceMotion) {
        _sheetAnim.value = 1.0;
      } else {
        _sheetAnim.forward();
      }
    } else {
      if (immediate || _reduceMotion) {
        _sheetAnim.value = 0.0;
        _sheetMounted = false;
        _dragOffset = 0.0;
        _dragging = false;
      } else {
        _sheetAnim.reverse();
      }
    }
  }

  void _onPillAnimStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed &&
        mounted &&
        _controller != null &&
        _isHidden(_controller!.state) &&
        _pillMounted) {
      setState(() {
        _pillMounted = false;
        _lastVisiblePillState = null;
      });
    }
  }

  void _onSheetAnimStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed &&
        mounted &&
        !_expanded &&
        _sheetMounted) {
      setState(() {
        _sheetMounted = false;
        _dragOffset = 0.0;
        _dragging = false;
      });
    }
  }

  void _onExternalPillControllerChanged() {
    final target = widget.pillController?.isExpanded ?? false;
    if (mounted && target != _expanded) {
      _setExpanded(target);
    }
  }

  void _setExpanded(bool value, {bool preserveDragOffset = false}) {
    if (_expanded == value) return;
    setState(() {
      _expanded = value;
      _dragging = false;
      if (value) {
        _sheetMounted = true;
        _dragOffset = 0.0;
        _animateSheet(true);
        _animatePill(false);
      } else {
        if (!preserveDragOffset) _dragOffset = 0.0;
        _animateSheet(false);
        if (_controller != null && !_isHidden(_controller!.state)) {
          _pillMounted = true;
          _animatePill(true);
        }
      }
    });
    widget.pillController?._syncFromWidget(value);
    if (value) {
      _sheetFocusNode.requestFocus();
    } else if (_sheetFocusNode.hasFocus) {
      _sheetFocusNode.unfocus();
    }
    widget.onExpandedChanged?.call(value);
  }

  Future<bool> _handleBackButton() async {
    if (_expanded && mounted) {
      _setExpanded(false);
      return true;
    }
    return false;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final next = (_dragOffset + details.delta.dy).clamp(0.0, 400.0);
    setState(() {
      _dragging = true;
      _dragOffset = next;
    });
  }

  void _handleDragCancel() {
    if (_dragging || _dragOffset != 0.0) {
      setState(() {
        _dragging = false;
        _dragOffset = 0.0;
      });
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (_dragOffset > 72.0 || velocity > 550.0) {
      _setExpanded(false, preserveDragOffset: true);
    } else {
      setState(() {
        _dragging = false;
        _dragOffset = 0.0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller ?? (widget.controller ?? AgentRunScope.of(context));
    final theme = AgentSurfaceTheme.of(context);
    final media = MediaQuery.maybeOf(context);
    final viewInsetsBottom = media?.viewInsets.bottom ?? 0.0;
    final viewPadding = media?.padding ?? EdgeInsets.zero;

    final state = controller.state;
    final isHidden = _isHidden(state);
    final showPill = !isHidden && !_expanded;
    final renderPillState = isHidden ? _lastVisiblePillState : state;

    void handlePillTap() {
      if (widget.onPillTap != null) {
        widget.onPillTap!(state, () => _setExpanded(true));
      } else {
        _setExpanded(true);
      }
    }

    Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : (media?.size.height ?? 720.0);
        final safeMax = math.max(0.0, availableHeight - viewInsetsBottom);
        final minHeight = math.min(160.0, safeMax);
        final sheetMaxHeight =
            (safeMax * widget.sheetMaxHeightFactor).clamp(minHeight, safeMax);

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Collapsed floating pill with explicit entrance and exit animation.
            if (_pillMounted && renderPillState != null)
              Align(
                alignment: widget.alignment,
                child: Padding(
                  padding: EdgeInsets.only(
                    left: widget.margin.left + viewPadding.left,
                    right: widget.margin.right + viewPadding.right,
                    top: widget.margin.top + viewPadding.top,
                    bottom: widget.margin.bottom +
                        (viewInsetsBottom > 0
                            ? viewInsetsBottom
                            : (widget.bottomOffset + viewPadding.bottom)),
                  ),
                  child: ExcludeSemantics(
                    excluding: !showPill,
                    child: IgnorePointer(
                      ignoring: !showPill,
                      child: FadeTransition(
                        opacity: _pillCurve,
                        child: SlideTransition(
                          position: _pillSlide,
                          child: ScaleTransition(
                            scale: _pillScale,
                            child: TickerMode(
                              enabled: showPill,
                              child: widget.pillBuilder != null
                                  ? AgentStatus.builder(
                                      controller: controller,
                                      liveElapsed: true,
                                      builder: (context, liveState, elapsed) =>
                                          widget.pillBuilder!(
                                        context,
                                        isHidden ? renderPillState : liveState,
                                        elapsed,
                                        () => _setExpanded(true),
                                      ),
                                    )
                                  : _DefaultPillChrome(
                                      controller: controller,
                                      state: renderPillState,
                                      reduceMotion: _reduceMotion,
                                      onTap: handlePillTap,
                                      onDismiss: renderPillState.isRunning ||
                                              (renderPillState.isIdle &&
                                                  widget.onDismiss == null)
                                          ? null
                                          : (widget.onDismiss ??
                                              controller.reset),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Lazily mounted modal scrim and expanded draggable bottom sheet.
            if (_sheetMounted)
              BlockSemantics(
                blocking: _expanded,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    IgnorePointer(
                      ignoring: !_expanded,
                      child: AnimatedBuilder(
                        animation: _sheetCurve,
                        builder: (context, child) {
                          final dragFactor =
                              (1.0 - (_dragOffset / 240.0)).clamp(0.0, 1.0);
                          return Opacity(
                            opacity: _sheetCurve.value * dragFactor,
                            child: child,
                          );
                        },
                        child: Semantics(
                          button: true,
                          label: theme.strings.dismissSheetSemanticsLabel,
                          onTap: () => _setExpanded(false),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _setExpanded(false),
                            child: ColoredBox(color: theme.scrimColor),
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: viewInsetsBottom),
                        child: IgnorePointer(
                          ignoring: !_expanded,
                          child: SlideTransition(
                            position: _sheetSlide,
                            child: TickerMode(
                              enabled: _expanded,
                              child: ExcludeSemantics(
                                excluding: !_expanded,
                                child: Semantics(
                                  scopesRoute: true,
                                  explicitChildNodes: true,
                                  label: theme.strings.sheetSemanticsLabel,
                                  child: FocusScope(
                                    node: _sheetFocusNode,
                                    canRequestFocus: _expanded,
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween<double>(end: _dragOffset),
                                      duration: _dragging || _reduceMotion
                                          ? Duration.zero
                                          : const Duration(milliseconds: 200),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, offset, child) =>
                                          Transform.translate(
                                        offset: Offset(0, offset),
                                        child: child,
                                      ),
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxHeight: sheetMaxHeight,
                                          maxWidth: 640,
                                        ),
                                        child: widget.sheetBuilder != null
                                            ? widget.sheetBuilder!(
                                                context,
                                                state,
                                                () => _setExpanded(false),
                                              )
                                            : _DefaultExpandedSheet(
                                                controller: controller,
                                                state: state,
                                                bottomSafeInset:
                                                    viewInsetsBottom > 0
                                                        ? 0
                                                        : viewPadding.bottom,
                                                showCancelButton:
                                                    widget.showCancelButton,
                                                showConnectors:
                                                    widget.showConnectors,
                                                animateEntries:
                                                    widget.animateEntries,
                                                maxVisibleSteps:
                                                    widget.maxVisibleSteps,
                                                visibleStepIncrement: widget
                                                    .visibleStepIncrement,
                                                stepBuilder: widget.stepBuilder,
                                                toolSubtitleBuilder:
                                                    widget.toolSubtitleBuilder,
                                                footerBuilder:
                                                    widget.sheetFooterBuilder,
                                                onRetry: widget.onRetry,
                                                onCancelTap: widget.onCancelTap,
                                                onReasoningExpandedChanged: widget
                                                    .onReasoningExpandedChanged,
                                                onCollapse: () =>
                                                    _setExpanded(false),
                                                onDragUpdate: _handleDragUpdate,
                                                onDragEnd: _handleDragEnd,
                                                onDragCancel: _handleDragCancel,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );

    if (Router.maybeOf(context)?.backButtonDispatcher != null) {
      content = BackButtonListener(
        onBackButtonPressed: _handleBackButton,
        child: content,
      );
    }

    return PopScope(
      canPop: !_expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _expanded) {
          _setExpanded(false);
        }
      },
      child: content,
    );
  }
}

/// App-level or screen-level host that provides [AgentRunScope] and keeps
/// [AssistantPill] floating above routes and content.
final class AssistantHost extends StatelessWidget {
  const AssistantHost({
    super.key,
    required this.controller,
    required this.child,
    this.pillController,
    this.theme,
    this.alignment = Alignment.bottomCenter,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.bottomOffset = 0.0,
    this.sheetMaxHeightFactor = 0.68,
    this.showCancelButton = true,
    this.showConnectors = false,
    this.animateEntries = true,
    this.hideWhenIdle = true,
    this.maxVisibleSteps = 20,
    this.visibleStepIncrement = 20,
    this.stepBuilder,
    this.toolSubtitleBuilder,
    this.pillBuilder,
    this.sheetBuilder,
    this.sheetFooterBuilder,
    this.onPillTap,
    this.onRetry,
    this.onDismiss,
    this.onCancelTap,
    this.onExpandedChanged,
    this.onReasoningExpandedChanged,
  });

  final AgentRunController controller;
  final Widget child;
  final AssistantPillController? pillController;
  final AgentSurfaceThemeData? theme;
  final Alignment alignment;
  final EdgeInsets margin;
  final double bottomOffset;
  final double sheetMaxHeightFactor;
  final bool showCancelButton;
  final bool showConnectors;
  final bool animateEntries;
  final bool hideWhenIdle;
  final int? maxVisibleSteps;
  final int visibleStepIncrement;
  final AgentStepOverrideBuilder? stepBuilder;
  final Widget? Function(BuildContext context, ToolCallStep step)?
      toolSubtitleBuilder;
  final AssistantPillChromeBuilder? pillBuilder;
  final AssistantSheetBuilder? sheetBuilder;
  final AssistantSheetFooterBuilder? sheetFooterBuilder;
  final void Function(AgentRunState state, VoidCallback expand)? onPillTap;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;
  final VoidCallback? onCancelTap;
  final ValueChanged<bool>? onExpandedChanged;
  final ValueChanged<bool>? onReasoningExpandedChanged;

  @override
  Widget build(BuildContext context) {
    Widget content = AgentRunScope(
      controller: controller,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          child,
          AssistantPill(
            controller: controller,
            pillController: pillController,
            alignment: alignment,
            margin: margin,
            bottomOffset: bottomOffset,
            sheetMaxHeightFactor: sheetMaxHeightFactor,
            showCancelButton: showCancelButton,
            showConnectors: showConnectors,
            animateEntries: animateEntries,
            hideWhenIdle: hideWhenIdle,
            maxVisibleSteps: maxVisibleSteps,
            visibleStepIncrement: visibleStepIncrement,
            stepBuilder: stepBuilder,
            toolSubtitleBuilder: toolSubtitleBuilder,
            pillBuilder: pillBuilder,
            sheetBuilder: sheetBuilder,
            sheetFooterBuilder: sheetFooterBuilder,
            onPillTap: onPillTap,
            onRetry: onRetry,
            onDismiss: onDismiss,
            onCancelTap: onCancelTap,
            onExpandedChanged: onExpandedChanged,
            onReasoningExpandedChanged: onReasoningExpandedChanged,
          ),
        ],
      ),
    );

    if (theme != null) {
      content = AgentSurfaceTheme(data: theme!, child: content);
    }
    return content;
  }
}

final class _DefaultPillChrome extends StatelessWidget {
  const _DefaultPillChrome({
    required this.controller,
    required this.state,
    required this.reduceMotion,
    required this.onTap,
    this.onDismiss,
  });

  final AgentRunController controller;
  final AgentRunState state;
  final bool reduceMotion;
  final VoidCallback onTap;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    final isRunning = state.isRunning;
    final indicatorColor = switch (state.status) {
      AgentRunStatus.running => theme.accentColor,
      AgentRunStatus.waitingForUser => theme.warningColor,
      AgentRunStatus.completed => theme.successColor,
      AgentRunStatus.failed => theme.errorColor,
      AgentRunStatus.cancelled || AgentRunStatus.idle => theme.textMutedColor,
    };

    final headline = state.activeHeadline.isEmpty
        ? theme.strings.working
        : state.activeHeadline;

    final decoration = theme.pillDecoration ??
        BoxDecoration(
          color: theme.pillBackgroundColor,
          borderRadius: BorderRadius.circular(theme.pillRadius),
          border: Border.all(
            color: theme.pillForegroundColor.withValues(alpha: 0.14),
            width: theme.borderWidth,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 22,
              offset: Offset(0, 8),
            ),
          ],
        );

    final headlineKey = ValueKey<String>(headline);

    return DecoratedBox(
      decoration: decoration,
      child: AnimatedSize(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46, minWidth: 204),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: _PillFocusableAction(
                  label: headline,
                  borderRadius: BorderRadius.circular(theme.pillRadius),
                  focusColor: theme.accentColor,
                  onTap: onTap,
                  child: Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        14,
                        11,
                        onDismiss != null ? 4 : 14,
                        11,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          theme.runIndicatorBuilder
                                  ?.call(context, state.status, 14) ??
                              AgentPulseDot(
                                color: indicatorColor,
                                size: 8,
                                active: isRunning,
                              ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: AnimatedSwitcher(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              layoutBuilder: (currentChild, previousChildren) =>
                                  Stack(
                                clipBehavior: Clip.none,
                                alignment: AlignmentDirectional.centerStart,
                                children: <Widget>[
                                  for (final prev in previousChildren)
                                    Positioned.fill(
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: prev,
                                      ),
                                    ),
                                  if (currentChild != null) currentChild,
                                ],
                              ),
                              transitionBuilder: (child, animation) {
                                final isIncoming = child.key == headlineKey;
                                final beginOffset = isIncoming
                                    ? const Offset(0, 0.18)
                                    : const Offset(0, -0.18);
                                return FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: beginOffset,
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                );
                              },
                              child: Text(
                                headline,
                                key: headlineKey,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.1,
                                  color: theme.pillForegroundColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 1,
                            height: 12,
                            color: theme.pillForegroundColor
                                .withValues(alpha: 0.16),
                          ),
                          const SizedBox(width: 8),
                          RepaintBoundary(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 32),
                              child: AgentStatus.builder(
                                controller: controller,
                                liveElapsed: true,
                                builder: (context, liveState, elapsed) {
                                  final fmt = theme.strings.durationFormatter ??
                                      formatAgentDuration;
                                  return Text(
                                    fmt(elapsed, precise: liveState.isRunning),
                                    textAlign: TextAlign.end,
                                    style: theme.textStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      tabularNumbers: true,
                                      color: theme.pillForegroundColor
                                          .withValues(alpha: 0.68),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          if (onDismiss == null)
                            Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(start: 6),
                              child: AgentChevron(
                                color: theme.pillForegroundColor
                                    .withValues(alpha: 0.72),
                                turns: 0.5,
                                size: 13,
                              ),
                            ),
                        ],
                      ),
                    ),
                ),
              ),
              if (onDismiss != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: _PillFocusableAction(
                    label: theme.strings.dismissStatusSemanticsLabel,
                    borderRadius: BorderRadius.circular(999),
                    focusColor: theme.accentColor,
                    onTap: onDismiss!,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: AgentCloseGlyph(
                          color: theme.pillForegroundColor
                              .withValues(alpha: 0.72),
                          size: 14,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _DefaultExpandedSheet extends StatefulWidget {
  const _DefaultExpandedSheet({
    required this.controller,
    required this.state,
    required this.bottomSafeInset,
    required this.showCancelButton,
    required this.showConnectors,
    required this.animateEntries,
    required this.maxVisibleSteps,
    required this.visibleStepIncrement,
    required this.onCollapse,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
    this.stepBuilder,
    this.toolSubtitleBuilder,
    this.footerBuilder,
    this.onRetry,
    this.onCancelTap,
    this.onReasoningExpandedChanged,
  });

  final AgentRunController controller;
  final AgentRunState state;
  final double bottomSafeInset;
  final bool showCancelButton;
  final bool showConnectors;
  final bool animateEntries;
  final int? maxVisibleSteps;
  final int visibleStepIncrement;
  final VoidCallback onCollapse;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final VoidCallback onDragCancel;
  final AgentStepOverrideBuilder? stepBuilder;
  final Widget? Function(BuildContext context, ToolCallStep step)?
      toolSubtitleBuilder;
  final AssistantSheetFooterBuilder? footerBuilder;
  final VoidCallback? onRetry;
  final VoidCallback? onCancelTap;
  final ValueChanged<bool>? onReasoningExpandedChanged;

  @override
  State<_DefaultExpandedSheet> createState() => _DefaultExpandedSheetState();
}

final class _DefaultExpandedSheetState extends State<_DefaultExpandedSheet> {
  static const double _followThreshold = 48.0;

  final ScrollController _scrollController = ScrollController();
  bool _followingLatest = true;
  bool _scrollScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleScrollToBottom();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _setFollowingLatest(bool value) {
    if (_followingLatest == value) return;
    setState(() => _followingLatest = value);
  }

  void _scheduleScrollToBottom() {
    if (_scrollScheduled || !_followingLatest) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      if (!_followingLatest) return;
      final position = _scrollController.position;
      final target = position.maxScrollExtent;
      if (target <= position.pixels) return;
      _scrollController.jumpTo(target);
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    final metrics = notification.metrics;
    final atBottom =
        (metrics.maxScrollExtent - metrics.pixels) <= _followThreshold;

    // Only react to user-initiated scrolling so programmatic auto-scroll
    // animations never accidentally disable bottom-following.
    if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.forward && !atBottom) {
        _setFollowingLatest(false);
      } else if (notification.direction == ScrollDirection.reverse && atBottom) {
        _setFollowingLatest(true);
      } else if (notification.direction == ScrollDirection.idle) {
        _setFollowingLatest(atBottom);
      }
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      _setFollowingLatest(atBottom);
    }
    return false;
  }

  bool _handleScrollMetricsNotification(
    ScrollMetricsNotification notification,
  ) {
    if (_followingLatest &&
        notification.metrics.maxScrollExtent > notification.metrics.pixels) {
      _scheduleScrollToBottom();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final state = widget.state;
    final bottomSafeInset = widget.bottomSafeInset;
    final showCancelButton = widget.showCancelButton;
    final showConnectors = widget.showConnectors;
    final animateEntries = widget.animateEntries;
    final onCollapse = widget.onCollapse;
    final onDragUpdate = widget.onDragUpdate;
    final onDragEnd = widget.onDragEnd;
    final onDragCancel = widget.onDragCancel;
    final stepBuilder = widget.stepBuilder;
    final toolSubtitleBuilder = widget.toolSubtitleBuilder;
    final footerBuilder = widget.footerBuilder;
    final onRetry = widget.onRetry;
    final onCancelTap = widget.onCancelTap;
    final onReasoningExpandedChanged = widget.onReasoningExpandedChanged;
    final theme = AgentSurfaceTheme.of(context);
    final isRunning = state.isRunning;
    final statusColor = switch (state.status) {
      AgentRunStatus.running => theme.accentColor,
      AgentRunStatus.waitingForUser => theme.warningColor,
      AgentRunStatus.completed => theme.successColor,
      AgentRunStatus.failed => theme.errorColor,
      AgentRunStatus.cancelled || AgentRunStatus.idle => theme.textMutedColor,
    };

    final decoration = theme.sheetDecoration ??
        BoxDecoration(
          color: theme.surfaceColor,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(theme.sheetRadius),
          ),
          border: Border(
            top: BorderSide(
              color: theme.borderColor,
              width: theme.borderWidth,
            ),
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x38000000),
              blurRadius: 28,
              offset: Offset(0, -6),
            ),
          ],
        );

    final footer = footerBuilder?.call(context, state, onCollapse);
    final cancelHandler = onCancelTap ?? controller.cancelRun;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return DecoratedBox(
      decoration: decoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Drag handle and header.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: onDragUpdate,
            onVerticalDragEnd: onDragEnd,
            onVerticalDragCancel: onDragCancel,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.borderColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      theme.runIndicatorBuilder
                              ?.call(context, state.status, 14) ??
                          AgentPulseDot(
                            color: statusColor,
                            size: 8,
                            active: isRunning,
                          ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              state.activeHeadline.isEmpty
                                  ? theme.strings.agentActivity
                                  : state.activeHeadline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            RepaintBoundary(
                              child: AgentStatus.builder(
                                controller: controller,
                                liveElapsed: true,
                                builder: (context, liveState, elapsed) {
                                  final fmt = theme.strings.durationFormatter ??
                                      formatAgentDuration;
                                  return Text(
                                    '${theme.strings.stepCountLabel(liveState.steps.length)} · '
                                    '${fmt(elapsed, precise: liveState.isRunning)}',
                                    style: theme.textStyle(
                                      fontSize: 12,
                                      tabularNumbers: true,
                                      color: theme.textMutedColor,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isRunning && showCancelButton)
                        _PillFocusableAction(
                          label: theme.strings.stopRunSemanticsLabel,
                          borderRadius: BorderRadius.circular(999),
                          focusColor: theme.errorColor,
                          onTap: cancelHandler,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 40),
                            child: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: theme.errorColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                theme.strings.stop,
                                style: theme.textStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.errorColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(width: 4),
                      _PillFocusableAction(
                        label: theme.strings.collapseSheetSemanticsLabel,
                        borderRadius: BorderRadius.circular(999),
                        focusColor: theme.accentColor,
                        onTap: onCollapse,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: AgentChevron(
                              color: theme.textSecondaryColor,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          Container(height: 1, color: theme.borderColor),

          // Scrollable step timeline with animated height transitions.
          Flexible(
            child: AnimatedSize(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: _handleScrollMetricsNotification,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _handleScrollNotification,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      14,
                      16,
                      footer != null ? 14 : (20 + bottomSafeInset),
                    ),
                    child: AgentStepTimeline(
                      controller: controller,
                      stepBuilder: stepBuilder,
                      toolSubtitleBuilder: toolSubtitleBuilder,
                      onRetry: onRetry,
                      showConnectors: showConnectors,
                      animateEntries: animateEntries,
                      maxVisibleSteps: widget.maxVisibleSteps,
                      visibleStepIncrement: widget.visibleStepIncrement,
                      pinWindowStart: !_followingLatest,
                      onReasoningExpandedChanged: onReasoningExpandedChanged,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Optional sticky CTA footer with entrance and exit animation.
          AnimatedSize(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: footer == null
                ? const SizedBox.shrink()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(height: 1, color: theme.borderColor),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          12,
                          16,
                          14 + bottomSafeInset,
                        ),
                        child: footer,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

final class _PillFocusableAction extends StatefulWidget {
  const _PillFocusableAction({
    required this.label,
    required this.borderRadius,
    required this.focusColor,
    required this.onTap,
    required this.child,
  });

  final String label;
  final BorderRadius borderRadius;
  final Color focusColor;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_PillFocusableAction> createState() => _PillFocusableActionState();
}

final class _PillFocusableActionState extends State<_PillFocusableAction> {
  static const Map<ShortcutActivator, Intent> _shortcuts =
      <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
  };

  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: widget.label,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        shortcuts: _shortcuts,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: _focused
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
