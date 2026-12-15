import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/repositories/chat_repository.dart';
import 'package:quizrena/views/screens/support_chat/support_chat_screen.dart';
import 'package:quizrena/views/screens/support_chat/widgets/chat_composer.dart';
import 'package:quizrena/views/widgets/qiri_avatar.dart';
import 'package:quizrena/viewmodels/chat_view_model.dart';

import '../helpers/fake_chatbot.dart';

void main() {
  Widget buildScreen(ChatRepository? repository) {
    return Provider<ChatRepository?>.value(
      value: repository,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SupportChatScreen(),
      ),
    );
  }

  Finder qiriImage(QiriPose pose) {
    return find.byWidgetPredicate(
      (Widget widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName == QiriAvatar.assetFor(pose),
    );
  }

  testWidgets('sleeping state shows the sleeping Qiri, text and Retry', (
    WidgetTester tester,
  ) async {
    final FakeAdapter adapter = FakeAdapter(
      failsWith(DioExceptionType.connectionError),
    );
    await tester.pumpWidget(buildScreen(fakeRepository(adapter)));
    await tester.pumpAndSettle();

    expect(qiriImage(QiriPose.sleeping), findsOneWidget);
    expect(find.text('Qiri is sleeping at the moment'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    final TextField input = tester.widget<TextField>(find.byType(TextField));
    expect(input.enabled, isFalse);
    final IconButton send = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.send),
    );
    expect(send.onPressed, isNull);
  });

  testWidgets('Retry wakes Qiri when the server is back', (
    WidgetTester tester,
  ) async {
    final FakeAdapter adapter = FakeAdapter(
      failsWith(DioExceptionType.connectionTimeout),
    );
    await tester.pumpWidget(buildScreen(fakeRepository(adapter)));
    await tester.pumpAndSettle();

    adapter.handler = replies('Hi!');
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Qiri is sleeping at the moment'), findsNothing);
    expect(qiriImage(QiriPose.idle), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
  });

  testWidgets('a question gets Qiri\'s answer in the chat', (
    WidgetTester tester,
  ) async {
    final FakeAdapter adapter = FakeAdapter(
      replies('50/50 removes two wrong answers.'),
    );
    await tester.pumpWidget(buildScreen(fakeRepository(adapter)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'What are lifelines?');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(find.text('What are lifelines?'), findsOneWidget);
    expect(find.text('50/50 removes two wrong answers.'), findsOneWidget);
  });

  testWidgets('a streaming reply grows and stays in view', (
    WidgetTester tester,
  ) async {
    final StreamController<Uint8List> events = StreamController<Uint8List>();
    await tester.pumpWidget(
      buildScreen(fakeRepository(FakeAdapter(streams(events)))),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Tell me everything');
    await tester.tap(find.byTooltip('Send'));
    await tester.pump(const Duration(milliseconds: 500));

    events.add(sseEvent('Start.'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Start.'), findsOneWidget);

    ScrollPosition position() => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    Future<void> addLines() async {
      events.add(sseEvent('\nAnother line of the answer.' * 30));
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }

    await addLines();
    expect(position().maxScrollExtent, greaterThan(0));
    expect(position().extentAfter, closeTo(0, 1));

    // Scrolling up to read stops the following
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 200));
    await tester.pump();
    final double reading = position().pixels;
    await addLines();
    expect(position().pixels, closeTo(reading, 1));

    events.add(sseDone);
    await tester.pumpAndSettle();
  });

  testWidgets('without a chatbot Qiri just sleeps', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildScreen(null));
    await tester.pumpAndSettle();

    expect(find.text(ChatViewModel.sleepingText), findsOneWidget);
  });

  // Qiri's feet sit just inside the top edge of the text field
  void expectQiriOnField(WidgetTester tester) {
    final Rect qiri = tester.getRect(find.byKey(const Key('qiri-rider')));
    final Rect field = tester.getRect(find.byKey(const Key('qiri-input')));
    expect(qiri.bottom, closeTo(field.top + ChatComposer.riderOverlap, 0.5));
    expect(qiri.left, greaterThan(field.left));
    expect(qiri.right, lessThan(field.right));
  }

  testWidgets('Qiri rests on the text field', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildScreen(fakeRepository(FakeAdapter(replies('Hi')))),
    );
    await tester.pumpAndSettle();

    expectQiriOnField(tester);
  });

  testWidgets('Qiri is lifted with the text field when the keyboard opens', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      buildScreen(fakeRepository(FakeAdapter(replies('Hi')))),
    );
    await tester.pumpAndSettle();
    final double fieldTopBefore = tester
        .getRect(find.byKey(const Key('qiri-input')))
        .top;

    await tester.tap(find.byKey(const Key('qiri-input')));
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();

    final double fieldTopAfter = tester
        .getRect(find.byKey(const Key('qiri-input')))
        .top;
    expect(fieldTopAfter, closeTo(fieldTopBefore - 300, 0.5));
    expectQiriOnField(tester);
  });
}
