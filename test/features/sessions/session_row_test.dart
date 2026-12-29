import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kimi_client/features/sessions/sessions_feature.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

SessionListItem _session({
  String id = 's1',
  String title = 'Fix login',
  String draftPreview = '',
  bool hasDraft = false,
  bool isOtherTyping = false,
  String? otherTypingUserName,
  bool pinned = false,
  bool isSideChat = false,
  int unreadCount = 0,
  String lastMessagePreview = '',
  int updatedAtMs = 0,
  String? lastTurnId = 'turn-1',
}) {
  return SessionListItem(
    id: id,
    workspaceId: 'ws1',
    title: title,
    updatedAtMs: updatedAtMs,
    hasDraft: hasDraft,
    draftPreview: draftPreview,
    isOtherTyping: isOtherTyping,
    otherTypingUserName: otherTypingUserName,
    pinned: pinned,
    isSideChat: isSideChat,
    unreadCount: unreadCount,
    lastMessagePreview: lastMessagePreview,
    lastTurnId: lastTurnId,
  );
}

void main() {
  group('SessionRow', () {
    testWidgets('标题为空回退为未命名会话，Options 按钮带稳定 Key', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SessionRow(
            session: _session(title: '   '),
            onTap: () {},
            onOptions: () {},
          ),
        ),
      );
      expect(find.text('未命名会话'), findsOneWidget);
      expect(find.byKey(const Key('session-options-s1')), findsOneWidget);
      expect(find.byKey(const Key('session-row-s1')), findsOneWidget);
    });

    testWidgets('草稿显示橙色 [草稿] 前缀且摘要截断为前 40 字', (tester) async {
      final longPreview = '一' * 55;
      await tester.pumpWidget(
        _wrap(
          SessionRow(
            session: _session(hasDraft: true, draftPreview: longPreview),
            onTap: () {},
          ),
        ),
      );
      expect(find.textContaining('[草稿]'), findsOneWidget);
      final richText = tester.widget<Text>(
        find.byKey(const Key('draft-line-s1')),
      );
      final span = richText.textSpan! as TextSpan;
      final prefix = (span.children!.first as TextSpan);
      expect(prefix.text, '[草稿] ');
      expect(prefix.style?.color, kSessionDraftOrange);
      final previewSpan = span.children![1] as TextSpan;
      expect(previewSpan.text, '${'一' * 40}…');
      expect(previewSpan.text!.length, 41);
    });

    testWidgets('草稿摘要不超过 40 字时原样展示', (tester) async {
      expect(truncateDraftPreview('短草稿'), '短草稿');
      expect(truncateDraftPreview('a' * 40), 'a' * 40);
      expect(truncateDraftPreview('a' * 41), '${'a' * 40}…');
    });

    testWidgets('他人正在输入显示铅笔图标与副行', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SessionRow(
            session: _session(isOtherTyping: true, otherTypingUserName: '李四'),
            onTap: () {},
          ),
        ),
      );
      expect(find.byKey(const Key('typing-line-s1')), findsOneWidget);
      expect(find.text('李四 正在起草…'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Icon && w.icon == KimiLucideIcons.pencil,
        ),
        findsOneWidget,
      );
    });

    testWidgets('置顶图钉与侧聊标签显示', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SessionRow(
            session: _session(pinned: true, isSideChat: true),
            onTap: () {},
          ),
        ),
      );
      expect(find.byKey(const Key('pinned-icon-s1')), findsOneWidget);
      expect(find.byKey(const Key('side-chat-tag-s1')), findsOneWidget);
      expect(find.text('侧聊'), findsOneWidget);
    });

    testWidgets('未读圆点显示，数量大于 1 时显示数字胶囊', (tester) async {
      await tester.pumpWidget(
        _wrap(SessionRow(session: _session(unreadCount: 1), onTap: () {})),
      );
      expect(find.byKey(const Key('unread-dot-s1')), findsOneWidget);
      expect(find.byKey(const Key('unread-count-s1')), findsNothing);

      await tester.pumpWidget(
        _wrap(SessionRow(session: _session(unreadCount: 5), onTap: () {})),
      );
      expect(find.byKey(const Key('unread-dot-s1')), findsOneWidget);
      expect(find.byKey(const Key('unread-count-s1')), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('副行优先显示 last_message_preview，否则显示格式化时间', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SessionRow(
            session: _session(lastMessagePreview: '最后一条消息摘要'),
            onTap: () {},
          ),
        ),
      );
      expect(find.text('最后一条消息摘要'), findsOneWidget);

      final now = DateTime(2026, 12, 29, 12, 0);
      final sameDay = DateTime(2026, 12, 29, 8, 5).millisecondsSinceEpoch;
      final otherDay = DateTime(2026, 11, 3, 8, 5).millisecondsSinceEpoch;
      expect(formatSessionTime(sameDay, now: now), '08:05');
      expect(formatSessionTime(otherDay, now: now), '11-03');
      expect(formatSessionTime(0, now: now), '');
    });

    testWidgets('点击行与 Options 按钮触发回调；左滑快捷删除存在', (tester) async {
      var taps = 0;
      var options = 0;
      var deleteTaps = 0;
      await tester.pumpWidget(
        _wrap(
          SessionRow(
            session: _session(),
            onTap: () => taps++,
            onOptions: () => options++,
            onDelete: () => deleteTaps++,
            onToggleArchive: () {},
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('session-row-s1')));
      expect(taps, 1);
      await tester.tap(find.byKey(const Key('session-options-s1')));
      expect(options, 1);
      expect(find.byKey(const Key('session-slidable-s1')), findsOneWidget);
      await tester.drag(
        find.byKey(const Key('session-row-s1')),
        const Offset(-260, 0),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('swipe-delete-s1')), findsOneWidget);
      expect(find.byKey(const Key('swipe-archive-s1')), findsOneWidget);
    });
  });
}
