import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/core/theme/qiri_chat_colors.dart';

/// Pill text field and round send button under the chat.
/// [rider] (Qiri) sits on top of the text field and moves with it,
/// also when the keyboard pushes the composer up.
class ChatComposer extends StatelessWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.canSend,
    required this.onSend,
    this.rider,
    this.riderHeight = 0,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final bool canSend;
  final ValueChanged<String> onSend;
  final Widget? rider;
  final double riderHeight;

  // How far Qiri sinks into the field so she looks like she's sitting on it
  static const double riderOverlap = AppSpacing.xs + 2;

  void _submit() {
    if (!canSend || controller.text.trim().isEmpty) {
      return;
    }
    onSend(controller.text);
    controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final QiriChatColors qiri = Theme.of(context).extension<QiriChatColors>()!;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final BorderRadius pill = BorderRadius.circular(AppSpacing.radiusFull);

    final Widget field = Container(
      decoration: BoxDecoration(
        borderRadius: pill,
        boxShadow: [
          BoxShadow(
            color: qiri.glow.withValues(alpha: 0.45),
            blurRadius: AppSpacing.md,
          ),
        ],
      ),
      child: TextField(
        key: const Key('qiri-input'),
        controller: controller,
        focusNode: focusNode,
        enabled: enabled,
        minLines: 1,
        maxLines: 4,
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => _submit(),
        style: textTheme.bodyLarge?.copyWith(color: qiri.onInput),
        cursorColor: qiri.userBubble,
        decoration: InputDecoration(
          hintText: enabled ? 'Ask me anything...' : 'Qiri is asleep',
          hintStyle: textTheme.bodyLarge?.copyWith(color: qiri.inputHint),
          filled: true,
          fillColor: qiri.input,
          contentPadding: AppSpacing.buttonPadding,
          border: OutlineInputBorder(
            borderRadius: pill,
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: pill,
            borderSide: BorderSide.none,
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: pill,
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: pill,
            borderSide: BorderSide(color: qiri.chipBorder, width: 2),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                field,
                if (rider != null)
                  Positioned(
                    key: const Key('qiri-rider'),
                    left: AppSpacing.md,
                    top: riderOverlap - riderHeight,
                    child: IgnorePointer(child: rider),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton.filled(
            onPressed: canSend ? _submit : null,
            style: IconButton.styleFrom(
              backgroundColor: qiri.userBubble,
              foregroundColor: qiri.onUserBubble,
              disabledBackgroundColor: qiri.panel,
              disabledForegroundColor: qiri.offline,
              minimumSize: const Size.square(AppSpacing.xxl),
              shadowColor: qiri.glow,
              elevation: AppSpacing.xs,
            ),
            icon: const Icon(Icons.send),
            tooltip: 'Send',
          ),
        ],
      ),
    );
  }
}
