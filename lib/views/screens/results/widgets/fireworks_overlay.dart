import 'dart:math';

import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_colors.dart';

// Full-screen fireworks that play once, then call [onFinished].
class FireworksOverlay extends StatefulWidget {
  const FireworksOverlay({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<FireworksOverlay> createState() => _FireworksOverlayState();
}

class _FireworksOverlayState extends State<FireworksOverlay>
    with SingleTickerProviderStateMixin {
  static const int _burstCount = 8;

  late final AnimationController _controller;
  late final List<_Burst> _bursts;

  @override
  void initState() {
    super.initState();
    final random = Random();
    _bursts = List.generate(
      _burstCount,
      (i) => _Burst(
        center: Offset(
          0.15 + random.nextDouble() * 0.7,
          0.1 + random.nextDouble() * 0.5,
        ),
        start: i * 0.08 + random.nextDouble() * 0.04,
        radius: 90 + random.nextDouble() * 70,
        colorIndex: i,
      ),
    );
    _controller =
        AnimationController(vsync: this, duration: const Duration(seconds: 3))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) widget.onFinished();
          })
          ..forward();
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

    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _FireworksPainter(
          animation: _controller,
          bursts: _bursts,
          palette: [
            colors.primary,
            colors.secondary,
            colors.tertiary,
            semantic.correctAnswer,
            semantic.timerWarning,
            semantic.wrongAnswer,
          ],
        ),
      ),
    );
  }
}

class _Burst {
  const _Burst({
    required this.center,
    required this.start,
    required this.radius,
    required this.colorIndex,
  });

  // Fraction of the screen size
  final Offset center;

  // Fraction of the total animation
  final double start;

  final double radius;
  final int colorIndex;
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter({
    required this.animation,
    required this.bursts,
    required this.palette,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final List<_Burst> bursts;
  final List<Color> palette;

  static const int _sparksPerBurst = 24;
  static const double _burstLife = 0.35;
  static const double _gravity = 60;

  @override
  void paint(Canvas canvas, Size size) {
    for (final burst in bursts) {
      final life = (animation.value - burst.start) / _burstLife;
      if (life < 0 || life > 1) continue;

      final color = palette[burst.colorIndex % palette.length];
      final center = Offset(
        burst.center.dx * size.width,
        burst.center.dy * size.height,
      );
      final distance = Curves.easeOutCubic.transform(life) * burst.radius;
      final drop = Offset(0, life * life * _gravity);
      final fade = 1 - life;

      if (life < 0.15) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = color.withValues(alpha: 0.15 * (1 - life / 0.15)),
        );
      }

      final sparkPaint = Paint()
        ..color = color.withValues(alpha: fade)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;

      for (var i = 0; i < _sparksPerBurst; i++) {
        final angle = 2 * pi * i / _sparksPerBurst;
        final direction = Offset(cos(angle), sin(angle));
        final tip = center + direction * distance + drop;
        final tail = center + direction * distance * 0.7 + drop;
        canvas.drawLine(tail, tip, sparkPaint);
        canvas.drawCircle(tip, 1.5 + 2.5 * fade, sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter oldDelegate) =>
      oldDelegate.palette != palette;
}
