enum ChatRole { user, assistant }

/// One line in the support chat. Kept in memory only.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.isError = false,
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime createdAt;

  /// Shown in the chat but never sent back to the model.
  final bool isError;

  bool get isUser => role == ChatRole.user;

  ChatMessage copyWith({String? text, bool? isError}) {
    return ChatMessage(
      id: id,
      role: role,
      text: text ?? this.text,
      createdAt: createdAt,
      isError: isError ?? this.isError,
    );
  }

  /// The OpenAI chat format llama-server expects.
  Map<String, String> toJson() => {'role': role.name, 'content': text};
}
