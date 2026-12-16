import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/models/question_pack.dart';
import 'package:quizrena/data/sample_data/sample_questions.dart';
import 'package:quizrena/routes/app_router.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question_packs/pack_draft.dart';
import 'package:quizrena/views/screens/question_packs/sample_packs.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_editor.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_list.dart';
import 'package:quizrena/views/widgets/prepare_round.dart';
import 'package:quizrena/views/widgets/voice_command_button.dart';
import 'package:quizrena/views/widgets/voice_commands_help_sheet.dart';
import 'package:quizrena/core/validators/question_validator.dart';

class QuestionPacksScreen extends StatefulWidget {
  const QuestionPacksScreen({super.key});

  @override
  State<QuestionPacksScreen> createState() => _QuestionPacksScreenState();
}

class _QuestionPacksScreenState extends State<QuestionPacksScreen> {
  final PackDraft _draft = PackDraft();
  final List<QuestionPack> _myPacks = [...sampleMyPacks];
  final List<QuestionPack> _sharedPacks = [...sampleSharedPacks];

  bool _showShared = false;
  bool _editing = false;

  List<QuestionPack> get _visiblePacks => _showShared ? _sharedPacks : _myPacks;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _open(QuestionPack? pack) {
    _draft.load(pack);
    setState(() => _editing = true);
  }

  void _close() => setState(() => _editing = false);

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _save() {
    final String? nameError = QuestionValidator.validatePackName(
      _draft.name.text,
    );
    if (nameError != null) {
      _toast(nameError);
      return;
    }
    final saved = _draft.toPack(
      'pack-${DateTime.now().millisecondsSinceEpoch}',
    );
    setState(() {
      final index = _myPacks.indexWhere((pack) => pack.id == saved.id);
      if (index == -1) {
        _myPacks.insert(0, saved);
      } else {
        _myPacks[index] = saved;
      }
    });
    _draft.markSaved(saved);
    _toast('Pack saved');
  }

  Future<void> _play() async {
    final String? playError = QuestionValidator.validatePlayable(
      _draft.questions,
    );
    if (playError != null) {
      _toast(playError);
      return;
    }
    final List<Question> questions = await prepareRound(
      context,
      questionsFromPack(_draft.questions, packName: _draft.name.text.trim()),
    );
    if (!mounted) return;
    final GameViewModel? gameViewModel = Provider.of<GameViewModel?>(
      context,
      listen: false,
    );
    if (gameViewModel != null) {
      gameViewModel.reset();
      gameViewModel.startGame(questions: questions);
    }
    RouteGuards.navigateGuarded(
      context,
      AppRoutes.question,
      arguments: QuestionRouteArgs(initialQuestions: questions),
      fallbackBuilder: (_) => QuestionScreen(initialQuestions: questions),
    );
  }

  void _share() {
    if (_draft.isNew) {
      _toast('Save the pack before sharing it');
      return;
    }
    Clipboard.setData(
      ClipboardData(text: 'https://quizrena.app/pack/${_draft.pack!.id}'),
    );
    _toast('Share link copied');
  }

