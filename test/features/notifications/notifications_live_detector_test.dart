import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';

Map<String, dynamic> _summary({
  String sessionId = 's1',
  String title = '检查发布改动',
  String workspaceId = 'ws1',
  String activity = 'turn',
  bool busy = false,
  String pending = 'none',
  int approvalCount = 0,
  int questionCount = 0,
  String? outcome,
  int updatedAtMs = 1000,
}) {
  return <String, dynamic>{
    'session_id': sessionId,
    'title': title,
    'workspace_id': workspaceId,
    'activity': activity,
    'busy': busy,
    'pending_interaction': pending,
    'pending_approval_count': approvalCount,
    'pending_question_count': questionCount,
    'last_turn_outcome': ?outcome,
    'updated_at_ms': updatedAtMs,
  };
}

void main() {
  group('NotificationTransitionDetector', () {
    late List<AppNotificationItem> emitted;
    late NotificationTransitionDetector detector;

    setUp(() {
      emitted = <AppNotificationItem>[];
      detector = NotificationTransitionDetector(onNotification: emitted.add);
    });

    test('首次见到会话只建立基线不推送，重复同 summary 不重复推送', () {
      detector.handleSummary(
        'h1',
        _summary(pending: 'approval', approvalCount: 1),
      );
      expect(emitted, isEmpty);

      detector.handleSummary(
        'h1',
        _summary(pending: 'approval', approvalCount: 1),
      );
      expect(emitted, isEmpty);
    });

    test('新 approval 推 1 次，重复 summary 不再推', () {
      detector.handleSummary('h1', _summary());
      detector.handleSummary(
        'h1',
        _summary(pending: 'approval', approvalCount: 1, updatedAtMs: 2000),
      );
      expect(emitted, hasLength(1));
      final item = emitted.single;
      expect(item.kind, AppNotificationKinds.approval);
      expect(item.id, 'live-appr:h1:s1:1:2000');
      expect(item.hostId, 'h1');
      expect(item.sessionId, 's1');
      expect(item.workspaceId, 'ws1');
      expect(item.title, '检查发布改动');
      expect(item.updatedAtMs, 2000);
      expect(item.isRead, isFalse);
      expect(item.isUnread, isTrue);
      expect(item.body, '有个权限请求在等你确认');

      detector.handleSummary(
        'h1',
        _summary(pending: 'approval', approvalCount: 1, updatedAtMs: 2000),
      );
      expect(emitted, hasLength(1));
    });

    test('新 question 推送且文案正确', () {
      detector.handleSummary('h1', _summary());
      detector.handleSummary(
        'h1',
        _summary(pending: 'question', questionCount: 1, updatedAtMs: 3000),
      );
      expect(emitted, hasLength(1));
      final item = emitted.single;
      expect(item.kind, AppNotificationKinds.question);
      expect(item.id, startsWith('live-'));
      expect(item.body, 'AI 有个问题等你回复');
    });

    test('后台任务完成（background → idle）推送后台完成文案', () {
      detector.handleSummary('h1', _summary(activity: 'turn', busy: true));
      detector.handleSummary(
        'h1',
        _summary(activity: 'background', busy: true),
      );
      expect(emitted, isEmpty);

      detector.handleSummary(
        'h1',
        _summary(activity: 'idle', busy: false, updatedAtMs: 4000),
      );
      expect(emitted, hasLength(1));
      final item = emitted.single;
      expect(item.kind, AppNotificationKinds.completed);
      expect(item.id, 'live-done:h1:s1:4000');
      expect(item.body, contains('后台任务'));
    });

    test('completed 结局推送本轮完成文案', () {
      detector.handleSummary('h1', _summary(busy: true));
      detector.handleSummary(
        'h1',
        _summary(
          busy: false,
          activity: 'idle',
          outcome: 'completed',
          updatedAtMs: 5000,
        ),
      );
      expect(emitted, hasLength(1));
      expect(emitted.single.kind, AppNotificationKinds.completed);
      expect(emitted.single.body, '这一轮任务已完成，点击查看回复');
    });

    test('failed 与 interrupted 推送 error 种类且计入未读', () {
      detector.handleSummary('h1', _summary(busy: true));
      detector.handleSummary(
        'h1',
        _summary(
          busy: false,
          activity: 'idle',
          outcome: 'failed',
          updatedAtMs: 6000,
        ),
      );
      expect(emitted, hasLength(1));
      final failed = emitted.single;
      expect(failed.kind, AppNotificationKinds.error);
      expect(failed.id, 'live-err:h1:s1:6000');
      expect(failed.isUnread, isTrue);
      expect(failed.body, '任务出错中断了，点进来查看原因');

      detector.handleSummary(
        'h1',
        _summary(
          busy: false,
          activity: 'idle',
          outcome: 'interrupted',
          updatedAtMs: 7000,
        ),
      );
      expect(emitted, hasLength(2));
      final interrupted = emitted[1];
      expect(interrupted.kind, AppNotificationKinds.error);
      expect(interrupted.id, 'live-err:h1:s1:7000');
      expect(interrupted.isUnread, isTrue);
      expect(interrupted.body, '运行中断了，点击查看详情');
    });

    test('同一帧同时满足 approval 与 completed 只产 1 条且 approval 优先', () {
      detector.handleSummary('h1', _summary(busy: true, outcome: ''));
      detector.handleSummary(
        'h1',
        _summary(
          pending: 'approval',
          approvalCount: 2,
          busy: false,
          activity: 'idle',
          outcome: 'completed',
          updatedAtMs: 8000,
        ),
      );
      expect(emitted, hasLength(1));
      expect(emitted.single.kind, AppNotificationKinds.approval);
    });

    test('不同 hostId 的同名 sessionId 基线互不串扰', () {
      detector.handleSummary('h1', _summary(sessionId: 'same'));
      detector.handleSummary(
        'h2',
        _summary(sessionId: 'same', pending: 'approval', approvalCount: 1),
      );
      expect(emitted, isEmpty);

      detector.handleSummary(
        'h1',
        _summary(
          sessionId: 'same',
          pending: 'approval',
          approvalCount: 1,
          updatedAtMs: 9000,
        ),
      );
      expect(emitted, hasLength(1));
      expect(emitted.single.hostId, 'h1');
      expect(emitted.single.id, 'live-appr:h1:same:1:9000');
    });

    test('reset 清空基线，之后重新只建立基线', () {
      detector.handleSummary('h1', _summary());
      detector.handleSummary(
        'h1',
        _summary(pending: 'approval', approvalCount: 1, updatedAtMs: 1000),
      );
      expect(emitted, hasLength(1));

      detector.reset();
      detector.handleSummary(
        'h1',
        _summary(pending: 'question', questionCount: 1, updatedAtMs: 2000),
      );
      expect(emitted, hasLength(1));

      detector.handleSummary(
        'h1',
        _summary(pending: 'question', questionCount: 1, updatedAtMs: 2000),
      );
      expect(emitted, hasLength(1));
    });

    test('缺少标题与 updated_at_ms 时使用兜底默认值', () {
      detector.handleSummary('h1', <String, dynamic>{'session_id': 'sx'});
      detector.handleSummary('h1', <String, dynamic>{
        'session_id': 'sx',
        'pending_interaction': 'approval',
        'pending_approval_count': 1,
      });
      expect(emitted, hasLength(1));
      expect(emitted.single.title, '未命名会话');
      expect(emitted.single.updatedAtMs, greaterThan(0));
    });
  });
}
