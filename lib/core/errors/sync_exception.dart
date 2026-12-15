/// The server could not be reached, so trying the next score is pointless.
class SyncConnectionException implements Exception {
  const SyncConnectionException(this.code);

  /// Short reason, kept in `pending_scores.last_error`.
  final String code;

  @override
  String toString() => code;
}
