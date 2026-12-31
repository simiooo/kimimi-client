import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_auth_connection_status.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';
import 'package:kimi_client/features/hosts/state/host_auth_summary_provider.dart';
import 'package:kimi_client/features/hosts/state/hosts_providers.dart';
import 'package:kimi_client/features/hosts/ui/add_or_edit_host_page.dart';
import 'package:kimi_client/features/hosts/ui/host_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import 'host_test_support.dart';

HostAuthSummary _summary(
  String hostId,
  HostAuthConnectionState state, {
  String? userName,
  String? systemRole,
  String? userId,
}) {
  return HostAuthSummary(
    hostId: hostId,
    connectionState: state,
    userName: userName,
    systemRole: systemRole,
    userId: userId,
  );
}

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository repo;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecordingHostProfileRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seedHost({
    String hostId = 'h1',
    String name = '家里电脑',
    String mode = HostModes.gateway,
    String? lan = 'http://192.168.31.47:18800',
  }) {
    return repo.upsertHost(
      hostId: hostId,
      name: name,
      mode: mode,
      lanBaseUrl: lan,
      activeBaseUrl: lan,
      gatewayInstanceId: 'gw-instance-abcdef123456',
      nowMs: 100,
    );
  }

  Widget wrap(Widget child, {List<Override> overrides = const <Override>[]}) {
    return ProviderScope(
      overrides: [
        hostRepositoryProvider.overrideWithValue(repo),
        secureCredentialStoreProvider.overrideWithValue(credentials),
        hostProbeClientProvider.overrideWithValue(probe),
        ...overrides,
      ],
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  testWidgets(
    'loads host and renders overview with network, latency and merged status',
    (tester) async {
      await seedHost();
      probe.onProbe = (url, token, timeout) async => const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-instance-abcdef123456',
        latencyMs: 18,
      );
      await tester.pumpWidget(
        wrap(
          HostDetailPage(
            hostId: 'h1',
            authSummaryOverride: _summary(
              'h1',
              HostAuthConnectionState.connectedAuthenticated,
              userName: 'alice',
              systemRole: 'admin',
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HostDetailPage)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('host-detail-name')))
            .data,
        '家里电脑',
      );
      expect(find.text('本机网络'), findsOneWidget);
      expect(find.byKey(const ValueKey('edit-host-h1')), findsOneWidget);
      expect(find.byKey(const ValueKey('delete-host-h1')), findsOneWidget);
      expect(find.byKey(const ValueKey('set-active-host-h1')), findsNothing);
      expect(find.text('设为当前电脑'), findsNothing);
      expect(find.text('当前'), findsNothing);
      expect(find.byKey(const ValueKey('refresh-host-h1')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('host-detail-diagnostics')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('host-detail-maintenance')),
        findsOneWidget,
      );
      expect(find.text('已连接 · 已认证'), findsOneWidget);
      expect(find.text('Gateway 账户'), findsOneWidget);
      expect(find.text('仅作用于「家里电脑」'), findsOneWidget);
      expect(find.text('alice'), findsOneWidget);
      expect(find.text('管理员'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('host-detail-change-password')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('host-detail-account-admin')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('host-detail-logout')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('host-detail-permission-rules')),
        findsNothing,
      );

      await container.read(hostsNotifierProvider.notifier).probeHost('h1');
      await tester.pump();
      expect(find.text('18 ms'), findsOneWidget);
      expect(find.text('已连接 · 已认证'), findsOneWidget);
      expect(find.text('已连接'), findsNothing);
    },
  );

  testWidgets('missing host shows not-found message', (tester) async {
    await tester.pumpWidget(wrap(const HostDetailPage(hostId: 'missing')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('host-detail-not-found')))
          .data,
      '这台电脑已不存在',
    );
  });

  testWidgets('edit row invokes onOpenEditor callback', (tester) async {
    await seedHost();
    AppHostProfile? opened;
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          onOpenEditor: (host) => opened = host,
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.disconnected,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const ValueKey('edit-host-h1')));
    expect(opened?.hostId, 'h1');
  });

  testWidgets('edit row without callback opens editor page', (tester) async {
    await seedHost();
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.disconnected,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const ValueKey('edit-host-h1')));
    await tester.pumpAndSettle();
    expect(find.byType(AddOrEditHostPage), findsOneWidget);
  });

  testWidgets('delete row confirms and invokes onDeleted callback', (
    tester,
  ) async {
    await seedHost();
    var deleted = 0;
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          onDeleted: () => deleted++,
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.disconnected,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const ValueKey('delete-host-h1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-host-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-host-button')));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls.single.purgeDrafts, isFalse);
    expect(deleted, 1);
    expect(await repo.listHosts(), isEmpty);
  });

  testWidgets('refresh row re-probes host', (tester) async {
    await seedHost();
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.disconnected,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = probe.callCount;
    await tapVisible(tester, find.byKey(const ValueKey('refresh-host-h1')));
    await tester.pumpAndSettle();
    expect(probe.callCount, greaterThan(before));
  });

  testWidgets('未连接态显示重新连接按钮，重连后刷新三态并探测主机', (tester) async {
    await seedHost();
    var reconnected = 0;
    var state = HostAuthConnectionState.disconnected;
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          onReconnectNow: () async {
            reconnected++;
            state = HostAuthConnectionState.connectedUnauthenticated;
          },
        ),
        overrides: [
          hostAuthSummaryLoaderProvider.overrideWithValue(
            (hostId) async =>
                _summary(hostId, state, userName: 'alice', systemRole: 'admin'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('未连接'), findsOneWidget);
    expect(find.text('暂时连不上这台电脑，请确认电脑已开机且网络可达'), findsOneWidget);
    final reconnectFinder = find.byKey(
      const ValueKey('host-detail-reconnect-button'),
    );
    expect(reconnectFinder, findsOneWidget);
    expect(
      tester.getSize(reconnectFinder).width,
      lessThan(
        tester.getSize(find.byKey(const ValueKey('host-detail-list'))).width,
      ),
    );
    await tapVisible(tester, reconnectFinder);
    await tester.pumpAndSettle();
    expect(reconnected, 1);
    expect(find.text('已连接 · 未认证'), findsOneWidget);
    expect(probe.callCount, greaterThan(0));
  });

  testWidgets('重新连接进行中防止重复点击', (tester) async {
    await seedHost();
    final completer = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          onReconnectNow: () {
            calls++;
            return completer.future;
          },
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.disconnected,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final reconnectFinder = find.byKey(
      const ValueKey('host-detail-reconnect-button'),
    );
    await tapVisible(tester, reconnectFinder);
    expect(calls, 1);
    await tapVisible(tester, reconnectFinder);
    expect(calls, 1);
    completer.complete();
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('已连接未认证态显示登录与重新检查，回调触发正确', (tester) async {
    await seedHost();
    var loginClicks = 0;
    var recheckClicks = 0;
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          onLoginRequested: () => loginClicks++,
          onReconnectNow: () async {
            recheckClicks++;
          },
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.connectedUnauthenticated,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('已连接 · 未认证'), findsOneWidget);
    expect(find.text('登录 Gateway 账户后即可使用这台电脑上的项目与协同功能'), findsOneWidget);
    final loginFinder = find.byKey(const ValueKey('host-detail-login-button'));
    expect(loginFinder, findsOneWidget);
    expect(find.text('登录 Gateway 账户'), findsOneWidget);
    await tapVisible(tester, loginFinder);
    expect(loginClicks, 1);

    final recheckFinder = find.byKey(
      const ValueKey('host-detail-recheck-button'),
    );
    expect(recheckFinder, findsOneWidget);
    await tapVisible(tester, recheckFinder);
    await tester.pumpAndSettle();
    expect(recheckClicks, 1);
    expect(probe.callCount, greaterThan(0));
  });

  testWidgets('已认证态操作行回调与退出登录确认流程', (tester) async {
    await seedHost();
    var state = HostAuthConnectionState.connectedAuthenticated;
    var loggedOut = 0;
    var changedPassword = 0;
    var openedPermission = 0;
    var openedAdmin = 0;
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          onLogoutRequested: () async {
            loggedOut++;
            state = HostAuthConnectionState.connectedUnauthenticated;
          },
          onChangePasswordRequested: () async {
            changedPassword++;
          },
          onOpenPermissionRules: () => openedPermission++,
          onOpenAccountAdmin: () => openedAdmin++,
        ),
        overrides: [
          hostAuthSummaryLoaderProvider.overrideWithValue(
            (hostId) async => _summary(
              hostId,
              state,
              userName: 'alice',
              systemRole: 'admin',
              userId: 'u_1',
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('已连接 · 已认证'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('管理员'), findsOneWidget);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-detail-change-password')),
    );
    expect(changedPassword, 1);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-detail-permission-rules')),
    );
    expect(openedPermission, 1);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-detail-account-admin')),
    );
    expect(openedAdmin, 1);

    final logoutFinder = find.byKey(const ValueKey('host-detail-logout'));
    await tapVisible(tester, logoutFinder);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('host-logout-dialog')), findsOneWidget);
    expect(find.text('退出「家里电脑」的 Gateway 登录？'), findsOneWidget);
    expect(
      find.text('仅退出当前 Gateway 账户在这台电脑上的会话，其他设备与本机草稿不受影响。'),
      findsOneWidget,
    );
    expect(find.text('当前账号：alice'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('host-detail-logout-cancel')));
    await tester.pumpAndSettle();
    expect(loggedOut, 0);
    expect(find.byKey(const ValueKey('host-logout-dialog')), findsNothing);

    await tapVisible(tester, logoutFinder);
    await tester.pumpAndSettle();
    final confirmFinder = find.byKey(
      const ValueKey('host-detail-logout-confirm'),
    );
    expect(confirmFinder, findsOneWidget);
    final confirmButton = tester.widget<FilledButton>(confirmFinder);
    expect(
      confirmButton.style?.backgroundColor?.resolve({}),
      KimiTokens.light().danger,
    );
    await tester.tap(confirmFinder);
    await tester.pumpAndSettle();
    expect(loggedOut, 1);
    expect(find.text('已连接 · 未认证'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('host-detail-login-button')),
      findsOneWidget,
    );
    expect(find.text('已退出 Gateway 登录'), findsOneWidget);
  });

  testWidgets('非管理员隐藏账号管理，未传权限回调时不显示权限行', (tester) async {
    await seedHost();
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.connectedAuthenticated,
            userName: 'bob',
            systemRole: 'member',
            userId: 'u_2',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('bob'), findsOneWidget);
    expect(find.text('成员'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('host-detail-account-admin')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('host-detail-permission-rules')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('host-detail-change-password')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('host-detail-logout')), findsOneWidget);
  });

  testWidgets('无用户名时显示已登录此电脑，修改密码回调为空给轻量提示', (tester) async {
    await seedHost();
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.connectedAuthenticated,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('已登录此电脑'), findsOneWidget);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-detail-change-password')),
    );
    await tester.pump();
    expect(find.text('暂时无法执行此操作，请稍后再试'), findsOneWidget);
  });

  testWidgets('三态详情页在 390x844 与 1400x1000 无 overflow', (tester) async {
    await seedHost(
      hostId: 'h1',
      name: '一个很长很长很长的电脑名称用于检查溢出',
      lan: 'http://192.168.31.47:18800/very/long/path/prefix/for/layout',
    );
    final summaries = [
      _summary('h1', HostAuthConnectionState.disconnected),
      _summary('h1', HostAuthConnectionState.connectedUnauthenticated),
      _summary(
        'h1',
        HostAuthConnectionState.connectedAuthenticated,
        userName: 'alice-with-a-very-long-name-for-overflow-check',
        systemRole: 'admin',
      ),
    ];
    for (final size in const [Size(390, 844), Size(1400, 1000)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      for (final summary in summaries) {
        await tester.pumpWidget(
          wrap(
            HostDetailPage(
              hostId: 'h1',
              authSummaryOverride: summary,
              onOpenPermissionRules: () {},
              onLoginRequested: () {},
              onChangePasswordRequested: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size $summary');
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Kimi 官方账户与 Gateway 账户双卡独立命名且各自回调互不混淆', (tester) async {
    await seedHost();
    var kimiTaps = 0;
    var provTaps = 0;
    var gatewayAdminTaps = 0;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      wrap(
        HostDetailPage(
          hostId: 'h1',
          authSummaryOverride: _summary(
            'h1',
            HostAuthConnectionState.connectedAuthenticated,
            userName: 'alice',
            systemRole: 'admin',
          ),
          onOpenKimiAccount: () => kimiTaps++,
          onOpenProviders: () => provTaps++,
          onOpenAccountAdmin: () => gatewayAdminTaps++,
        ),
      ),
    );
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect(
      find.byKey(const ValueKey('host-detail-kimi-account-card')),
      findsOneWidget,
    );
    expect(find.text('Kimi 官方账户'), findsOneWidget);
    expect(find.text('Gateway 账户'), findsOneWidget);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-detail-kimi-account-entry')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-detail-providers-entry')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-detail-account-admin')),
    );
    expect(kimiTaps, 1);
    expect(provTaps, 1);
    expect(gatewayAdminTaps, 1);
  });
}
