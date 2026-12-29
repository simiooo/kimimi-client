import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/inbox/domain/inbox_models.dart';

InboxHostDescriptor _host(String id, {String? name}) {
  return InboxHostDescriptor(
    hostId: id,
    name: name ?? '主机-$id',
    baseUrl: 'http://$id.local',
  );
}

void main() {
  group('InboxItem 分类与去重', () {
    test('不同主机相同 sessionId 生成两条独立条目与去重键', () {
      final h1 = _host('h1', name: '家中电脑');
      final h2 = _host('h2', name: '公司工作站');
      final json = <String, dynamic>{
        'id': 'session_1',
        'title': '同一会话 ID',
        'pending_interaction': 'approval',
        'updated_at_ms': 2000,
      };
      final a = InboxItem.fromSessionJson(json, host: h1);
      final b = InboxItem.fromSessionJson(json, host: h2);

      expect(a.dedupeKey, 'h1:session_1');
      expect(b.dedupeKey, 'h2:session_1');
      expect(a.dedupeKey, isNot(b.dedupeKey));
      expect(a.hostName, '家中电脑');
      expect(b.hostName, '公司工作站');
      expect(a, isNot(b));
    });

    test('纯 idle 无待办会话不进收件箱', () {
      final idle = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's-idle',
        'title': '空闲',
        'activity': 'idle',
        'pending_interaction': 'none',
        'pending_approval_count': 0,
        'pending_question_count': 0,
        'busy': false,
      }, host: _host('h1'));
      expect(idle.isInboxCandidate, isFalse);
      expect(idle.priorityRank, 3);
      expect(idle.isPending, isFalse);
      expect(idle.isRunning, isFalse);
    });

    test('待审批 > 待回答 > 运行中排序，同级按更新时间倒序', () {
      final host = _host('h1');
      final approvalOld = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's-approval-old',
        'pending_interaction': 'approval',
        'updated_at_ms': 1000,
      }, host: host);
      final approvalNew = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's-approval-new',
        'pending_interaction': 'approval',
        'updated_at_ms': 3000,
      }, host: host);
      final question = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's-question',
        'pending_interaction': 'question',
        'updated_at_ms': 9999,
      }, host: host);
      final runningNew = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's-running-new',
        'activity': 'turn',
        'updated_at_ms': 5000,
      }, host: host);
      final runningOld = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's-running-old',
        'activity': 'background',
        'updated_at_ms': 2000,
      }, host: host);

      expect(approvalOld.priorityRank, 0);
      expect(question.priorityRank, 1);
      expect(runningNew.priorityRank, 2);

      final sorted = <InboxItem>[
        runningOld,
        question,
        approvalOld,
        runningNew,
        approvalNew,
      ]..sort(compareInboxItems);
      expect(sorted.map((item) => item.sessionId).toList(), <String>[
        's-approval-new',
        's-approval-old',
        's-question',
        's-running-new',
        's-running-old',
      ]);
    });

    test('解析上游/Gateway 会话字段与兜底', () {
      final host = _host('h1', name: '家中电脑');
      final item = InboxItem.fromSessionJson(<String, dynamic>{
        'session_id': 's1',
        'workspace_id': 'ws1',
        'workspace_name': '项目甲',
        'title': '修复登录',
        'pending_interaction': 'approval',
        'pending_approval_count': 3,
        'pending_question_count': 1,
        'activity': 'background',
        'running_subagent_count': 2,
        'unread_count': 1,
        'updated_at': '2026-12-30T10:00:00Z',
        'request': <String, dynamic>{'id': 'inter-9'},
      }, host: host);

      expect(item.hostId, 'h1');
      expect(item.hostName, '家中电脑');
      expect(item.sessionId, 's1');
      expect(item.workspaceId, 'ws1');
      expect(item.projectName, '项目甲');
      expect(item.title, '修复登录');
      expect(item.isPendingApproval, isTrue);
      expect(item.pendingApprovalCount, 3);
      expect(item.isPendingQuestion, isTrue);
      expect(item.pendingQuestionCount, 1);
      expect(item.busy, isTrue);
      expect(item.activity, 'background');
      expect(item.runningSubagentCount, 2);
      expect(item.unread, isTrue);
      expect(item.interactionId, 'inter-9');
      expect(
        item.updatedAtMs,
        DateTime.utc(2026, 12, 30, 10).millisecondsSinceEpoch,
      );
      expect(item.pendingKind, 'approval+question');
      expect(item.notificationKey, 'h1:s1:inter-9');
    });

    test('无 workspace_name 时 projectName 回退 title，空标题显示未命名会话', () {
      final host = _host('h1');
      final fallback = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's1',
        'title': '兜底标题',
        'busy': true,
      }, host: host);
      expect(fallback.projectName, '兜底标题');
      expect(fallback.displayTitle, '兜底标题');

      final empty = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's2',
        'activity': 'turn',
      }, host: host);
      expect(empty.displayTitle, '未命名会话');
      expect(empty.pendingKind, isEmpty);
    });

    test('pending_interaction 单独标记时计数至少为 1', () {
      final item = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's1',
        'pending_interaction': 'question',
        'interaction_id': 'q-1',
      }, host: _host('h1'));
      expect(item.isPendingQuestion, isTrue);
      expect(item.pendingQuestionCount, 1);
      expect(item.totalPendingCount, 1);
      expect(item.isInboxCandidate, isTrue);
      expect(item.notificationKey, 'h1:s1:q-1');
    });

    test('runningSubagentCount > 0 视为运行中', () {
      final item = InboxItem.fromSessionJson(<String, dynamic>{
        'id': 's1',
        'running_subagent_count': 2,
      }, host: _host('h1'));
      expect(item.isRunning, isTrue);
      expect(item.isInboxCandidate, isTrue);
      expect(item.priorityRank, 2);
    });
  });

  group('formatInboxRelativeTime', () {
    final now = DateTime.utc(2026, 12, 30, 12);

    int msAgo(Duration duration) =>
        now.subtract(duration).millisecondsSinceEpoch;

    test('格式化相对时间', () {
      expect(formatInboxRelativeTime(0, now: now), '');
      expect(
        formatInboxRelativeTime(msAgo(const Duration(seconds: 20)), now: now),
        '刚刚',
      );
      expect(
        formatInboxRelativeTime(msAgo(const Duration(minutes: 3)), now: now),
        '3 分钟前',
      );
      expect(
        formatInboxRelativeTime(msAgo(const Duration(hours: 2)), now: now),
        '2 小时前',
      );
      expect(
        formatInboxRelativeTime(msAgo(const Duration(days: 2)), now: now),
        '2 天前',
      );
      final old = DateTime.utc(2026, 11, 5).millisecondsSinceEpoch;
      expect(formatInboxRelativeTime(old, now: now), '11月5日');
    });
  });
}
