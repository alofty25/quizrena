import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/views/screens/question_packs/question_packs_screen.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_card.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_editor.dart';

const Size _phone = Size(400, 900);
const Size _tablet = Size(1100, 800);

Future<void> _pump(
  WidgetTester tester, {
  Size size = _phone,
  ThemeData? theme,
}) async {
  _resize(tester, size);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      home: const QuestionPacksScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

void _resize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
}

Future<void> _fillQuestion(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextField, 'Question'),
    'What colour is the sky?',
  );
  const options = ['Green', 'Blue', 'Red', 'Yellow'];
  for (var i = 0; i < 4; i++) {
    await tester.enterText(
      find.widgetWithText(TextField, 'Option ${'ABCD'[i]}'),
      options[i],
    );
  }
}

void main() {
  testWidgets('phone shows the list, then the editor on tap', (tester) async {
    await _pump(tester);

    expect(find.byType(PackCard), findsNWidgets(3));
    expect(find.byType(PackEditor), findsNothing);

    await tester.tap(find.text('Space facts'));
    await tester.pumpAndSettle();

    expect(find.byType(PackEditor), findsOneWidget);
    expect(find.byType(PackCard), findsNothing);
    expect(find.text('Edit pack'), findsOneWidget);
  });

  testWidgets('tablet shows list and editor side by side', (tester) async {
    await _pump(tester, size: _tablet);

    expect(find.text('Pick a pack to edit'), findsOneWidget);

    await tester.tap(find.text('Space facts'));
    await tester.pumpAndSettle();

    expect(find.byType(PackEditor), findsOneWidget);
    expect(find.byType(PackCard), findsNWidgets(3));
    expect(
      tester.getTopLeft(find.byType(PackEditor)).dx,
      greaterThan(tester.getTopRight(find.byType(PackCard).first).dx),
    );
  });

  testWidgets('shared tab lists packs from friends', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Shared'));
    await tester.pumpAndSettle();

    expect(find.text('Ancient Egypt'), findsOneWidget);
    expect(find.text('Nour'), findsOneWidget);
    expect(find.text('New pack'), findsNothing);
  });

  testWidgets('adds a question once one answer is marked correct', (
    tester,
  ) async {
    await _pump(tester, size: _tablet);
    await tester.tap(find.text('New pack').first);
    await tester.pumpAndSettle();

    await _fillQuestion(tester);
    await tester.pump();
    final addButton = find.widgetWithText(FilledButton, 'Add question');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNull);

    await tester.tap(find.byTooltip('Mark B as correct'));
    await tester.pump();
    expect(tester.widget<FilledButton>(addButton).onPressed, isNotNull);

    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.text('What colour is the sky?'), findsOneWidget);
    expect(find.text('Blue'), findsOneWidget);
  });

  testWidgets('unsaved text survives rotation', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('New pack'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Pack name'),
      'Half-written pack',
    );
    await _fillQuestion(tester);

    _resize(tester, _tablet);
    await tester.pumpAndSettle();
    expect(find.text('Half-written pack'), findsOneWidget);
    expect(find.text('What colour is the sky?'), findsOneWidget);

    _resize(tester, _phone);
    await tester.pumpAndSettle();
    expect(find.text('Half-written pack'), findsOneWidget);
    expect(find.text('Yellow'), findsOneWidget);
  });

  testWidgets('saving a new pack adds it to the list', (tester) async {
    await _pump(tester, size: _tablet);
    await tester.tap(find.text('New pack').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Pack name'),
      'Brand new',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(PackCard), findsNWidgets(4));
    expect(find.text('Pack saved'), findsOneWidget);
  });

  testWidgets('deleting asks first, then removes the pack', (tester) async {
    await _pump(tester, size: _tablet);
    await tester.tap(find.text('Flutter basics'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete pack'));
    await tester.pumpAndSettle();
    expect(find.text('Delete pack?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.byType(PackCard), findsNWidgets(2));
    expect(find.text('Pick a pack to edit'), findsOneWidget);
  });

  testWidgets('dark theme builds without errors', (tester) async {
    await _pump(tester, size: _tablet, theme: AppTheme.darkTheme);
    await tester.tap(find.text('Space facts'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
  testWidgets('a question with no correct answer shows the rule', (
    tester,
  ) async {
    await _pump(tester, size: _tablet);
    await tester.tap(find.text('New pack').first);
    await tester.pumpAndSettle();

    await _fillQuestion(tester);
    await tester.pump();

    expect(find.text('Mark exactly one option as correct'), findsOneWidget);
    final addButton = find.widgetWithText(FilledButton, 'Add question');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNull);
  });

  testWidgets('duplicate options cannot be added and say why', (tester) async {
    await _pump(tester, size: _tablet);
    await tester.tap(find.text('New pack').first);
    await tester.pumpAndSettle();

    await _fillQuestion(tester);
    // Same as Option A ("Green"), ignoring case
    await tester.enterText(find.widgetWithText(TextField, 'Option B'), 'green');
    await tester.tap(find.byTooltip('Mark B as correct'));
    await tester.pump();

    expect(find.text('The 4 options must all be different'), findsOneWidget);
    final addButton = find.widgetWithText(FilledButton, 'Add question');
    expect(tester.widget<FilledButton>(addButton).onPressed, isNull);
  });
}
