import '../game/game_state.dart';

/// Thrown when an operation or state transition is attempted in an invalid
/// [GameState] (or violates a session rule such as reusing a lifeline).
///
/// Extends [StateError] so callers catching either [GameStateException] or
/// [StateError] handle invalid game transitions consistently.
class GameStateException extends StateError {
  GameStateException({
    required this.currentState,
    required this.action,
    required String message,
    this.attemptedState,
  }) : super(message);

  /// The state the engine was in when the invalid operation was attempted.
  final GameState currentState;

  /// The target state that was rejected, if this was a state transition.
  final GameState? attemptedState;

  /// Short description of the rejected action (e.g. `submitAnswer`).
  final String action;

  @override
  String toString() {
    final String transition = attemptedState == null
        ? ''
        : ' (${currentState.name} -> ${attemptedState!.name})';
    return 'GameStateException [$action$transition]: $message';
  }
}
