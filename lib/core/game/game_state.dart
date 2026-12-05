/// Lifecycle states of a single Quizrena game session.
///
/// Mirrors the `matches.status` column in `docs/schema.sql`
/// (`setup` -> `playing` -> `finished`).
enum GameState {
  /// Session has not started yet; awaiting configuration and questions.
  setup,

  /// Session is active and accepting answers, timer ticks, and lifelines.
  playing,

  /// Session has ended; state is terminal and read-only for results/review.
  finished;

  /// Returns `true` only for valid one-way lifecycle transitions:
  /// - `setup` -> `playing`
  /// - `playing` -> `finished`
  bool canTransitionTo(GameState next) {
    return (this == GameState.setup && next == GameState.playing) ||
        (this == GameState.playing && next == GameState.finished);
  }
}
