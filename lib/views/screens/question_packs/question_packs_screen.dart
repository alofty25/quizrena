import 'package:flutter/material.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_pack.dart';
import 'package:quizrena/views/screens/question_packs/sample_packs.dart';

class QuestionPacksScreen extends StatefulWidget {
  const QuestionPacksScreen({super.key});

  @override
  State<QuestionPacksScreen> createState() => _QuestionPacksScreenState();
}

class _QuestionPacksScreenState extends State<QuestionPacksScreen> {
  final List<QuestionPack> _myPacks = [...sampleMyPacks];
  final List<QuestionPack> _sharedPacks = [...sampleSharedPacks];
  bool _showShared = false;

  List<QuestionPack> get _visiblePacks => _showShared ? _sharedPacks : _myPacks;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Question packs')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= Breakpoints.tablet) {
              return _buildWideLayout(context);
            }
            return _buildPhoneLayout(context);
          },
        ),
      ),
    );
  }

  Widget _buildPhoneLayout(BuildContext context) {
    return _buildListPane();
  }

  Widget _buildWideLayout(BuildContext context) {
    return _buildListPane();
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
          child: ListView.builder(
            itemCount: _visiblePacks.length,
            itemBuilder: (context, index) {
              final pack = _visiblePacks[index];
              return ListTile(
                title: Text(pack.name),
                subtitle: Text('${pack.questions.length} questions'),
              );
            },
          ),
        ),
      ],
    );
  }
}