  Future<void> _delete() async {
    final pack = _draft.pack!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _DeletePackDialog(name: pack.name),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _myPacks.removeWhere((p) => p.id == pack.id);
      _editing = false;
    });
    _toast('"${pack.name}" deleted');
  }

  void _copy() {
    final copy = _draft.pack!.copyWith(
      id: 'pack-${DateTime.now().millisecondsSinceEpoch}',
    );
    setState(() {
      _myPacks.insert(0, copy);
      _showShared = false;
    });
    _open(copy);
    _toast('Saved to your packs');
  }

  void _handleVoiceCommand(VoiceCommandAction action) {
    switch (action) {
      case VoiceCommandAction.home:
        AppRouter.goHome(context);
      case VoiceCommandAction.help:
        VoiceCommandsHelpSheet.show(
          context,
          screen: VoiceScreenContext.questionPacks,
        );
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.tablet;
    final editorOnly = _editing && !wide;

    return PopScope(
      canPop: !editorOnly,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            editorOnly
                ? (_draft.isNew ? 'New pack' : 'Edit pack')
                : 'Question packs',
          ),
          leading: editorOnly
              ? IconButton(
                  onPressed: _close,
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Back to packs',
                )
              : Navigator.of(context).canPop()
              ? null
              : IconButton(
                  onPressed: () => AppRouter.goHome(context),
                  icon: const Icon(Icons.home_outlined),
                  tooltip: 'Back to Home',
                ),
          actions: [
            IconButton(
              onPressed: () => VoiceCommandsHelpSheet.show(
                context,
                screen: VoiceScreenContext.questionPacks,
              ),
              icon: const Icon(Icons.help_outline),
              tooltip: 'Voice commands',
            ),
            VoiceCommandButton(
              screen: VoiceScreenContext.questionPacks,
              compact: true,
              onCommand: _handleVoiceCommand,
            ),
          ],
        ),
        body: SafeArea(child: wide ? _buildWideLayout() : _buildPhoneLayout()),
        floatingActionButtonLocation: wide
            ? FloatingActionButtonLocation.startFloat
            : FloatingActionButtonLocation.endFloat,
        floatingActionButton: editorOnly || _showShared
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _open(null),
                icon: const Icon(Icons.add),
                label: const Text('New pack'),
              ),
      ),
    );
  }

  Widget _buildPhoneLayout() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      transitionBuilder: (child, animation) => SlideTransition(
        position: Tween(
          begin: const Offset(0.15, 0),
          end: Offset.zero,
        ).animate(animation),
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: _editing
          ? KeyedSubtree(key: const ValueKey('editor'), child: _buildEditor())
          : KeyedSubtree(key: const ValueKey('list'), child: _buildListPane()),
    );
  }

  Widget _buildWideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: _buildListPane()),
        const VerticalDivider(width: 1),
        Expanded(
          flex: 3,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _editing
                ? KeyedSubtree(
                    key: ValueKey(_draft.pack?.id ?? 'new'),
                    child: _buildEditor(),
                  )
                : _PickPackHint(onNewPack: () => _open(null)),
          ),
        ),
      ],
    );
  }

  Widget _buildEditor() {
    return PackEditor(
      draft: _draft,
      onSave: _save,
      onPlay: _play,
      onShare: _share,
      onDelete: _delete,
      onCopy: _copy,
    );
  }

  Widget _buildListPane() {
    return Column(
      children: [
        Padding(
          padding: AppSpacing.pagePadding,
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.folder),
                label: Text('My packs'),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.public),
                label: Text('Shared'),
              ),
            ],
            selected: {_showShared},
            onSelectionChanged: (selection) =>
                setState(() => _showShared = selection.first),
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: PackList(
              key: ValueKey(_showShared),
              packs: _visiblePacks,
              selectedId: _editing ? _draft.pack?.id : null,
              onOpen: _open,
              emptyMessage: _showShared
                  ? 'Nothing shared with you yet'
                  : 'Create your first pack',
            ),
          ),
        ),
      ],
    );
  }
}

class _PickPackHint extends StatelessWidget {
  const _PickPackHint({required this.onNewPack});

  final VoidCallback onNewPack;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.elasticOut,
            builder: (context, value, child) =>
                Transform.scale(scale: value, child: child),
            child: Icon(Icons.edit_note, size: 96, color: colors.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Pick a pack to edit',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.tonalIcon(
            onPressed: onNewPack,
            icon: const Icon(Icons.add),
            label: const Text('New pack'),
          ),
        ],
      ),
    );
  }
}

class _DeletePackDialog extends StatelessWidget {
  const _DeletePackDialog({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.delete_forever, color: colors.error),
      title: const Text('Delete pack?'),
      content: Text('"$name" and all of its questions will be removed.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
