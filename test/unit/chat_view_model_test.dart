import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/models/chat_message.dart';
import 'package:quizrena/data/repositories/chat_repository.dart';
import 'package:quizrena/viewmodels/chat_view_model.dart';

import '../helpers/fake_chatbot.dart';

void main() {
  late FakeAdapter adapter;

  ChatViewModel createViewModel({
    Duration idleTimeout = const Duration(minutes: 2),
  }) {
    return ChatViewModel(
      repository: fakeRepository(adapter),
      idleTimeout: idleTimeout,
      reactionTime: const Duration(milliseconds: 20),
    );
  }

  group('ChatViewModel when the model is unreachable', () {
    test('connection error on the health check ends in sleeping', () async {
      adapter = FakeAdapter(failsWith(DioExceptionType.connectionError));
      final ChatViewModel viewModel = createViewModel();

      await viewModel.checkHealth();

      expect(viewModel.status, ChatStatus.sleeping);
      expect(viewModel.pose, QiriPose.sleeping);
      expect(viewModel.canType, isFalse);
    });

    test('connection timeout on the health check ends in sleeping', () async {
      adapter = FakeAdapter(failsWith(DioExceptionType.connectionTimeout));
      final ChatViewModel viewModel = createViewModel();

      await expectLater(viewModel.checkHealth(), completes);

      expect(viewModel.status, ChatStatus.sleeping);
    });

    test('timeout while waiting for a reply ends in sleeping', () async {
      adapter = FakeAdapter(replies('unused'));
      final ChatViewModel viewModel = createViewModel();
      await viewModel.checkHealth();

      adapter.handler = failsWith(DioExceptionType.receiveTimeout);
      await expectLater(viewModel.send('How does scoring work?'), completes);

      expect(viewModel.status, ChatStatus.sleeping);
      expect(viewModel.messages.single.isUser, isTrue);
    });

    test('no base url means sleeping without any request', () async {
      adapter = FakeAdapter(replies('unused'));
      final ChatViewModel viewModel = ChatViewModel(
        repository: fakeRepository(adapter, baseUrl: ''),
      );

      await viewModel.checkHealth();

      expect(viewModel.status, ChatStatus.sleeping);
      expect(adapter.requests, isEmpty);
    });

    test('no repository at all means sleeping', () async {
      final ChatViewModel viewModel = ChatViewModel(repository: null);

      await viewModel.checkHealth();

      expect(viewModel.status, ChatStatus.sleeping);
    });

    test('retry wakes Qiri once the server is back', () async {
      adapter = FakeAdapter(failsWith(DioExceptionType.connectionError));
      final ChatViewModel viewModel = createViewModel();
      await viewModel.checkHealth();

      adapter.handler = replies('Hi!');
      await viewModel.checkHealth();

      expect(viewModel.status, ChatStatus.online);
      expect(viewModel.pose, QiriPose.idle);
    });
  });

  group('ChatViewModel when the model answers', () {
    test('a reply is appended as an assistant message', () async {
      adapter = FakeAdapter(replies('You get 100 points per right answer.'));
      final ChatViewModel viewModel = createViewModel();
      await viewModel.checkHealth();

      await viewModel.send('How does scoring work?');

      expect(viewModel.status, ChatStatus.online);
      expect(viewModel.messages, hasLength(2));
      expect(viewModel.messages.last.role, ChatRole.assistant);
      expect(
        viewModel.messages.last.text,
        'You get 100 points per right answer.',
      );
      expect(viewModel.pose, QiriPose.solved);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(viewModel.pose, QiriPose.idle);
    });

    test('shows thinking while waiting for the reply', () async {
      adapter = FakeAdapter(replies('Sure!'));
      final ChatViewModel viewModel = createViewModel();
      await viewModel.checkHealth();

      final Future<void> sending = viewModel.send('Hi');
      expect(viewModel.status, ChatStatus.typing);
      expect(viewModel.pose, QiriPose.thinking);
      await sending;
    });

    test('a server error keeps Qiri online but confused', () async {
      adapter = FakeAdapter(replies('unused'));
      final ChatViewModel viewModel = createViewModel();
      await viewModel.checkHealth();

      adapter.handler = (RequestOptions options) async =>
          jsonBody({'error': 'boom'}, status: 500);
      await viewModel.send('Hi');

      expect(viewModel.status, ChatStatus.online);
      expect(viewModel.pose, QiriPose.confused);
      expect(viewModel.messages.last.isError, isTrue);
    });

    test('empty text is not sent', () async {
      adapter = FakeAdapter(replies('Hi'));
      final ChatViewModel viewModel = createViewModel();
      await viewModel.checkHealth();

      await viewModel.send('   ');

      expect(viewModel.messages, isEmpty);
    });

    test('dozes off after the idle timeout and wakes on tap', () async {
      adapter = FakeAdapter(replies('Hi'));
      final ChatViewModel viewModel = createViewModel(
        idleTimeout: const Duration(milliseconds: 20),
      );
      await viewModel.checkHealth();

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(viewModel.isDozing, isTrue);
      expect(viewModel.pose, QiriPose.sleeping);
      expect(viewModel.canType, isTrue);
      expect(viewModel.canSend, isTrue);

      viewModel.wake();
      await Future<void>.delayed(Duration.zero);
      expect(viewModel.isDozing, isFalse);
      viewModel.dispose();
    });
  });

  group('ChatViewModel while a reply streams in', () {
    late StreamController<Uint8List> events;
    late ChatViewModel viewModel;

    setUp(() async {
      events = StreamController<Uint8List>();
      adapter = FakeAdapter(streams(events));
      viewModel = createViewModel();
      await viewModel.checkHealth();
    });

    test('one message grows until the reply is done', () async {
      final Future<void> sending = viewModel.send('Hi');
      await pumpEventQueue();
      expect(viewModel.isWaiting, isTrue);

      events.add(sseEvent('Hello'));
      await pumpEventQueue();
      expect(viewModel.messages.last.text, 'Hello');
      expect(viewModel.status, ChatStatus.typing);
      expect(viewModel.isWaiting, isFalse);
      expect(viewModel.canSend, isFalse);
      final String id = viewModel.messages.last.id;

      events.add(sseEvent(' there'));
      events.add(sseDone);
      await sending;

      expect(viewModel.messages, hasLength(2));
      expect(viewModel.messages.last.text, 'Hello there');
      expect(viewModel.messages.last.id, id);
      expect(viewModel.status, ChatStatus.online);
      expect((adapter.requests.last.data as Map)['stream'], isTrue);
    });

    test('events and emoji split between packets are put together', () async {
      final Future<void> sending = viewModel.send('Hi');
      for (final int byte in sseEvent('Hey 👋')) {
        events.add(Uint8List.fromList([byte]));
      }
      events.add(sseDone);
      await sending;

      expect(viewModel.messages.last.text, 'Hey 👋');
    });

    test('a dropped connection keeps the text and Qiri sleeps', () async {
      final Future<void> sending = viewModel.send('Hi');
      events.add(sseEvent('Hel'));
      await pumpEventQueue();
      events.addError(const HttpException('connection closed'));
      await sending;

      expect(viewModel.status, ChatStatus.sleeping);
      expect(viewModel.messages.last.text, 'Hel');
      expect(viewModel.messages.last.isError, isTrue);
    });

    test('a broken event after some text confuses Qiri', () async {
      final Future<void> sending = viewModel.send('Hi');
      events.add(sseEvent('Hel'));
      events.add(Uint8List.fromList('data: {"error": "boom"}\n\n'.codeUnits));
      await sending;

      expect(viewModel.status, ChatStatus.online);
      expect(viewModel.pose, QiriPose.confused);
      expect(viewModel.messages, hasLength(3));
      expect(viewModel.messages[1].isError, isTrue);
    });

    test('leaving the chat stops the reply', () async {
      final Future<void> sending = viewModel.send('Hi');
      events.add(sseEvent('Hello'));
      await pumpEventQueue();

      viewModel.dispose();
      events.add(sseEvent(' there'));
      await sending;
      await pumpEventQueue();

      expect(events.hasListener, isFalse);
    });
  });

  group('ChatRepository', () {
    test('sends the system prompt and only the last 6 real messages', () async {
      adapter = FakeAdapter(replies('ok'));
      final ChatRepository repository = fakeRepository(adapter);
      final List<ChatMessage> history = [
        for (int i = 0; i < 8; i++)
          ChatMessage(
            id: '$i',
            role: i.isEven ? ChatRole.user : ChatRole.assistant,
            text: 'message $i',
            createdAt: DateTime(2026),
          ),
        ChatMessage(
          id: 'error',
          role: ChatRole.assistant,
          text: 'I got confused',
          createdAt: DateTime(2026),
          isError: true,
        ),
      ];

      final ChatResult result = await repository.ask(history).last;

      expect(result, isA<ChatSuccess>());
      final List<dynamic> sent =
          (adapter.requests.single.data as Map<String, dynamic>)['messages']
              as List<dynamic>;
      expect(sent, hasLength(7));
      expect((sent.first as Map)['role'], 'system');
      expect((sent[1] as Map)['content'], 'message 2');
      expect((sent.last as Map)['content'], 'message 7');
    });

    test('a malformed reply is a failure, not an exception', () async {
      adapter = FakeAdapter(
        (RequestOptions options) async => jsonBody({'choices': []}),
      );
      final ChatRepository repository = fakeRepository(adapter);

      final ChatResult result = await repository.ask([]).last;

      expect(result, isA<ChatFailure>());
      expect((result as ChatFailure).reason, ChatFailureReason.badResponse);
    });
  });
}
