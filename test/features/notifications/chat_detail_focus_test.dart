import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:kimi_client/features/notifications/application/focused_session_provider.dart';
import 'package:kimi_client/features/notifications/notifications_feature.dart';
import 'package:material_ui/material_ui.dart';

class _FixedNotificationsController extends NotificationsController {
  _FixedNotificationsController(this._initial);

  final NotificationsState _initial;

  @override
  NotificationsState build() => _initial;
}

AppNotificationItem _item(
  String id, {
  String hostId = 'h1',
  String sessionId = 's1',
  String kind = AppNotificationKinds.approval,
  int updatedAtMs = 1000,
}) {
  return AppNotificationItem(
    id: id,
    hostId: hostId,
    sessionId: sessionId,
    workspaceId: 'ws1',
    title: '会话标题',
    body: '有个操作在等你确认',
    kind: kind,
    updatedAtMs: updatedAtMs,
  );
}

Future<void> _pumpFrames(
  WidgetTester tester, {
  int frames = 6,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Future<void> _pumpChat(
  WidgetTester tester,
  ProviderContainer container,
  Widget home,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: KimiTheme.light(), home: home),
    ),
  );
  await _pumpFrames(tester);
}

void main() {
  testWidgets('会话详情前台可见时设置焦点并同步清除该会话未读', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        notificationsControllerProvider.overrideWith(
          () => _FixedNotificationsController(
            NotificationsState(
              items: <AppNotificationItem>[
                _item('h1:s1:approval:1000'),
                _item('h1:s2:approval:900', sessionId: 's2'),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await _pumpChat(
      tester,
      container,
      const ChatDetailPage(sessionId: 's1', hostId: 'h1', title: '会话'),
    );

    final viewing = container.read(focusedSessionProvider);
    expect(viewing.isViewing('h1', 's1'), isTrue);
    expect(viewing.isViewing('h1', 's2'), isFalse);

    final state = container.read(notificationsControllerProvider);
    expect(
      state.items.firstWhere((item) => item.sessionId == 's1').isRead,
      isTrue,
    );
    expect(
      state.items.firstWhere((item) => item.sessionId == 's2').isRead,
      isFalse,
    );
    expect(container.read(notificationsUnreadCountProvider), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('被覆盖路由遮住时清除焦点，pop 回到会话后恢复', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await _pumpChat(
      tester,
      container,
      const ChatDetailPage(sessionId: 's1', hostId: 'h1', title: '会话'),
    );
    expect(
      container.read(focusedSessionProvider).isViewing('h1', 's1'),
      isTrue,
    );

    final navigator = Navigator.of(tester.element(find.byType(ChatDetailPage)));
    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Center(child: Text('覆盖页面'))),
      ),
    );
    await _pumpFrames(tester, frames: 25);
    expect(find.text('覆盖页面'), findsOneWidget);
    expect(
      container.read(focusedSessionProvider).isViewing('h1', 's1'),
      isFalse,
    );

    Navigator.of(tester.element(find.text('覆盖页面'))).pop();
    await _pumpFrames(tester, frames: 25);
    expect(find.text('覆盖页面'), findsNothing);
    expect(
      container.read(focusedSessionProvider).isViewing('h1', 's1'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换会话时焦点切到新会话，旧页面 dispose 不误清新焦点', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await _pumpChat(
      tester,
      container,
      const ChatDetailPage(
        key: ValueKey('chat-s1'),
        sessionId: 's1',
        hostId: 'h1',
        title: '会话一',
      ),
    );
    expect(
      container.read(focusedSessionProvider).isViewing('h1', 's1'),
      isTrue,
    );

    await _pumpChat(
      tester,
      container,
      const ChatDetailPage(
        key: ValueKey('chat-s2'),
        sessionId: 's2',
        hostId: 'h1',
        title: '会话二',
      ),
    );
    final viewing = container.read(focusedSessionProvider);
    expect(viewing.isViewing('h1', 's2'), isTrue);
    expect(viewing.isViewing('h1', 's1'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('App 退到后台清除焦点，回到前台恢复', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() {
      final current = tester.binding.lifecycleState;
      if (current == AppLifecycleState.paused) {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      } else if (current == AppLifecycleState.hidden) {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      } else if (current == AppLifecycleState.inactive) {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      }
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await _pumpChat(
      tester,
      container,
      const ChatDetailPage(sessionId: 's1', hostId: 'h1', title: '会话'),
    );
    expect(
      container.read(focusedSessionProvider).isViewing('h1', 's1'),
      isTrue,
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await _pumpFrames(tester);
    expect(
      container.read(focusedSessionProvider).isViewing('h1', 's1'),
      isFalse,
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _pumpFrames(tester);
    expect(
      container.read(focusedSessionProvider).isViewing('h1', 's1'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('草稿未建会话（new）不设置焦点', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await _pumpChat(
      tester,
      container,
      const ChatDetailPage(
        sessionId: 'new',
        hostId: 'h1',
        title: '新会话',
        isDraftNew: true,
      ),
    );
    final viewing = container.read(focusedSessionProvider);
    expect(viewing.sessionId, isNull);
    expect(viewing.isViewing('h1', 'new'), isFalse);
    expect(tester.takeException(), isNull);
  });
}
