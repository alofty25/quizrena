import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/question_language_viewmodel.dart';

/// Gets [questions] ready in the chosen language, call it just before opening
/// the question screen.
Future<List<Question>> prepareRound(
  BuildContext context,
  List<Question> questions,
) async {
  final viewModel = Provider.of<QuestionLanguageViewModel?>(
    context,
    listen: false,
  );
  if (viewModel == null) return questions;
  if (viewModel.language == QuestionLanguage.english) {
    return viewModel.prepareRound(questions);
  }

  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _PreparingDialog(),
  );
  final prepared = await viewModel.prepareRound(questions);
  if (context.mounted) navigator.pop();
  return prepared;
}

class _PreparingDialog extends StatelessWidget {
  const _PreparingDialog();

  @override
  Widget build(BuildContext context) {
    return const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: AppSpacing.lg),
            Expanded(child: Text('Preparing questions...')),
          ],
        ),
      ),
    );
  }
}
