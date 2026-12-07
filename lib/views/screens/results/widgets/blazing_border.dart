import 'dart:math';

import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_colors.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

// A fire-coloured glow that keeps running around its child, with embers
// floating up from the top edge.
class BlazingBorder extends StatefulWidget {
  const BlazingBorder({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<BlazingBorder> createState() => _BlazingBorderState();
}

class _BlazingBorderState extends State<BlazingBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(BlazingBorder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) _controller.repeat();
    if (!widget.active) _controller.stop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).extension<QuizSemanticColors>()!;

    return CustomPaint(
      foregroundPainter: widget.active
          ? _BlazePainter(
              animation: _controller,
              flames: [
                semantic.wrongAnswer,
                semantic.timerWarning,
                colors.secondary,
                semantic.timerWarning,
                semantic.wrongAnswer,
              ],
            )
          : null,
      child: widget.child,
    );
  }
}

class _BlazePainter extends CustomPainter {
  _BlazePainter({required this.animation, required this.flames})
    : super(repaint: animation);

  final Animation<double> animation;
  final List<Color> flames;

  static const int _emberCount = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final rect = Offset.zero & size;
    final border = RRect.fromRectAndRadius(
      rect.inflate(2),
      const Radius.circular(AppSpacing.radiusLg + 2),
    );
    final shader = SweepGradient(
      colors: flames,
      transform: GradientRotation(t * 2 * pi),
    ).createShader(rect);
    final flicker = 0.5 + 0.5 * sin(t * 2 * pi * 6);

    canvas.drawRRect(
      border,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 + 6 * flicker
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRRect(
      border,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    for (var i = 0; i < _emberCount; i++) {
      final progress = (t + i / _emberCount) % 1;
      final x = size.width * ((i * 0.37) % 1) + sin(progress * 2 * pi + i) * 6;
      final y = -progress * 44;
      canvas.drawCircle(
        Offset(x, y),
        1.5 + 3 * (1 - progress),
        Paint()
          ..color = flames[i % flames.length].withValues(alpha: 1 - progress),
      );
    }
  }

  @override
  bool shouldRepaint(_BlazePainter oldDelegate) => oldDelegate.flames != flames;
}
