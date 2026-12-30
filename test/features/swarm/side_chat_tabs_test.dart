import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/features/swarm/swarm_feature.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) =>
    MaterialApp(theme: KimiTheme.light(), home: child);

Future<void> _pumpSteps(WidgetTester tester, {int steps = 15}) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('main tab has no close button and selects via callback', (
    tester,
  ) async {
    final selected = <String>[];
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: SideChatTabs(
            sideChats: const <SideChatTabItem>[
              SideChatTabItem(agentId: 'btw-1', title: '侧聊 1', busy: true),
            ],
            activeAgentId: 'main',
            onSelectAgent: selected.add,
            onCloseAgent: (_) async => true,
          ),
        ),
      ),
    );
    await _pumpSteps(tester);

    expect(find.text('主对话'), findsOneWidget);
    expect(find.byKey(const Key('side-chat-close-main')), findsNothing);
    expect(find.byKey(const Key('side-chat-tab-main')), findsOneWidget);

    await tester.tap(find.text('主对话'));
    await _pumpSteps(tester);
    expect(selected, <String>['main']);
  });

  testWidgets('side tab shows busy dot and selection callback works', (
    tester,
  ) async {
    final selected = <String>[];
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: SideChatTabs(
            sideChats: const <SideChatTabItem>[
              SideChatTabItem(agentId: 'btw-1', title: '侧聊 1', busy: true),
              SideChatTabItem(agentId: 'btw-2', title: '侧聊 2', busy: false),
            ],
            activeAgentId: 'main',
            onSelectAgent: selected.add,
          ),
        ),
      ),
    );
    await _pumpSteps(tester);

    expect(find.byKey(const Key('side-chat-busy-btw-1')), findsOneWidget);
    expect(find.byKey(const Key('side-chat-busy-btw-2')), findsNothing);
    expect(find.byKey(const Key('side-chat-close-btw-1')), findsNothing);

    await tester.tap(find.text('侧聊 1'));
    await _pumpSteps(tester);
    expect(selected, <String>['btw-1']);
  });

  testWidgets('closing side chat requires confirmation before callback', (
    tester,
  ) async {
    final closed = <String>[];
    final selected = <String>[];
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: SideChatTabs(
            sideChats: const <SideChatTabItem>[
              SideChatTabItem(agentId: 'btw-1', title: '侧聊 1', busy: true),
            ],
            activeAgentId: 'btw-1',
            onSelectAgent: selected.add,
            onCloseAgent: (agentId) async {
              closed.add(agentId);
              return true;
            },
          ),
        ),
      ),
    );
    await _pumpSteps(tester);

    await tester.tap(find.byKey(const Key('side-chat-close-btw-1')));
    await _pumpSteps(tester);
    expect(find.text('关闭侧聊？'), findsOneWidget);
    expect(find.text('关闭侧聊将结束该侧聊会话（历史记录保留在会话记录中）'), findsOneWidget);
    expect(closed, isEmpty);

    await tester.tap(find.byKey(const Key('side-chat-close-cancel')));
    await _pumpSteps(tester);
    expect(closed, isEmpty);
    expect(find.text('关闭侧聊？'), findsNothing);

    await tester.tap(find.byKey(const Key('side-chat-close-btw-1')));
    await _pumpSteps(tester);
    await tester.tap(find.byKey(const Key('side-chat-close-confirm')));
    await _pumpSteps(tester);
    expect(closed, <String>['btw-1']);
    expect(selected, isEmpty);
  });

  testWidgets('new side chat button invokes callback', (tester) async {
    var newTaps = 0;
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: SideChatTabs(
            sideChats: const <SideChatTabItem>[],
            activeAgentId: 'main',
            onSelectAgent: (_) {},
            onNewSideChat: () => newTaps += 1,
          ),
        ),
      ),
    );
    await _pumpSteps(tester);
    expect(find.byKey(const Key('side-chat-new')), findsOneWidget);
    await tester.tap(find.byKey(const Key('side-chat-new')));
    await _pumpSteps(tester);
    expect(newTaps, 1);
  });

  testWidgets('SideChatBar alias renders without overflow on narrow width', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: SideChatBar(
            sideChats: <SideChatTabItem>[
              SideChatTabItem(
                agentId: 'btw-1',
                title: '一个非常非常长的侧聊标签标题测试',
                busy: true,
              ),
              SideChatTabItem(agentId: 'btw-2', title: '侧聊 2'),
              SideChatTabItem(agentId: 'btw-3', title: '侧聊 3', busy: true),
            ],
            activeAgentId: 'btw-1',
            onSelectAgent: _noop,
            onCloseAgent: _noopClose,
            onNewSideChat: _noopNew,
          ),
        ),
      ),
    );
    await _pumpSteps(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(SideChatBar), findsOneWidget);
  });
  testWidgets('Tab 宽度随内容收缩且限最大宽度，关闭按钮在右侧，条带背景跟随主题画布色', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrap(
        SideChatTabs(
          sideChats: const <SideChatTabItem>[
            SideChatTabItem(agentId: 'short', title: '短'),
            SideChatTabItem(
              agentId: 'long',
              title: '这是一个非常长的侧聊标签标题用于测试省略号截断效果',
            ),
          ],
          activeAgentId: 'short',
          onSelectAgent: _noop,
          onCloseAgent: _noopClose,
        ),
      ),
    );
    await _pumpSteps(tester);

    final barBox = find
        .ancestor(
          of: find.byKey(const Key('side-chat-tabs')),
          matching: find.byType(ColoredBox),
        )
        .first;
    expect(barBox, findsOneWidget);
    final barColor = tester.widget<ColoredBox>(barBox).color;
    expect(barColor, const Color(0xFFFFFFFF));

    final shortTab = find.byKey(const Key('side-chat-tab-short'));
    final longTab = find.byKey(const Key('side-chat-tab-long'));
    final shortRect = tester.getRect(shortTab);
    final longRect = tester.getRect(longTab);

    expect(shortRect.width, lessThan(90), reason: '短标题 Tab 应随内容宽度收缩，不固定撑满');
    expect(longRect.width, lessThanOrEqualTo(168.5));
    expect(longRect.width, greaterThan(shortRect.width));

    final shortCloseRect = tester.getRect(
      find.byKey(const Key('side-chat-close-short')),
    );
    expect(shortCloseRect.right, lessThanOrEqualTo(shortRect.right));
    expect(shortRect.right - shortCloseRect.right, lessThan(12));
    expect(shortCloseRect.center.dy, closeTo(shortRect.center.dy, 1));

    final labelText = tester.widget<Text>(find.text('短'));
    expect(labelText.overflow, TextOverflow.ellipsis);
    expect(labelText.maxLines, 1);
    expect(
      shortCloseRect.left,
      greaterThan(tester.getRect(find.text('短')).right),
    );
  });
}

void _noop(String _) {}

void _noopNew() {}

Future<bool> _noopClose(String _) async => true;
