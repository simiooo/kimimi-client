import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/api/auth_refresh.dart';

void main() {
  group('TokenRefreshCoordinator 单飞刷新', () {
    test('20 个并发调用只执行一次底层 refresh 并共享同一新 token', () async {
      var refreshCalls = 0;
      final gate = Completer<String>();
      final coordinator = TokenRefreshCoordinator(
        refresh: () {
          refreshCalls++;
          return gate.future;
        },
      );

      final futures = List<Future<String>>.generate(
        20,
        (_) => coordinator.refreshAccessToken(),
      );
      // 等微任务，确认所有并发调用进入同一 in-flight Future。
      await Future<void>.delayed(Duration.zero);
      expect(refreshCalls, 1);
      expect(coordinator.isRefreshing, isTrue);

      gate.complete('new-token');
      final tokens = await Future.wait(futures);
      expect(tokens, everyElement('new-token'));
      expect(refreshCalls, 1);
      expect(coordinator.isRefreshing, isFalse);
    });

    test('刷新完成后清空 in-flight，下一轮 401 可再次触发刷新', () async {
      var refreshCalls = 0;
      final coordinator = TokenRefreshCoordinator(
        refresh: () async {
          refreshCalls++;
          return 'token-$refreshCalls';
        },
      );
      expect(await coordinator.refreshAccessToken(), 'token-1');
      expect(await coordinator.refreshAccessToken(), 'token-2');
      expect(refreshCalls, 2);
    });

    test('刷新失败：并发调用共享同一错误，onAuthFailed 只回调一次直到 reset', () async {
      var refreshCalls = 0;
      var authFailedCalls = 0;
      final gate = Completer<String>();
      final coordinator = TokenRefreshCoordinator(
        refresh: () {
          refreshCalls++;
          return gate.future;
        },
        onAuthFailed: () => authFailedCalls++,
      );

      final f1 = coordinator.refreshAccessToken();
      final f2 = coordinator.refreshAccessToken();
      final f3 = coordinator.refreshAccessToken();
      await Future<void>.delayed(Duration.zero);
      expect(refreshCalls, 1);

      gate.completeError(StateError('refresh rejected'));
      await expectLater(f1, throwsStateError);
      await expectLater(f2, throwsStateError);
      await expectLater(f3, throwsStateError);
      expect(authFailedCalls, 1);
      expect(coordinator.isRefreshing, isFalse);

      // 未 reset 前再次失败不得重复弹跳登录。
      final coordinator2 = coordinator;
      await expectLater(coordinator2.refreshAccessToken(), throwsStateError);
      await expectLater(coordinator2.refreshAccessToken(), throwsStateError);
      expect(refreshCalls, 3);
      expect(authFailedCalls, 1);

      coordinator.reset();
      await expectLater(coordinator.refreshAccessToken(), throwsStateError);
      expect(authFailedCalls, 2);
    });

    test('同步抛错的 refresh 清理 in-flight 且下一次调用重新执行', () async {
      var refreshCalls = 0;
      final coordinator = TokenRefreshCoordinator(
        refresh: () {
          refreshCalls++;
          if (refreshCalls == 1) {
            throw StateError('sync failure');
          }
          return Future<String>.value('recovered');
        },
      );
      await expectLater(coordinator.refreshAccessToken(), throwsStateError);
      expect(coordinator.isRefreshing, isFalse);
      expect(await coordinator.refreshAccessToken(), 'recovered');
      expect(refreshCalls, 2);
    });
  });
}
