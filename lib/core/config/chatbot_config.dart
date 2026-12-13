/// Where the Qiri support assistant (a local llama-server) is reached.
///
/// Set at build time, never hardcoded:
/// `flutter run --dart-define-from-file=env/emulator.json`
class ChatbotConfig {
  const ChatbotConfig({required this.baseUrl, this.model = defaultModel});

  factory ChatbotConfig.fromEnvironment() {
    return const ChatbotConfig(
      baseUrl: String.fromEnvironment('CHATBOT_BASE_URL'),
      model: String.fromEnvironment(
        'CHATBOT_MODEL',
        defaultValue: defaultModel,
      ),
    );
  }

  // llama-server answers with whatever model it loaded, the name is a label
  static const String defaultModel = 'qwen3.5-4b';

  final String baseUrl;
  final String model;

  bool get isConfigured => baseUrl.isNotEmpty;
}
