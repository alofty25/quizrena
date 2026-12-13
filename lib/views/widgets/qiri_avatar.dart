import 'package:flutter/material.dart';
import 'package:quizrena/viewmodels/chat_view_model.dart';

/// Qiri in the given pose, standing on the bottom edge of her box so she
/// can rest on things. Switching pose cross-fades with a small pop.
class QiriAvatar extends StatelessWidget {
  const QiriAvatar({super.key, required this.pose, this.size = 48});

  final QiriPose pose;
  final double size;

  static String assetFor(QiriPose pose) =>
      'assets/images/qiri/qiri_${pose.name}.png';

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        switchInCurve: Curves.easeOutBack,
        layoutBuilder: (Widget? current, List<Widget> previous) {
          return Stack(
            alignment: Alignment.bottomCenter,
            children: [...previous, ?current],
          );
        },
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              alignment: Alignment.bottomCenter,
              scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
              child: child,
            ),
          );
        },
        child: Image.asset(
          assetFor(pose),
          key: ValueKey<QiriPose>(pose),
          width: size,
          height: size,
          fit: BoxFit.contain,
          alignment: Alignment.bottomCenter,
          semanticLabel: 'Qiri ${pose.name}',
        ),
      ),
    );
  }
}
