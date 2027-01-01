import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/detail/chat_command_actions.dart';
import 'package:kimi_client/features/chat/ui/detail/chat_history_assembler.dart';
import 'package:kimi_client/features/chat/ui/detail/chat_notice_presenter.dart';
import 'package:kimi_protocol/kimi_protocol.dart';

class _FakeCompactPort implements SessionCommandPort {
  final List<(String?, String?)> calls = <(String?, String?)>[];
  int failuresRemaining = 0;

  @override
  Future<CompactAck> compact({
    required String sessionId,
    String? instruction,
    String? promptId,
    String? idempotencyKey,
  }) async {
    calls.add((promptId, idempotencyKey));
    if (failuresRemaining > 0) {
      failuresRemaining--;
      throw Exception('compact failed');
    }
    return CompactAck(acceptedAs: 'compact', promptId: promptId ?? 'p');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

ConversationState _state({
  int turnCount = 1,
  bool historyError = false,
  bool hasMoreHistory = false,
  bool isLoadingOlder = false,
  Map<String, Map<String, dynamic>> interactions =
      const <String, Map<String, dynamic>>{},
}) {
  return ConversationState(
    hasMoreHistory: hasMoreHistory,
    isLoadingOlder: isLoadingOlder,
    historyError: historyError ? '加载失败' : null,
    interactions: interactions,
    turns: <ChatTurn>[
      for (var i = 0; i < turnCount; i++)
        ChatTurn(
          turnId: 't$i',
          ordinal: i,
          status: 'ended',
          outcome: 'completed',
          items: <ChatItem>[
            UserMessageItem(itemId: 'u$i', status: 'ended', text: '用户消息 $i'),
            AssistantMessageItem(itemId: 'a$i', status: 'ended', text: '回复 $i'),
          ],
        ),
    ],
  );
}

void main() {
  group('assembleChatHistory', () {
    test('按轮次末尾插入文件变动卡并过滤 QueueInlineEntry', () {
      final state = _state(turnCount: 2);
      final entries = <UiTimelineEntry>[
        ...projectTimeline(state),
        const QueueInlineEntry(
          key: 'queue:q1',
          promptId: 'q1',
          textPreview: '排队',
          queuePosition: 0,
          canSteer: false,
          canWithdraw: true,
        ),
      ];
      final assembly = assembleChatHistory(
        state: state,
        entries: entries,
        hostId: 'h1',
        isHistoryLoading: false,
        historyLoadError: null,
        canLoadOlderHistory: false,
      );
      final keys = assembly.items.map((item) => item.key).toList();
      expect(keys, <String>[
        'entry:user:u0',
        'entry:assistant:a0',
        'file-changes-t0',
        'entry:user:u1',
        'entry:assistant:a1',
        'file-changes-t1',
      ]);
      expect(assembly.showSkeleton, isFalse);
      expect(assembly.showHistoryError, isFalse);
    });

    test('hostId 为空不插入文件变动卡', () {
      final state = _state();
      final assembly = assembleChatHistory(
        state: state,
        entries: projectTimeline(state),
        hostId: '  ',
        isHistoryLoading: false,
        historyLoadError: null,
        canLoadOlderHistory: false,
      );
      expect(
        assembly.items.whereType<ChatHistoryFileChangesItemSpec>(),
        isEmpty,
      );
    });

    test('历史错误、加载更早历史与待处理交互行顺序稳定', () {
      final state = _state(
        historyError: true,
        isLoadingOlder: true,
        interactions: <String, Map<String, dynamic>>{
          'int-1': <String, dynamic>{'status': 'pending', 'kind': 'approval'},
          'int-2': <String, dynamic>{'status': 'ended', 'kind': 'approval'},
        },
      );
      final assembly = assembleChatHistory(
        state: state,
        entries: projectTimeline(state),
        hostId: '',
        isHistoryLoading: false,
        historyLoadError: null,
        canLoadOlderHistory: false,
      );
      final keys = assembly.items.map((item) => item.key).toList();
      expect(keys.take(2), <String>['history-error', 'loading-older']);
      expect(keys.last, 'interaction:int-1');
      expect(keys, isNot(contains('interaction:int-2')));
    });

    test('三态互斥：骨架 / 加载失败 / 空态', () {
      final emptyState = _state(turnCount: 0);
      final skeleton = assembleChatHistory(
        state: emptyState,
        entries: projectTimeline(emptyState),
        hostId: '',
        isHistoryLoading: true,
        historyLoadError: null,
        canLoadOlderHistory: false,
      );
      expect(skeleton.showSkeleton, isTrue);
      expect(skeleton.showHistoryError, isFalse);
      expect(skeleton.items, isEmpty);

      final error = assembleChatHistory(
        state: emptyState,
        entries: projectTimeline(emptyState),
        hostId: '',
        isHistoryLoading: false,
        historyLoadError: '加载超时',
        canLoadOlderHistory: false,
      );
      expect(error.showSkeleton, isFalse);
      expect(error.showHistoryError, isTrue);
      expect(error.items, isEmpty);

      final empty = assembleChatHistory(
        state: emptyState,
        entries: projectTimeline(emptyState),
        hostId: '',
        isHistoryLoading: false,
        historyLoadError: null,
        canLoadOlderHistory: false,
      );
      expect(empty.items.single, isA<ChatHistoryEmptyItemSpec>());
      expect(empty.items.single.key, 'empty');
    });

    test('有待加载历史且提供回调时插入手动加载入口', () {
      final state = _state(hasMoreHistory: true);
      final assembly = assembleChatHistory(
        state: state,
        entries: projectTimeline(state),
        hostId: '',
        isHistoryLoading: false,
        historyLoadError: null,
        canLoadOlderHistory: true,
      );
      expect(assembly.items.first.key, 'load-older-action');
      final withoutCallback = assembleChatHistory(
        state: state,
        entries: projectTimeline(state),
        hostId: '',
        isHistoryLoading: false,
        historyLoadError: null,
        canLoadOlderHistory: false,
      );
      expect(
        withoutCallback.items.whereType<ChatHistoryLoadOlderActionItemSpec>(),
        isEmpty,
      );
    });
  });

  group('ChatNoticePresenter', () {
    test('同一签名只调度并展示一次，pending 期间不重复调度', () {
      final presenter = ChatNoticePresenter();
      final notice = <String, dynamic>{'notice_id': 'n1', 'title': '提示'};
      final signature = presenter.beginSchedule(notice);
      expect(signature, isNotNull);
      expect(presenter.beginSchedule(notice), isNull);
      expect(presenter.markPresented(signature!), isTrue);
      expect(presenter.beginSchedule(notice), isNull);
      expect(presenter.markPresented(signature), isFalse);
    });

    test('页面卸载时 cancelPending 允许下次重新调度', () {
      final presenter = ChatNoticePresenter();
      final notice = <String, dynamic>{'notice_id': 'n2', 'title': '提示'};
      final signature = presenter.beginSchedule(notice)!;
      presenter.cancelPending(signature);
      expect(presenter.beginSchedule(notice), signature);
    });

    test('签名缓存超过上限时丢弃最旧一半，保留最近展示记录', () {
      final presenter = ChatNoticePresenter();
      for (var i = 0; i < 600; i++) {
        final notice = <String, dynamic>{'notice_id': 'n$i'};
        final signature = presenter.beginSchedule(notice);
        expect(signature, isNotNull, reason: '第 $i 条应可调度');
        expect(presenter.markPresented(signature!), isTrue);
      }
      final oldest = <String, dynamic>{'notice_id': 'n0'};
      expect(
        presenter.beginSchedule(oldest),
        isNotNull,
        reason: '最旧记录已被淘汰，可重新调度',
      );
      expect(
        presenter.beginSchedule(<String, dynamic>{'notice_id': 'n599'}),
        isNull,
        reason: '最新记录仍保留，不重复弹',
      );
    });
  });

  group('ChatCompactIdempotency', () {
    test('失败重试复用同一对 promptId/idempotencyKey，成功后重新生成', () async {
      final port = _FakeCompactPort()..failuresRemaining = 1;
      final action = ChatCompactIdempotency();
      await expectLater(
        action.compact(commandPort: port, sessionId: 's1', instruction: '保留步骤'),
        throwsException,
      );
      await action.compact(
        commandPort: port,
        sessionId: 's1',
        instruction: '保留步骤',
      );
      expect(port.calls, hasLength(2));
      expect(port.calls[0].$1, isNotNull);
      expect(port.calls[0].$2, isNotNull);
      expect(port.calls[1].$1, port.calls[0].$1);
      expect(port.calls[1].$2, port.calls[0].$2);

      await action.compact(
        commandPort: port,
        sessionId: 's1',
        instruction: null,
      );
      expect(port.calls, hasLength(3));
      expect(port.calls[2].$1, isNot(port.calls[0].$1));
      expect(port.calls[2].$2, isNot(port.calls[0].$2));
    });
  });
}
