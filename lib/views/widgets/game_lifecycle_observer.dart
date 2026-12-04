import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/game_viewmodel.dart';

/// Observes Flutter app lifecycle transitions and forwards background/foreground
/// events to [GameViewModel.pauseTimer] and [GameViewModel.resumeTimer].
///
/// Orientation changes (`didChangeMetrics`) do not trigger lifecycle background
/// states, so rotating the device preserves the active countdown without pausing
/// or resetting it.
class GameLifecycleObserver extends StatefulWidget {
  const GameLifecycleObserver({super.key, required this.child});

  /// Descendant subtree (typically the Question screen body).
  final Widget child;

  @override
  State<GameLifecycleObserver> createState() => _GameLifecycleObserverState();
}

class _GameLifecycleObserverState extends State<GameLifecycleObserver>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final GameViewModel viewModel = context.read<GameViewModel>();
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        viewModel.pauseTimer();
      case AppLifecycleState.resumed:
        viewModel.resumeTimer();
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
