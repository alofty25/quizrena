import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_pack.dart';
import 'package:quizrena/views/screens/question_packs/pack_draft.dart';
import 'package:quizrena/views/screens/question_packs/sample_packs.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_editor.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_list.dart';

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

  @override
  Widget build(BuildContext context) {
    final editorOnly = _editing;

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
              : null,
        ),
        body: SafeArea(child: _buildPhoneLayout()),
      ),
    );
  }

  // Phone: the list and the editor take turns, sliding in from the side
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

  Widget _buildEditor() {
    return PackEditor(draft: _draft);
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
