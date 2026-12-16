import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart' as core;
import 'package:flutter_chat_ui/flutter_chat_ui.dart' as ui;
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/core/theme/qiri_chat_colors.dart';
import 'package:quizrena/data/models/chat_message.dart';
import 'package:quizrena/data/repositories/chat_repository.dart';
import 'package:quizrena/viewmodels/chat_view_model.dart';
import 'package:quizrena/views/screens/support_chat/widgets/chat_composer.dart';
import 'package:quizrena/views/screens/support_chat/widgets/qiri_header.dart';
import 'package:quizrena/views/screens/support_chat/widgets/sleeping_panel.dart';
import 'package:quizrena/views/widgets/qiri_avatar.dart';

/// Support chat with Qiri, the local model running on the dev laptop.
/// Styled after Qiri's character sheet; Qiri rests on the text field.
class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key});

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  static const String _userId = 'user';
  static const String _qiriId = 'qiri';

  /// Height of Qiri sitting on the text field.
  static const double _qiriSize = 96;

  static const List<String> _suggestions = [
    'How does scoring work?',
    'What are lifelines?',
    'Can I play offline?',
    'How do I play with friends?',
  ];

  late final ChatViewModel _viewModel;
  final core.InMemoryChatController _chatController =
      core.InMemoryChatController();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  /// Keep the newest text in view. Off while the user reads older messages.
  bool _followReply = true;

  @override
  void initState() {
    super.initState();
    // Null in tests that don't provide the chatbot, Qiri just sleeps
    _viewModel = ChatViewModel(repository: context.read<ChatRepository?>());
    _viewModel.addListener(_syncMessages);
    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        _viewModel.wake();
      }
    });
    _viewModel.checkHealth();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_syncMessages);
    _viewModel.dispose();
    _chatController.dispose();
    _scrollController.dispose();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // The view-model owns the messages, the chat list only mirrors them
  void _syncMessages() {
    final List<ChatMessage> messages = _viewModel.messages;
    final int shown = _chatController.messages.length;

    // Only the last message can still be growing
    if (shown > 0) {
      final core.Message old = _chatController.messages[shown - 1];
      final core.Message updated = _toChatUi(messages[shown - 1]);
      if (old != updated) {
        _chatController.updateMessage(old, updated);
        _scrollToReply();
      }
    }

    for (final ChatMessage message in messages.skip(shown)) {
      if (message.isUser) {
        _followReply = true;
      }
      _chatController.insertMessage(_toChatUi(message));
    }
  }

  core.Message _toChatUi(ChatMessage message) {
    return core.Message.text(
      id: message.id,
      authorId: message.isUser ? _userId : _qiriId,
      createdAt: message.createdAt,
      text: message.text,
    );
  }

  // The chat list scrolls for new messages, but not when one gets longer
  void _scrollToReply() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _followReply && _scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.direction == ScrollDirection.forward) {
      _followReply = false;
    } else if (notification.metrics.extentAfter < 1) {
      _followReply = true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final QiriChatColors qiri = Theme.of(context).extension<QiriChatColors>()!;

    return Scaffold(
      backgroundColor: qiri.backgroundBottom,
      appBar: AppBar(
        backgroundColor: qiri.backgroundTop,
        surfaceTintColor: qiri.backgroundTop,
        foregroundColor: qiri.onBackground,
        title: ListenableBuilder(
          listenable: _viewModel,
          builder: (BuildContext context, Widget? child) {
            return QiriHeader(
              statusText: _viewModel.statusText,
              isOnline: !_viewModel.isSleeping && !_viewModel.isDozing,
            );
          },
        ),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [qiri.backgroundTop, qiri.backgroundBottom],
          ),
        ),
        child: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (BuildContext context, Widget? child) {
              return Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        NotificationListener<UserScrollNotification>(
                          onNotification: _onUserScroll,
                          child: _buildChat(context, qiri),
                        ),
                        if (_viewModel.isSleeping)
                          Center(
                            child: SleepingPanel(
                              onRetry: _viewModel.checkHealth,
                            ),
                          )
                        else if (_viewModel.messages.isEmpty)
                          _buildSuggestions(context, qiri),
                      ],
                    ),
                  ),
                  ChatComposer(
                    controller: _textController,
                    focusNode: _focusNode,
                    enabled: _viewModel.canType,
                    canSend: _viewModel.canSend,
                    onSend: _viewModel.send,
                    riderHeight: _qiriSize,
                    rider: _buildQiri(context, qiri),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // Qiri sitting on the text field, with a typing bubble beside her
  Widget _buildQiri(BuildContext context, QiriChatColors qiri) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        QiriAvatar(pose: _viewModel.pose, size: _qiriSize),
        if (_viewModel.isWaiting)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: qiri.qiriBubble,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: Padding(
                padding: AppSpacing.badgePadding,
                child: ui.IsTypingIndicator(color: qiri.onQiriBubble),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildChat(BuildContext context, QiriChatColors qiri) {
    return ui.Chat(
      currentUserId: _userId,
      chatController: _chatController,
      theme: _chatTheme(Theme.of(context), qiri),
      // An empty decoration lets the page gradient show through
      decoration: const BoxDecoration(),
      resolveUser: (String id) async {
        return core.User(id: id, name: id == _qiriId ? 'Qiri' : 'You');
      },
      onMessageSend: _viewModel.send,
      builders: core.Builders(
        chatAnimatedListBuilder: (_, core.ChatItem itemBuilder) =>
            ui.ChatAnimatedList(
              itemBuilder: itemBuilder,
              scrollController: _scrollController,
            ),
        // Our composer sits below the chat; keep room above it for Qiri
        composerBuilder: (_) =>
            const _ReserveSpace(height: _qiriSize - ChatComposer.riderOverlap),
        // Suggestions are drawn by us so they follow the view-model
        emptyChatListBuilder: (_) => const SizedBox.shrink(),
        chatMessageBuilder:
            (
              BuildContext context,
              core.Message message,
              int index,
              Animation<double> animation,
              Widget child, {
              bool? isRemoved,
              required bool isSentByMe,
              core.MessageGroupStatus? groupStatus,
            }) {
              return ui.ChatMessage(
                message: message,
                index: index,
                animation: animation,
                isRemoved: isRemoved,
                groupStatus: groupStatus,
                leadingWidget: isSentByMe
                    ? null
                    : const Padding(
                        padding: EdgeInsetsDirectional.only(end: AppSpacing.xs),
                        child: QiriAvatar(pose: QiriPose.idle, size: 32),
                      ),
                child: child,
              );
            },
      ),
    );
  }

  // ChatTheme.fromThemeData wants the material_ui ThemeData, so map
  // Qiri's colors and our text theme by hand
  core.ChatTheme _chatTheme(ThemeData theme, QiriChatColors qiri) {
    final TextTheme text = theme.textTheme;
    return core.ChatTheme(
      colors: core.ChatColors(
        primary: qiri.userBubble,
        onPrimary: qiri.onUserBubble,
        surface: qiri.backgroundBottom,
        onSurface: qiri.onQiriBubble,
        surfaceContainerLow: qiri.panel,
        surfaceContainer: qiri.qiriBubble,
        surfaceContainerHigh: qiri.chip,
      ),
      typography: core.ChatTypography(
        bodyLarge: text.bodyLarge!,
        bodyMedium: text.bodyLarge!,
        bodySmall: text.bodySmall!,
        labelLarge: text.labelLarge!,
        labelMedium: text.labelMedium!,
        labelSmall: text.labelSmall!,
      ),
      shape: const BorderRadius.all(Radius.circular(AppSpacing.radiusLg)),
    );
  }

  Widget _buildSuggestions(BuildContext context, QiriChatColors qiri) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: qiri.qiriBubble,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                boxShadow: [
                  BoxShadow(
                    color: qiri.glow.withValues(alpha: 0.4),
                    blurRadius: AppSpacing.md,
                  ),
                ],
              ),
              child: Padding(
                padding: AppSpacing.cardPadding,
                child: Text(
                  'Hey there! 👋\nWhat can I help you with?',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    color: qiri.onQiriBubble,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.center,
              children: [
                for (final String question in _suggestions)
                  ActionChip(
                    label: Text(question),
                    labelStyle: textTheme.labelLarge?.copyWith(
                      color: qiri.onChip,
                    ),
                    backgroundColor: qiri.chip,
                    disabledColor: qiri.chip,
                    side: BorderSide(color: qiri.chipBorder),
                    shadowColor: qiri.glow,
                    elevation: AppSpacing.xs,
                    onPressed: _viewModel.canSend
                        ? () => _viewModel.send(question)
                        : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tells the chat list how much room to leave at the bottom.
class _ReserveSpace extends StatefulWidget {
  const _ReserveSpace({required this.height});

  final double height;

  @override
  State<_ReserveSpace> createState() => _ReserveSpaceState();
}

class _ReserveSpaceState extends State<_ReserveSpace> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ui.ComposerHeightNotifier>().setHeight(widget.height);
      }
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
