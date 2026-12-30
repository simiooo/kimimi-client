import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/chat/ui/chat_detail_page.dart';
import 'package:kimi_client/features/chat/ui/chat_fallback_composer.dart';
import 'package:kimi_client/features/chat/ui/session_access_banner.dart';
import 'package:material_ui/material_ui.dart';

import 'ui_test_support.dart';

Future<void> _pumpFrames(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Widget _bannerPage({
  String? holderLabel,
  Future<bool> Function(String mode)? onTakeover,
  VoidCallback? onRefresh,
}) {
  return wrapTestApp(
    Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SessionAccessBanner(
            holderLabel: holderLabel,
            onTakeover: onTakeover,
            onRefresh: onRefresh,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('SessionAccessBanner', () {
    testWidgets('显示占用文案，点接管触发 graceful 回调并刷新', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final modes = <String>[];
      var refreshed = 0;
      await tester.pumpWidget(
        _bannerPage(
          holderLabel: '电脑终端',
          onTakeover: (mode) async {
            modes.add(mode);
            return true;
          },
          onRefresh: () => refreshed++,
        ),
      );
      await _pumpFrames(tester, frames: 3);

      expect(find.byKey(const Key('session-lock-banner')), findsOneWidget);
      expect(find.text('正被电脑终端占用，只能查看'), findsOneWidget);
      expect(find.byKey(const Key('session-takeover-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('session-takeover-button')));
      await _pumpFrames(tester, frames: 5);
      expect(modes, <String>['graceful']);
      expect(refreshed, 1);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('无持有者名称时显示通用占用文案', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(_bannerPage(onTakeover: (mode) async => true));
      await _pumpFrames(tester, frames: 3);
      expect(find.text('正被其他客户端占用，暂时无法发送'), findsOneWidget);
    });

    testWidgets('graceful 被 declined 时弹出更强接管模式并可选择 cancel', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final modes = <String>[];
      var refreshed = 0;
      await tester.pumpWidget(
        _bannerPage(
          holderLabel: 'Alice',
          onTakeover: (mode) async {
            modes.add(mode);
            return mode == 'cancel';
          },
          onRefresh: () => refreshed++,
        ),
      );
      await _pumpFrames(tester, frames: 3);

      await tester.tap(find.byKey(const Key('session-takeover-button')));
      await _pumpFrames(tester, frames: 20);

      expect(modes, <String>['graceful']);
      expect(find.text('对方仍在操作'), findsOneWidget);
      expect(
        find.byKey(const Key('session-takeover-cancel-mode')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('session-takeover-kill-background')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('session-takeover-cancel-mode')));
      await _pumpFrames(tester, frames: 20);
      expect(modes, <String>['graceful', 'cancel']);
      expect(refreshed, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('更强模式也可选择 kill_background，或关闭弹层不触发请求', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      final modes = <String>[];
      await tester.pumpWidget(
        _bannerPage(
          holderLabel: 'Alice',
          onTakeover: (mode) async {
            modes.add(mode);
            return mode == 'kill_background';
          },
        ),
      );
      await _pumpFrames(tester, frames: 3);

      await tester.tap(find.byKey(const Key('session-takeover-button')));
      await _pumpFrames(tester, frames: 20);
      await tester.tap(
        find.byKey(const Key('session-takeover-kill-background')),
      );
      await _pumpFrames(tester, frames: 20);
      expect(modes, <String>['graceful', 'kill_background']);

      modes.clear();
      await tester.tap(find.byKey(const Key('session-takeover-button')));
      await _pumpFrames(tester, frames: 20);
      await tester.tap(find.byKey(const Key('session-takeover-dismiss')));
      await _pumpFrames(tester, frames: 20);
      expect(modes, <String>['graceful']);
      expect(tester.takeException(), isNull);
    });
  });

  group('ChatDetailPage 写锁横幅', () {
    testWidgets('sessionWritable=false 时在输入框上方显示横幅且输入框仍在', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(
          ChatDetailPage(
            sessionId: 's1',
            title: 'T',
            sessionWritable: false,
            sessionLockHolderName: '电脑终端',
            onTakeoverSession: (mode) async => true,
          ),
        ),
      );
      await _pumpFrames(tester, frames: 10);
      expect(find.byKey(const Key('session-lock-banner')), findsOneWidget);
      expect(find.text('正被电脑终端占用，只能查看'), findsOneWidget);
      expect(find.byType(FallbackComposer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('默认 sessionWritable=true 完全不渲染横幅', (tester) async {
      await setTestSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapTestApp(const ChatDetailPage(sessionId: 's1', title: 'T')),
      );
      await _pumpFrames(tester, frames: 10);
      expect(find.byKey(const Key('session-lock-banner')), findsNothing);
    });
  });
}
