import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/core/connection/connection_state.dart' as conn;
import 'package:kimi_client/features/settings/settings_feature.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_test_support.dart';

void main() {
  int epochMs(DateTime value) => value.millisecondsSinceEpoch;

  testWidgets('online snapshot shows healthy metrics without warnings', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    final connectedAt = epochMs(DateTime(2026, 1, 2, 2, 0, 0));
    final lastSeen = epochMs(DateTime(2026, 1, 2, 3, 4, 5));
    await tester.pumpWidget(
      buildTestApp(
        ConnectionDiagnosticsPage(
          initialSnapshot: conn.ConnectionSnapshot(
            phase: conn.ConnectionPhase.online,
            rttMs: 120,
            attempt: 0,
            lastSeenAtMs: lastSeen,
            connectedSinceMs: connectedAt,
          ),
          hostUrl: 'http://192.168.31.47:18800',
          gatewayInstanceId: 'inst-1',
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('已连接'), findsOneWidget);
    expect(find.text('http://192.168.31.47:18800'), findsOneWidget);
    expect(find.text('实例 inst-1'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('rtt-value'))).data,
      '120 ms',
    );
    expect(find.text('延迟偏高'), findsNothing);
    expect(find.byKey(const ValueKey('weak-network-banner')), findsNothing);
    expect(find.byKey(const ValueKey('reauth-button')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('last-seen-value'))).data,
      '03:04:05',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('attempt-value'))).data,
      '0',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('connected-since-value')))
          .data,
      '2026-01-02 02:00',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('upstream-state-value')))
          .data,
      '正常',
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('auth-state-value'))).data,
      '正常',
    );
    expect(find.byKey(const ValueKey('rtt-sparkline')), findsOneWidget);
    await disposeTree(tester);
  });

  testWidgets('reconnecting weak network shows banner and retry countdown', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    const fixedNow = 1000000;
    await tester.pumpWidget(
      buildTestApp(
        ConnectionDiagnosticsPage(
          initialSnapshot: const conn.ConnectionSnapshot(
            phase: conn.ConnectionPhase.reconnecting,
            attempt: 3,
            rttMs: 250,
            isWeakNetwork: true,
            nextRetryAtMs: fixedNow + 5000,
          ),
          nowMs: () => fixedNow,
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('重连中（第 3 次）'), findsOneWidget);
    expect(find.byKey(const ValueKey('weak-network-banner')), findsOneWidget);
    expect(find.text('当前网络较弱或上游繁忙，已自动切换低频同步与保守超时策略'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('rtt-value'))).data,
      '250 ms',
    );
    expect(find.text('延迟偏高'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('next-retry-value'))).data,
      '5 秒后',
    );
    await disposeTree(tester);
  });

  testWidgets('stream updates phase, weak banner visibility and rtt', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    final state = conn.ConnectionState(
      initial: const conn.ConnectionSnapshot(
        phase: conn.ConnectionPhase.reconnecting,
        attempt: 1,
        isWeakNetwork: true,
        upstreamDegraded: true,
      ),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      buildTestApp(
        ConnectionDiagnosticsPage(
          initialSnapshot: state.current,
          connectionStream: state.stream,
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('weak-network-banner')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('rtt-value'))).data,
      '--',
    );

    state.emit(
      const conn.ConnectionSnapshot(
        phase: conn.ConnectionPhase.online,
        rttMs: 80,
        isWeakNetwork: false,
        upstreamDegraded: false,
      ),
    );
    await pumpFrames(tester);

    expect(find.text('已连接'), findsOneWidget);
    expect(find.byKey(const ValueKey('weak-network-banner')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('rtt-value'))).data,
      '80 ms',
    );

    state.emit(
      const conn.ConnectionSnapshot(
        phase: conn.ConnectionPhase.offline,
        upstreamDegraded: true,
      ),
    );
    await pumpFrames(tester);
    expect(find.text('离线'), findsOneWidget);
    expect(find.byKey(const ValueKey('weak-network-banner')), findsOneWidget);
    await disposeTree(tester);
  });

  testWidgets('authRequired, refresh probes and reconnect debounce callbacks', (
    tester,
  ) async {
    setTestSurface(tester, const Size(390, 844));
    var reAuthCalls = 0;
    var reconnectCalls = 0;
    var refreshCalls = 0;

    await tester.pumpWidget(
      buildTestApp(
        ConnectionDiagnosticsPage(
          initialSnapshot: const conn.ConnectionSnapshot(
            phase: conn.ConnectionPhase.offline,
            authRequired: true,
            rttMs: 300,
            lastError: 'socket closed',
          ),
          onReAuth: () => reAuthCalls++,
          onReconnectNow: () => reconnectCalls++,
          onRefreshProbes: () async {
            refreshCalls++;
          },
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('离线'), findsOneWidget);
    expect(find.byKey(const ValueKey('reauth-button')), findsOneWidget);
    expect(find.text('登录状态已失效 · 去重新登录'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('last-error-value'))).data,
      'socket closed',
    );

    await scrollToAndTap(tester, find.byKey(const ValueKey('reauth-button')));
    expect(reAuthCalls, 1);

    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('test-connection-button')),
    );
    await pumpFrames(tester);
    expect(refreshCalls, 1);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('probe-result-text'))).data,
      '连接测试完成',
    );

    await scrollToAndTap(
      tester,
      find.byKey(const ValueKey('reconnect-now-button')),
    );
    expect(reconnectCalls, 1);
    await tester.tap(
      find.byKey(const ValueKey('reconnect-now-button')),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(reconnectCalls, 1);

    await tester.pump(const Duration(milliseconds: 2100));
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      buttonEnabled(tester, const ValueKey('reconnect-now-button')),
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('reconnect-now-button')));
    await tester.pump(const Duration(milliseconds: 20));
    expect(reconnectCalls, 2);
    await disposeTree(tester);
  });
}
