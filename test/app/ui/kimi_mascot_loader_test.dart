import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/app/ui/kimi_mascot_loader.dart';
import 'package:kimi_client/features/chat/domain/conversation_domain.dart';
import 'package:kimi_client/features/chat/ui/chat_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/chat/ui/ui_test_support.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: KimiTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

Finder _animatedBuildersInMascot() {
  return find.descendant(
    of: find.byType(KimiLogoMascot),
    matching: find.byType(AnimatedBuilder),
  );
}

void main() {
  group('KimiLogoMascot', () {
    testWidgets('默认尺寸 32px 绘制正常', (tester) async {
      await tester.pumpWidget(_wrap(const KimiLogoMascot()));
      expect(tester.getSize(find.byType(KimiLogoMascot)), const Size(32, 32));
      expect(
        find.descendant(
          of: find.byType(KimiLogoMascot),
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('animate: false 下无活跃 repeat 动画且可安全 pumpAndSettle', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const KimiLogoMascot(size: 48, animate: false)),
      );
      expect(_animatedBuildersInMascot(), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('disableAnimations: true 下显示静态睁眼帧', (tester) async {
      await tester.pumpWidget(
        _wrap(const KimiLogoMascot(), disableAnimations: true),
      );
      expect(_animatedBuildersInMascot(), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('animate: true 有限步 pump 正常且 unmount 后 controller 正确 dispose', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const KimiLogoMascot()));
      expect(_animatedBuildersInMascot(), findsOneWidget);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      // 覆盖一个完整周期（含眨眼与扫视窗口）。
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('animate 由 true 切到 false 不抛异常', (tester) async {
      await tester.pumpWidget(_wrap(const KimiLogoMascot()));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpWidget(_wrap(const KimiLogoMascot(animate: false)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('progress 模式走确定性帧', (tester) async {
      await tester.pumpWidget(_wrap(const KimiLogoMascot(progress: 0.4)));
      expect(_animatedBuildersInMascot(), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('KimiLogoLoadingIndicator', () {
    testWidgets('紧凑 Row 渲染吉祥物与文案，无背景卡', (tester) async {
      await tester.pumpWidget(
        _wrap(const KimiLogoLoadingIndicator(text: '正在回复…', mascotSize: 24)),
      );
      expect(find.byKey(const ValueKey('kimi-logo-mascot')), findsOneWidget);
      expect(find.text('正在回复…'), findsOneWidget);
      expect(tester.getSize(find.byType(KimiLogoMascot)), const Size(24, 24));
      final row = tester.widget<Row>(
        find.byKey(const ValueKey('kimi-logo-loading-indicator')),
      );
      expect(row.mainAxisSize, MainAxisSize.min);
      expect(row.mainAxisAlignment, MainAxisAlignment.start);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('animate: false 时静态渲染可 pumpAndSettle', (tester) async {
      await tester.pumpWidget(
        _wrap(const KimiLogoLoadingIndicator(text: '加载中', animate: false)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('时间线空文本流式占位', () {
    testWidgets(
      '助手空文本流式条目显示 KimiLogoLoadingIndicator 与文案，有限步 pump 后安全 unmount',
      (tester) async {
        await tester.pumpWidget(
          wrapTestApp(
            ChatDetailPage(
              sessionId: 's1',
              title: 'T',
              state: ConversationState(
                turns: <ChatTurn>[
                  makeTurn(
                    status: 'running',
                    outcome: null,
                    items: <ChatItem>[
                      assistantItem(
                        itemId: 'a-stream',
                        text: '',
                        status: 'running',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          find.byKey(const ValueKey('assistant-message-a-stream')),
          findsOneWidget,
        );
        expect(find.byType(KimiLogoLoadingIndicator), findsOneWidget);
        expect(find.byKey(const ValueKey('kimi-logo-mascot')), findsOneWidget);
        expect(find.text('正在回复…'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
