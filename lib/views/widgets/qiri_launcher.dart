import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/services/auth_session.dart';
import 'package:quizrena/views/screens/support_chat/support_chat_screen.dart';

/// Floating Qiri on the Home screen. Hops a little when Home opens.
/// Logged in: tap opens the support chat. Guest: she gently shakes "no".
class QiriLauncher extends StatefulWidget {
  const QiriLauncher({super.key, this.size = 72});

  final double size;

  @override
  State<QiriLauncher> createState() => _QiriLauncherState();
}

class _QiriLauncherState extends State<QiriLauncher>
    with TickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true, count: 4); // a few hops when Home opens, then rests

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  // How far she leans left and right when saying no
  static const double _shakeDistance = 6;

  @override
  void dispose() {
    _bob.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _onTap() {
    final bool loggedIn = context.read<AuthSession?>()?.isLoggedIn ?? false;
    if (!loggedIn) {
      _shake.forward(from: 0);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SupportChatScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Animation<Offset> hop = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.08),
    ).animate(CurvedAnimation(parent: _bob, curve: Curves.easeInOut));

    return Tooltip(
      message: 'Ask Qiri',
      child: Semantics(
        button: true,
        label: 'Ask Qiri',
        child: InkResponse(
          onTap: _onTap,
          radius: widget.size / 2,
          child: AnimatedBuilder(
            animation: _shake,
            // Two soft side-to-side swings that fade out
            builder: (BuildContext context, Widget? child) {
              final double t = _shake.value;
              final double dx =
                  math.sin(t * math.pi * 4) * _shakeDistance * (1 - t);
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: SlideTransition(
              position: hop,
              child: Image.asset(
                'assets/images/qiri/qiri_original.png',
                width: widget.size,
                height: widget.size,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
