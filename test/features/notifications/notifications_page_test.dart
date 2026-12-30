import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:material_ui/material_ui.dart';

class _FakeNotificationsDataSource implements NotificationsDataSource {
  List<AppNotificationItem> items = <AppNotificationItem>[];
  Object? error;
  int fetchCalls = 0;

  @override
  Future<List<AppNotificationItem>> fetchItems() async {
    fetchCalls++;
    if (error != null) throw error!;
    return List<AppNotificationItem>.of(items);
  }
}

AppNotificationItem _item(
  String id, {
  String kind = AppNotificationKinds.approval,
  String title = '会话标题',
  String body = '有个操作在等你确认，点进来处理吧',
  int updatedAtMs = 1700000000000,
}) {
  return AppNotificationItem(
    id: id,
    hostId: 'h1',
    sessionId: 's_$id',
    workspaceId: 'ws1',
    title: title,
    body: body,
    kind: kind,
    updatedAtMs: updatedAtMs,
  );
}

Widget _wrap(
  _FakeNotificationsDataSource dataSource, {
  void Function(AppNotificationItem item)? onOpenNotification,
}) {
  return ProviderScope(
    overrides: [notificationsDataSourceProvider.overrideWithValue(dataSource)],
    child: MaterialApp(
      theme: KimiTheme.light(),
      home: NotificationsPage(onOpenNotification: onOpenNotification),
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  group('NotificationsPage', () {
    testWidgets('渲染无 AppBar，标题/摘要左对齐且行内无时间戳等技术信息', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dataSource = _FakeNotificationsDataSource()
        ..items = [
          _item(
            'a1',
            kind: AppNotificationKinds.approval,
            title: '检查发布改动',
            body: '有个操作在等你确认，点进来处理吧',
          ),
          _item(
            'q1',
            kind: AppNotificationKinds.question,
            title: '确认目录选择',
            body: '有个问题等你回复',
            updatedAtMs: 1700000000000 - 1000,
          ),
        ];
      await tester.pumpWidget(_wrap(dataSource));
      await _pumpFrames(tester);

      expect(find.byType(AppBar), findsNothing);
      expect(
        find.byKey(const ValueKey('notifications-heading')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('notifications-list')), findsOneWidget);

      final heading = tester.widget<Text>(
        find.byKey(const ValueKey('notifications-heading')),
      );
      expect(heading.data, '通知');
      expect(heading.textAlign, TextAlign.left);

      final titleFinder = find.text('检查发布改动');
      expect(titleFinder, findsOneWidget);
      final title = tester.widget<Text>(titleFinder);
      expect(title.maxLines, 2);
      expect(title.overflow, TextOverflow.ellipsis);
      expect(title.textAlign, TextAlign.left);

      final bodyFinder = find.text('有个操作在等你确认，点进来处理吧');
      expect(bodyFinder, findsOneWidget);
      final body = tester.widget<Text>(bodyFinder);
      expect(body.maxLines, 3);
      expect(body.overflow, TextOverflow.ellipsis);
      expect(body.textAlign, TextAlign.left);

      final visibleTexts = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data ?? '')
          .toList();
      for (final text in visibleTexts) {
        expect(text.contains('http://'), isFalse);
        expect(text.contains('https://'), isFalse);
        expect(text.contains('1700000000000'), isFalse);
        expect(RegExp(r'\d{1,2}:\d{2}').hasMatch(text), isFalse);
      }
      // 行内只有标题和摘要两段文字，不含右侧时间戳或设备名标签。
      final rowFinder = find.byKey(const ValueKey('notification-item-a1'));
      expect(
        find.descendant(of: rowFinder, matching: find.byType(Text)),
        findsNWidgets(2),
      );
    });

    testWidgets('点击通知行触发回调，并在当帧立即减少未读计数', (tester) async {
      final dataSource = _FakeNotificationsDataSource()
        ..items = [
          _item('a1', kind: AppNotificationKinds.approval),
          _item(
            'q1',
            kind: AppNotificationKinds.question,
            title: '确认目录选择',
            body: '有个问题等你回复',
            updatedAtMs: 1700000000000 - 1000,
          ),
        ];
      AppNotificationItem? opened;
      await tester.pumpWidget(
        _wrap(dataSource, onOpenNotification: (item) => opened = item),
      );
      await _pumpFrames(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(NotificationsPage)),
      );
      expect(container.read(notificationsUnreadCountProvider), 2);

      await tester.tap(find.byKey(const ValueKey('notification-item-a1')));
      await tester.pump();

      expect(opened?.id, 'a1');
      expect(container.read(notificationsUnreadCountProvider), 1);
    });

    testWidgets('点击全部已读按钮后未读归零', (tester) async {
      final dataSource = _FakeNotificationsDataSource()
        ..items = [
          _item('a1', kind: AppNotificationKinds.approval),
          _item(
            'q1',
            kind: AppNotificationKinds.question,
            title: '确认目录选择',
            body: '有个问题等你回复',
            updatedAtMs: 1700000000000 - 1000,
          ),
        ];
      await tester.pumpWidget(_wrap(dataSource));
      await _pumpFrames(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(NotificationsPage)),
      );
      expect(container.read(notificationsUnreadCountProvider), 2);
      expect(
        find.byKey(const ValueKey('notifications-mark-all-read')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('notifications-mark-all-read')),
      );
      await tester.pump();
      expect(container.read(notificationsUnreadCountProvider), 0);
    });

    testWidgets('空态展示 notifications-empty', (tester) async {
      final dataSource = _FakeNotificationsDataSource();
      await tester.pumpWidget(_wrap(dataSource));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('notifications-empty')), findsOneWidget);
      expect(find.text('现在很清静'), findsOneWidget);
      expect(find.text('需要你处理的事会出现在这里'), findsOneWidget);
    });

    testWidgets('首次失败展示重试按钮，重试成功后渲染列表', (tester) async {
      final dataSource = _FakeNotificationsDataSource()
        ..error = Exception('network down');
      await tester.pumpWidget(_wrap(dataSource));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('notifications-retry')), findsOneWidget);
      expect(find.text('暂时没能加载通知'), findsOneWidget);

      dataSource.error = null;
      dataSource.items = [_item('a1', title: '重试后的通知')];
      await tester.tap(find.byKey(const ValueKey('notifications-retry')));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('notifications-retry')), findsNothing);
      expect(find.text('重试后的通知'), findsOneWidget);
    });

    testWidgets('已有列表刷新失败保留旧列表并显示顶部细提示条', (tester) async {
      final dataSource = _FakeNotificationsDataSource()
        ..items = [_item('a1', title: '保留的通知')];
      await tester.pumpWidget(_wrap(dataSource));
      await _pumpFrames(tester);
      expect(find.text('保留的通知'), findsOneWidget);

      dataSource.error = Exception('network down');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(NotificationsPage)),
      );
      await container.read(notificationsControllerProvider.notifier).refresh();
      await _pumpFrames(tester);

      expect(find.text('保留的通知'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notifications-stale-banner')),
        findsOneWidget,
      );
    });

    testWidgets('error 种类显示红色错误图标且长文案不溢出，未知种类不崩', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dataSource = _FakeNotificationsDataSource()
        ..items = [
          _item(
            'e1',
            kind: AppNotificationKinds.error,
            title: '一个非常非常非常长的出错会话标题' * 4,
            body: '任务出错中断了，点进来查看原因 ' * 6,
          ),
          _item(
            'u1',
            kind: 'unknown-kind',
            title: '未知类型',
            updatedAtMs: 1700000000000 - 1000,
          ),
        ];
      await tester.pumpWidget(_wrap(dataSource));
      await _pumpFrames(tester);

      final icon = tester.widget<Icon>(
        find.byIcon(Icons.error_outline_rounded),
      );
      expect(icon.color, KimiTheme.light().extension<KimiTokens>()!.danger);
      expect(find.text('未知类型'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
