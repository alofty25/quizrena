/// Thrown when the Open Trivia DB request fails or returns no data.
class TriviaApiException implements Exception {
  const TriviaApiException(this.message);

  final String message;

  @override
  String toString() => 'TriviaApiException: $message';
}

/// Thrown when the device is offline and the cache cannot cover a request.
class NotEnoughQuestionsException implements Exception {
  const NotEnoughQuestionsException({
    required this.needed,
    required this.available,
  });

  final int needed;
  final int available;

  String get message => available == 0
      ? 'No saved questions for this category. Connect to the internet '
            'to download some.'
      : 'Only $available saved questions for this category, $needed needed. '
            'Pick fewer questions or connect to the internet.';

  @override
  String toString() => 'NotEnoughQuestionsException: $message';
}

/// Thrown when categories cannot be fetched and none are cached yet.
class NoCategoriesException implements Exception {
  const NoCategoriesException();

  String get message =>
      'Categories could not be loaded. Connect to the internet once to '
      'download them.';

  @override
  String toString() => 'NoCategoriesException: $message';
}
