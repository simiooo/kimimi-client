import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/domain/queue_model.dart';
import 'package:kimi_client/features/queue/application/queue_panel_controller.dart';
import 'package:kimi_client/features/queue/domain/queue_draft_restore.dart';

import 'fakes.dart';

void main() {
  group('mergeWithdrawnTextsIntoDraft', () {
    test('空草稿直接填入撤回文本，多条以换行拼接并忽略空文本', () {
      expect(
        mergeWithdrawnTextsIntoDraft('', <String>['  第一条  ', '', '第二条']),
        '第一条\n第二条',
      );
    });

    test('已有草稿不被覆盖，去除末尾多余空白后换行追加', () {
      expect(
        mergeWithdrawnTextsIntoDraft('正在输入的话  \n\n', <String>['撤回的内容']),
        '正在输入的话\n撤回的内容',
      );
      expect(mergeWithdrawnTextsIntoDraft('原样保留', <String>['  ']), '原样保留');
    });
  });

  group('QueuePanelController 撤回回填回调', () {
    test('单条撤回仅在服务端确认撤回成功时回调原文本', () async {
      final port = FakeSessionCommandPort();
      final withdrawnBatches = <List<String>>[];
      final controller = QueuePanelController(
        initialSnapshot: const QueueSnapshot(
          queued: <QueuedPromptItem>[
            QueuedPromptItem(promptId: 'p1', textPreview: '撤回单条全文'),
          ],
        ),
        commandPort: port,
        sessionId: 's1',
        onPromptsWithdrawn: withdrawnBatches.add,
      );
      addTearDown(controller.dispose);

      await controller.abortPrompt('p1');
      expect(port.abortedIds, <String>['p1']);
      expect(withdrawnBatches, <List<String>>[
        <String>['撤回单条全文'],
      ]);

      final port2 = FakeSessionCommandPort()..onAbort = (_) async => false;
      final batches2 = <List<String>>[];
      final controller2 = QueuePanelController(
        initialSnapshot: const QueueSnapshot(
          queued: <QueuedPromptItem>[
            QueuedPromptItem(promptId: 'p2', textPreview: '已开始执行的内容'),
          ],
        ),
        commandPort: port2,
        sessionId: 's1',
        onPromptsWithdrawn: batches2.add,
      );
      addTearDown(controller2.dispose);
      await controller2.abortPrompt('p2');
      expect(batches2, isEmpty, reason: 'ok=false 表示已开始或已结束，不回填防重复');

      final port3 = FakeSessionCommandPort()
        ..onAbort = (_) async => throw Exception('offline');
      final batches3 = <List<String>>[];
      final controller3 = QueuePanelController(
        initialSnapshot: const QueueSnapshot(
          queued: <QueuedPromptItem>[
            QueuedPromptItem(promptId: 'p3', textPreview: '网络失败项'),
          ],
        ),
        commandPort: port3,
        sessionId: 's1',
        onPromptsWithdrawn: batches3.add,
      );
      addTearDown(controller3.dispose);
      await controller3.abortPrompt('p3');
      expect(batches3, isEmpty, reason: '撤回失败不回填');
    });

    test('撤回全部只回填成功撤回的消息并保持原队列顺序', () async {
      final port = FakeSessionCommandPort()
        ..onAbort = (id) async {
          if (id == 'p2') throw Exception('offline');
          if (id == 'p3') return false;
          return true;
        };
      final withdrawnBatches = <List<String>>[];
      final controller = QueuePanelController(
        initialSnapshot: const QueueSnapshot(
          queued: <QueuedPromptItem>[
            QueuedPromptItem(promptId: 'p1', textPreview: '第一条'),
            QueuedPromptItem(promptId: 'p2', textPreview: '失败一条'),
            QueuedPromptItem(promptId: 'p3', textPreview: '已开跑一条'),
            QueuedPromptItem(promptId: 'p4', textPreview: '第四条'),
          ],
        ),
        commandPort: port,
        sessionId: 's1',
        onPromptsWithdrawn: withdrawnBatches.add,
      );
      addTearDown(controller.dispose);

      await controller.abortAll();
      expect(withdrawnBatches, <List<String>>[
        <String>['第一条', '第四条'],
      ]);
      expect(
        mergeWithdrawnTextsIntoDraft('草稿', withdrawnBatches.first),
        '草稿\n第一条\n第四条',
      );
    });
  });
}
