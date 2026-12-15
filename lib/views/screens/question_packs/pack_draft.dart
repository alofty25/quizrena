import 'package:flutter/material.dart';
import 'package:quizrena/data/models/question_pack.dart';
import 'package:quizrena/core/validators/question_validator.dart';

class PackDraft extends ChangeNotifier {
  final TextEditingController name = TextEditingController();
  final TextEditingController question = TextEditingController();
  final List<TextEditingController> options = List.generate(
    4,
    (_) => TextEditingController(),
  );

  QuestionPack? pack;
  List<PackQuestion> questions = [];
  int? correctIndex;

  // Index of the question loaded into the form, null when adding a new one
  int? editingIndex;

  bool get isNew => pack == null;

  // The rule the question in the form breaks, or null when it can be added
  String? get questionError => QuestionValidator.validateQuestion(
    text: question.text,
    options: [for (final option in options) option.text],
    correctIndex: correctIndex,
  );

  bool get formComplete => questionError == null;

  // True once the player has typed or picked anything, so an empty form
  // does not start with an error message
  bool get formStarted =>
      question.text.isNotEmpty ||
          options.any((option) => option.text.isNotEmpty) ||
          correctIndex != null;

  // Rebuild whenever the draft or any field changes
  Listenable get changes => Listenable.merge([this, question, ...options]);

  void load(QuestionPack? pack) {
    this.pack = pack;
    name.text = pack?.name ?? '';
    questions = [...?pack?.questions];
    clearForm();
  }

  void markCorrect(int index) {
    correctIndex = index;
    notifyListeners();
  }

  void editQuestion(int index) {
    final picked = questions[index];
    editingIndex = index;
    question.text = picked.text;
    for (var i = 0; i < options.length; i++) {
      options[i].text = picked.options[i];
    }
    correctIndex = picked.correctIndex;
    notifyListeners();
  }

  void submitQuestion() {
    final submitted = PackQuestion(
      text: question.text.trim(),
      options: [for (final option in options) option.text.trim()],
      correctIndex: correctIndex!,
    );
    questions = [...questions];
    if (editingIndex == null) {
      questions.add(submitted);
    } else {
      questions[editingIndex!] = submitted;
    }
    clearForm();
  }

  void removeQuestion(int index) {
    questions = [...questions]..removeAt(index);
    final editing = editingIndex;
    if (editing == index) {
      clearForm();
      return;
    }
    if (editing != null && editing > index) editingIndex = editing - 1;
    notifyListeners();
  }

  void clearForm() {
    question.clear();
    for (final option in options) {
      option.clear();
    }
    correctIndex = null;
    editingIndex = null;
    notifyListeners();
  }

  void markSaved(QuestionPack saved) {
    pack = saved;
    notifyListeners();
  }

  QuestionPack toPack(String newId) {
    return QuestionPack(
      id: pack?.id ?? newId,
      name: name.text.trim(),
      questions: questions,
    );
  }

  @override
  void dispose() {
    name.dispose();
    question.dispose();
    for (final option in options) {
      option.dispose();
    }
    super.dispose();
  }
}
