class TriviaApiConfig {
  const TriviaApiConfig({
    required this.baseUrl,
    required this.connectTimeout,
    required this.receiveTimeout,
    this.defaultHeaders = const <String, dynamic>{
      'Accept': 'application/json',
    },
  });

  factory TriviaApiConfig.fromEnvironment() {
    return const TriviaApiConfig(
      baseUrl: String.fromEnvironment(
        'OPENTDB_BASE_URL',
        defaultValue: 'https://opentdb.com',
      ),
      connectTimeout: Duration(
        seconds: int.fromEnvironment(
          'OPENTDB_CONNECT_TIMEOUT_SECONDS',
          defaultValue: 10,
        ),
      ),
      receiveTimeout: Duration(
        seconds: int.fromEnvironment(
          'OPENTDB_RECEIVE_TIMEOUT_SECONDS',
          defaultValue: 10,
        ),
      ),
    );
  }

  final String baseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Map<String, dynamic> defaultHeaders;
}
