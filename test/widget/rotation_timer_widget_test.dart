import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/views/widgets/game_lifecycle_observer.dart';

Question _makeQuestion(int index) {
  return Question.fromJson(<String, dynamic>{
    'category': 'History',
    'type': 'multiple',
    'difficulty': 'medium',
    'question': 'Historical question #$index?',
    'correct_answer': 'Correct $index',
    'incorrect_answers': <String>[
      'Wrong ${index}A',
      'Wrong ${index}B',
      'Wrong ${index}C',
    ],
  }, random: Random(50 + index));
}

class _FakeClock {
  _FakeClock() : _now = DateTime.utc(2026, 12, 4, 18);

  DateTime _now;

  DateTime call() => _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }
}

/// Minimal consumer harness mimicking the Question screen backed by
/// [GameViewModel] via [Provider] and wrapped with [GameLifecycleObserver].
class _MinimalQuestionHarness extends StatelessWidget {
  const _MinimalQuestionHarness();

  @override
  Widget build(BuildContext context) {
    final Orientation orientation = MediaQuery.orientationOf(context);
    return GameLifecycleObserver(
      child: Scaffold(
        body: Consumer<GameViewModel>(
          builder: (BuildContext context, GameViewModel vm, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('orientation:${orientation.name}'),
                Text('questionIndex:${vm.currentIndex}'),
                Text('remaining:${vm.remainingSeconds}'),
                Text('score:${vm.score}'),
                Text('selected:${vm.selectedOption ?? "none"}'),
                Text('paused:${vm.isPaused}'),
                for (final String option in vm.visibleOptions)
                  TextButton(
                    onPressed: () => vm.selectOption(option),
                    child: Text(option),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

void main() {
  testWidgets(
    'preserves remaining time, score, selected answer, and question index across portrait -> landscape rotation',
    (WidgetTester tester) async {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        random: Random(11),
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
      ];
      vm.startGame(questions: questions, secondsPerQuestion: 15);

      // Score Q1 immediately so score is non-zero (+150) and we are on Q2 (index 1).
      vm.submitAnswer(questions[0].correctAnswer);
      expect(vm.score, 150);
      expect(vm.currentIndex, 1);

      // Start in portrait viewport.
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 1600);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider<GameViewModel>.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const _MinimalQuestionHarness(),
          ),
        ),
      );

      expect(find.text('orientation:portrait'), findsOneWidget);
      expect(find.text('questionIndex:1'), findsOneWidget);
      expect(find.text('remaining:15'), findsOneWidget);
      expect(find.text('score:150'), findsOneWidget);

      // Advance timer partially by 4s (11s remaining) and tap an option to select it.
      clock.advance(const Duration(seconds: 4));
      vm.tickTimer();
      await tester.pump();
      expect(find.text('remaining:11'), findsOneWidget);

      final String chosenOption = questions[1].correctAnswer;
      await tester.tap(find.text(chosenOption));
      await tester.pump();
      expect(find.text('selected:$chosenOption'), findsOneWidget);

      // Snapshot option order before rotation.
      final List<String> optionsBeforeRotation = List<String>.from(
        vm.visibleOptions,
      );

      // Simulate device rotation: portrait -> landscape.
      tester.view.physicalSize = const Size(1600, 800);
      await tester.pump();

      // Orientation updated, while all active game state stayed intact and unpaused.
      expect(find.text('orientation:landscape'), findsOneWidget);
      expect(find.text('questionIndex:1'), findsOneWidget);
      expect(find.text('remaining:11'), findsOneWidget);
      expect(find.text('score:150'), findsOneWidget);
      expect(find.text('selected:$chosenOption'), findsOneWidget);
      expect(find.text('paused:false'), findsOneWidget);
      expect(vm.visibleOptions, orderedEquals(optionsBeforeRotation));
    },
  );

  testWidgets(
    'GameLifecycleObserver pauses timer when backgrounded and resumes with exact remaining time',
    (WidgetTester tester) async {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        random: Random(12),
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      vm.startGame(
        questions: <Question>[_makeQuestion(1), _makeQuestion(2)],
        secondsPerQuestion: 15,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<GameViewModel>.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const _MinimalQuestionHarness(),
          ),
        ),
      );

      // Advance 4s in foreground -> 11s left.
      clock.advance(const Duration(seconds: 4));
      vm.tickTimer();
      await tester.pump();
      expect(find.text('remaining:11'), findsOneWidget);

      // App becomes inactive (e.g., incoming call / dialog) -> pauses timer.
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(vm.isPaused, isTrue);
      expect(find.text('paused:true'), findsOneWidget);

      // App transitions fully to background (paused).
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(vm.isPaused, isTrue);

      // 30s pass while app is backgrounded -> remaining stays 11s.
      clock.advance(const Duration(seconds: 30));
      vm.tickTimer();
      expect(vm.remainingSeconds, 11);
      expect(vm.currentIndex, 0);

      // App returns to foreground -> resumes cleanly from 11s.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(vm.isPaused, isFalse);
      expect(find.text('paused:false'), findsOneWidget);
      expect(find.text('remaining:11'), findsOneWidget);
      expect(find.text('questionIndex:0'), findsOneWidget);
    },
  );
}
