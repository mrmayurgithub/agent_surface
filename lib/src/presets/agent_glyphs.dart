import 'package:flutter/widgets.dart';

import '../../core.dart';
import 'agent_surface_theme.dart';

/// Animated pulsing dot rendered without Material or Cupertino dependencies.
final class AgentPulseDot extends StatefulWidget {
  const AgentPulseDot({
    super.key,
    required this.color,
    this.size = 8.0,
    this.active = true,
  });

  final Color color;
  final double size;
  final bool active;

  @override
  State<AgentPulseDot> createState() => _AgentPulseDotState();
}

final class _AgentPulseDotState extends State<AgentPulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncAnimation();
  }

  @override
  void didUpdateWidget(AgentPulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate = widget.active && !_reduceMotion;
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final boxSize = size * 1.8;

    if (!widget.active || _reduceMotion) {
      return SizedBox(
        width: boxSize,
        height: boxSize,
        child: Center(
          child: SizedBox(
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: SizedBox(
        width: boxSize,
        height: boxSize,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_controller.value);
            return Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: size * (1.0 + 0.8 * t),
                  height: size * (1.0 + 0.8 * t),
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.35 * (1.0 - t)),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Pure-Flutter status glyph for [StepStatus] (no Material icon font required).
final class AgentStepStatusIcon extends StatelessWidget {
  const AgentStepStatusIcon({
    super.key,
    required this.status,
    this.size = 16.0,
  });

  final StepStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = AgentSurfaceTheme.of(context);
    final customIcon = theme.stepStatusIconBuilder?.call(context, status, size);
    if (customIcon != null) {
      return SizedBox(width: size, height: size, child: Center(child: customIcon));
    }
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final Widget glyph = switch (status) {
      StepStatus.running => Center(
          key: const ValueKey<StepStatus>(StepStatus.running),
          child: AgentPulseDot(color: theme.accentColor, size: size * 0.48),
        ),
      StepStatus.queued => Center(
          key: const ValueKey<StepStatus>(StepStatus.queued),
          child: Container(
            width: size * 0.45,
            height: size * 0.45,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: theme.textMutedColor, width: 1.5),
            ),
          ),
        ),
      StepStatus.waitingForUser => Center(
          key: const ValueKey<StepStatus>(StepStatus.waitingForUser),
          child: AgentPulseDot(color: theme.warningColor, size: size * 0.48),
        ),
      StepStatus.done => CustomPaint(
          key: const ValueKey<StepStatus>(StepStatus.done),
          size: Size.square(size),
          painter: _GlyphPainter(
            kind: _GlyphKind.check,
            color: theme.successColor,
          ),
        ),
      StepStatus.failed => CustomPaint(
          key: const ValueKey<StepStatus>(StepStatus.failed),
          size: Size.square(size),
          painter: _GlyphPainter(
            kind: _GlyphKind.cross,
            color: theme.errorColor,
          ),
        ),
      StepStatus.cancelled => CustomPaint(
          key: const ValueKey<StepStatus>(StepStatus.cancelled),
          size: Size.square(size),
          painter: _GlyphPainter(
            kind: _GlyphKind.dash,
            color: theme.textMutedColor,
          ),
        ),
    };

    return SizedBox(
      width: size,
      height: size,
      child: AnimatedSwitcher(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.78, end: 1.0).animate(animation),
            child: child,
          ),
        ),
        child: glyph,
      ),
    );
  }
}

/// Pure-Flutter chevron painted via [CustomPaint].
final class AgentChevron extends StatelessWidget {
  const AgentChevron({
    super.key,
    required this.color,
    this.size = 14.0,
    this.turns = 0.0,
  });

  final Color color;
  final double size;
  final double turns;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedRotation(
      turns: turns,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _GlyphPainter(kind: _GlyphKind.chevronDown, color: color),
        ),
      ),
    );
  }
}

/// Pure-Flutter close (`×`) glyph.
final class AgentCloseGlyph extends StatelessWidget {
  const AgentCloseGlyph({
    super.key,
    required this.color,
    this.size = 14.0,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlyphPainter(kind: _GlyphKind.cross, color: color),
      ),
    );
  }
}

enum _GlyphKind { check, cross, dash, chevronDown }

final class _GlyphPainter extends CustomPainter {
  const _GlyphPainter({required this.kind, required this.color});

  final _GlyphKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final w = size.width;
    final h = size.height;

    switch (kind) {
      case _GlyphKind.check:
        final path = Path()
          ..moveTo(w * 0.2, h * 0.52)
          ..lineTo(w * 0.42, h * 0.74)
          ..lineTo(w * 0.82, h * 0.28);
        canvas.drawPath(path, paint);
      case _GlyphKind.cross:
        canvas.drawLine(
          Offset(w * 0.24, h * 0.24),
          Offset(w * 0.76, h * 0.76),
          paint,
        );
        canvas.drawLine(
          Offset(w * 0.76, h * 0.24),
          Offset(w * 0.24, h * 0.76),
          paint,
        );
      case _GlyphKind.dash:
        canvas.drawLine(
          Offset(w * 0.24, h * 0.5),
          Offset(w * 0.76, h * 0.5),
          paint,
        );
      case _GlyphKind.chevronDown:
        final path = Path()
          ..moveTo(w * 0.22, h * 0.36)
          ..lineTo(w * 0.5, h * 0.66)
          ..lineTo(w * 0.78, h * 0.36);
        canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.color != color;
  }
}
