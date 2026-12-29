import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/sessions/sessions_feature.dart';

void main() {
  group('SessionListItem 解析', () {
    test('解析上游 session 摘要字段与活动状态', () {
      final item = SessionListItem.fromJson({
        'id': 's1',
        'workspace_id': 'ws1',
        'title': 'Fix bug',
        'updated_at': '2026-12-29T10:00:00Z',
        'activity': 'turn',
        'pending_interaction': 'approval',
        'pending_approval_count': 2,
        'unread': true,
        'unread_count': 3,
        'last_turn_outcome': 'failed',
        'last_prompt': 'hello preview',
        'metadata': {'pinned': true, 'last_turn_id': 'turn-9'},
      });
      expect(item.id, 's1');
      expect(item.workspaceId, 'ws1');
      expect(item.title, 'Fix bug');
      expect(
        item.updatedAtMs,
        DateTime.parse('2026-12-29T10:00:00Z').millisecondsSinceEpoch,
      );
      expect(item.isBusy, isTrue);
      expect(item.isRunning, isTrue);
      expect(item.hasPendingApproval, isTrue);
      expect(item.pendingApprovalCount, 2);
      expect(item.unreadCount, 3);
      expect(item.hasError, isTrue);
      expect(item.pinned, isTrue);
      expect(item.lastTurnId, 'turn-9');
      expect(item.lastMessagePreview, 'hello preview');
    });

    test('pending_interaction=approval 无计数时默认 1；question 识别', () {
      final approval = SessionListItem.fromJson({
        'id': 's1',
        'pending_interaction': 'approval',
      });
      expect(approval.hasPendingApproval, isTrue);
      expect(approval.pendingApprovalCount, 1);
      expect(approval.hasPendingQuestion, isFalse);

      final question = SessionListItem.fromJson({
        'id': 's2',
        'pending_interaction': 'question',
        'pending_question_count': 4,
      });
      expect(question.hasPendingApproval, isFalse);
      expect(question.hasPendingQuestion, isTrue);
      expect(question.pendingQuestionCount, 4);
    });

    test('活动 background 不算主 turn 运行中；busy 字段强制运行中', () {
      final bg = SessionListItem.fromJson({
        'id': 's1',
        'activity': 'background',
      });
      expect(bg.isRunning, isFalse);
      final busy = SessionListItem.fromJson({
        'id': 's2',
        'activity': 'idle',
        'busy': true,
      });
      expect(busy.isRunning, isTrue);
    });

    test('草稿/他人输入/侧聊/归档兼容解析', () {
      final item = SessionListItem.fromJson({
        'id': 's1',
        'title': '',
        'draft_preview': '写了一半',
        'is_other_typing': true,
        'other_typing_user_name': '李四',
        'archived': true,
        'side_chat_count': 1,
        'metadata': {
          'labels': {'btw': 'true'},
        },
      });
      expect(item.displayTitle, '未命名会话');
      expect(item.hasDraft, isTrue);
      expect(item.draftPreview, '写了一半');
      expect(item.isOtherTyping, isTrue);
      expect(item.otherTypingUserName, '李四');
      expect(item.isArchived, isTrue);
      expect(item.isSideChat, isTrue);
    });

    test('copyWith 可清空未读并保留其他字段', () {
      const item = SessionListItem(
        id: 's1',
        workspaceId: 'ws1',
        title: 'T',
        unreadCount: 2,
        pinned: true,
      );
      final read = item.copyWith(unreadCount: 0);
      expect(read.unreadCount, 0);
      expect(read.pinned, isTrue);
      expect(read.title, 'T');
    });

    test('generateDraftUlid 与命令幂等键为非空 ULID 且不重复', () {
      final a = generateDraftUlid();
      final b = generateDraftUlid();
      expect(a, isNotEmpty);
      expect(a.length, 26);
      expect(b, isNot(a));
      final key = generateCommandIdempotencyKey();
      expect(key.length, 26);
    });
  });
}
