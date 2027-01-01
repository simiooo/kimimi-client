import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/db/database.dart';
import 'package:kimi_client/features/hosts/data/host_service.dart';
import 'package:kimi_client/features/hosts/data/secure_credential_store.dart';
import 'package:kimi_client/features/hosts/domain/host_models.dart';
import 'package:kimi_client/features/hosts/ui/add_or_edit_host_page.dart';
import 'package:material_ui/material_ui.dart';

import 'host_test_support.dart';

void main() {
  late AppDatabase db;
  late RecordingHostProfileRepository repo;
  late InMemorySecureCredentialStore credentials;
  late FakeHostProbeClient probe;
  late HostService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = RecordingHostProfileRepository(db);
    credentials = InMemorySecureCredentialStore();
    probe = FakeHostProbeClient();
    service = HostService(
      repository: repo,
      credentialStore: credentials,
      probeClient: probe,
      nowMs: () => 1000,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Widget wrap(Widget child) {
    return ProviderScope(
      child: MaterialApp(theme: KimiTheme.light(), home: child),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  EditableText editableOf(WidgetTester tester, Key key) {
    return tester.widget<EditableText>(
      find.descendant(of: find.byKey(key), matching: find.byType(EditableText)),
    );
  }

  void expectNoVisibleTextContains(WidgetTester tester, String value) {
    final offending = tester
        .widgetList<Text>(find.byType(Text))
        .where(
          (t) => (t.data ?? t.textSpan?.toPlainText() ?? '').contains(value),
        )
        .toList();
    expect(offending, isEmpty);
  }

  testWidgets('renders form fields with gateway mode default', (tester) async {
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    expect(find.text('添加电脑'), findsWidgets);
    expect(find.byKey(const ValueKey('host-name-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('host-lan-url-field')), findsOneWidget);
    expect(find.byKey(const ValueKey('host-public-url-field')), findsNothing);
    expect(find.byKey(const ValueKey('host-token-field')), findsNothing);
    expect(find.byKey(const ValueKey('save-host-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('host-test-button')), findsOneWidget);
    expect(find.text('检查连接'), findsOneWidget);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-more-options-toggle')),
    );
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.byKey(const ValueKey('host-public-url-field')), findsOneWidget);
  });

  testWidgets(
    'switching to direct mode shows obscured token field with toggle',
    (tester) async {
      await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
      await tester.pump();
      await tapVisible(tester, find.byKey(const ValueKey('host-mode-direct')));
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const ValueKey('host-token-field')), findsOneWidget);
      expect(
        editableOf(tester, const ValueKey('host-token-field')).obscureText,
        isTrue,
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('host-token-visibility-toggle')),
      );
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        editableOf(tester, const ValueKey('host-token-field')).obscureText,
        isFalse,
      );
    },
  );

  testWidgets(
    'import from clipboard fills url, token and direct mode without exposing token',
    (tester) async {
      await tester.pumpWidget(
        wrap(
          AddOrEditHostPage(
            service: service,
            readClipboard: () async =>
                'http://192.168.1.20:58627/#token=SECRET987',
          ),
        ),
      );
      await tester.pump();
      await tapVisible(
        tester,
        find.byKey(const ValueKey('host-import-clipboard-button')),
      );
      await settle(tester);
      final lanEditable = editableOf(
        tester,
        const ValueKey('host-lan-url-field'),
      );
      expect(lanEditable.controller.text, 'http://192.168.1.20:58627');
      expect(find.byKey(const ValueKey('host-token-field')), findsOneWidget);
      final tokenEditable = editableOf(
        tester,
        const ValueKey('host-token-field'),
      );
      expect(tokenEditable.controller.text, 'SECRET987');
      expect(tokenEditable.obscureText, isTrue);
      expectNoVisibleTextContains(tester, 'SECRET987');
      final notice = tester.widget<Text>(
        find.byKey(const ValueKey('host-import-notice-text')),
      );
      expect(notice.data, isNot(contains('SECRET987')));
    },
  );

  testWidgets('import field parses JSON QR content tolerantly', (tester) async {
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-import-text-toggle')),
    );
    await tester.pump(const Duration(milliseconds: 240));
    await tester.enterText(
      find.byKey(const ValueKey('host-import-text-field')),
      '{"url":"http://192.168.5.5:18800","token":"tok-json","name":"办公室主机"}',
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-parse-import-button')),
    );
    await settle(tester);
    expect(
      editableOf(tester, const ValueKey('host-lan-url-field')).controller.text,
      'http://192.168.5.5:18800',
    );
    expect(
      editableOf(tester, const ValueKey('host-name-field')).controller.text,
      '办公室主机',
    );
    expectNoVisibleTextContains(tester, 'tok-json');
  });

  testWidgets('parsing invite link invokes onInviteLink callback', (
    tester,
  ) async {
    String? calledUrl;
    String? calledCode;
    await tester.pumpWidget(
      wrap(
        AddOrEditHostPage(
          service: service,
          onInviteLink: (url, code) {
            calledUrl = url;
            calledCode = code;
          },
        ),
      ),
    );
    await tester.pump();
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-import-text-toggle')),
    );
    await tester.pump(const Duration(milliseconds: 240));
    await tester.enterText(
      find.byKey(const ValueKey('host-import-text-field')),
      'kimiapp://invite?url=http%3A%2F%2F192.168.31.47%3A18800&code=INV-001',
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-parse-import-button')),
    );
    await settle(tester);
    expect(calledUrl, 'http://192.168.31.47:18800');
    expect(calledCode, 'INV-001');
  });

  testWidgets('scan callback override fills form without opening camera', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        AddOrEditHostPage(
          service: service,
          scanQrCode: (context) async => '{"url":"http://192.168.9.9:18800","token":"scan-tok","name":"扫码主机"}',
        ),
      ),
    );
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('host-scan-qr-button')));
    await settle(tester);
    expect(
      editableOf(tester, const ValueKey('host-lan-url-field')).controller.text,
      'http://192.168.9.9:18800',
    );
    expect(
      editableOf(tester, const ValueKey('host-name-field')).controller.text,
      '扫码主机',
    );
    expectNoVisibleTextContains(tester, 'scan-tok');
  });

  testWidgets('scan returning null falls back to manual input notice', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        AddOrEditHostPage(
          service: service,
          scanQrCode: (context) async => null,
        ),
      ),
    );
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('host-scan-qr-button')));
    await settle(tester);
    expect(
      find.byKey(const ValueKey('host-import-notice-text')),
      findsOneWidget,
    );
    expect(find.textContaining('手动'), findsWidgets);
    expect(find.byKey(const ValueKey('host-lan-url-field')), findsOneWidget);
  });

  testWidgets('scan bare address QR normalizes address into form', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        AddOrEditHostPage(
          service: service,
          scanQrCode: (context) async => '192.168.9.9',
        ),
      ),
    );
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('host-scan-qr-button')));
    await settle(tester);
    expect(
      editableOf(tester, const ValueKey('host-lan-url-field')).controller.text,
      'http://192.168.9.9:18800',
    );
    expect(find.text('添加电脑'), findsWidgets);
  });

  testWidgets('test connection shows success latency', (tester) async {
    probe.onProbe = (url, token, timeout) async => const HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: 'gw-1',
      latencyMs: 18,
    );
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      'http://192.168.31.47:18800',
    );
    await tapVisible(tester, find.byKey(const ValueKey('host-test-button')));
    await settle(tester);
    final resultText = tester.widget<Text>(
      find.byKey(const ValueKey('host-probe-result-text')),
    );
    expect(resultText.data, contains('连接正常'));
    expect(resultText.data, contains('18 ms'));
  });

  testWidgets('test connection shows specific unreachable error', (
    tester,
  ) async {
    probe.onProbe = (url, token, timeout) async =>
        HostProbeResult.unreachable('连接超时（probe）');
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      'http://192.168.31.47:18800',
    );
    await tapVisible(tester, find.byKey(const ValueKey('host-test-button')));
    await settle(tester);
    final resultText = tester.widget<Text>(
      find.byKey(const ValueKey('host-probe-result-text')),
    );
    expect(resultText.data, contains('连接超时'));
  });

  testWidgets('dual address mismatch shows error on test and blocks save', (
    tester,
  ) async {
    probe.onProbe = (url, token, timeout) async => HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: url.contains('192.168') ? 'gw-home' : 'gw-office',
      latencyMs: 12,
    );
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      'http://192.168.31.47:18800',
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-more-options-toggle')),
    );
    await tester.pump(const Duration(milliseconds: 240));
    await tester.enterText(
      find.byKey(const ValueKey('host-public-url-field')),
      'https://office.example.com',
    );
    await tapVisible(tester, find.byKey(const ValueKey('host-test-button')));
    await settle(tester);
    expect(find.textContaining('这两个地址属于不同的电脑'), findsWidgets);

    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await settle(tester);
    expect(find.byKey(const ValueKey('host-form-error-text')), findsOneWidget);
    expect(find.textContaining('这两个地址属于不同的电脑'), findsWidgets);
    expect(await repo.listHosts(), isEmpty);
  });

  testWidgets('sync latch prevents double save on rapid double tap', (
    tester,
  ) async {
    final completer = Completer<HostProbeResult>();
    probe.onProbe = (url, token, timeout) => completer.future;
    var savedCount = 0;
    await tester.pumpWidget(
      wrap(
        AddOrEditHostPage(service: service, onSaved: (host) => savedCount++),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      'http://192.168.31.47:18800',
    );
    final saveFinder = find.byKey(const ValueKey('save-host-button'));
    await tester.ensureVisible(saveFinder);
    await tester.pump();
    await tester.tap(saveFinder);
    await tester.tap(saveFinder);
    await tester.pump();
    expect(probe.callCount, 1);
    expect(find.byKey(const ValueKey('save-host-progress')), findsOneWidget);
    completer.complete(
      const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-latch',
        latencyMs: 10,
      ),
    );
    await settle(tester);
    expect(probe.callCount, 1);
    expect(savedCount, 1);
    expect(await repo.listHosts(), hasLength(1));
    expect(repo.upsertCalls, 1);
  });

  testWidgets('new direct host without token is rejected before saving', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('host-mode-direct')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      'http://192.168.1.20:58627',
    );
    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await settle(tester);
    expect(find.text('请输入连接密钥'), findsOneWidget);
    expect(await repo.listHosts(), isEmpty);
  });

  testWidgets(
    'saving direct host writes token to secure store and hides it from UI',
    (tester) async {
      AppHostProfile? saved;
      await tester.pumpWidget(
        wrap(
          AddOrEditHostPage(service: service, onSaved: (host) => saved = host),
        ),
      );
      await tester.pump();
      await tapVisible(tester, find.byKey(const ValueKey('host-mode-direct')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('host-lan-url-field')),
        'http://192.168.1.20:58627',
      );
      await tester.enterText(
        find.byKey(const ValueKey('host-token-field')),
        'SECRET-TOKEN-XYZ',
      );
      await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
      await settle(tester);
      expect(saved, isNotNull);
      expect(saved!.mode, HostMode.direct);
      expect(
        await credentials.read('host_token:${saved!.hostId}'),
        'SECRET-TOKEN-XYZ',
      );
      expect(find.textContaining('SECRET-TOKEN-XYZ'), findsNothing);
      final row = await repo.getHost(saved!.hostId);
      expect(row!.toString().contains('SECRET-TOKEN-XYZ'), isFalse);
    },
  );

  testWidgets('保存时未填名称采用探测返回的设备名', (tester) async {
    probe.onProbe = (url, token, timeout) async => const HostProbeResult(
      reachable: true,
      isGateway: true,
      gatewayInstanceId: 'gw-1',
      instanceName: '松风书房·A3F9',
      latencyMs: 10,
    );
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      'http://192.168.31.47:18800',
    );
    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await settle(tester);
    final saved = await repo.listHosts();
    expect(saved, hasLength(1));
    expect(saved.single.name, '松风书房·A3F9');
  });

  testWidgets('edit loads existing host and preserves hostId on save', (
    tester,
  ) async {
    await repo.upsertHost(
      hostId: 'existing-host-id',
      name: '旧主机名',
      mode: HostModes.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      activeBaseUrl: 'http://192.168.31.47:18800',
      nowMs: 50,
    );
    AppHostProfile? saved;
    await tester.pumpWidget(
      wrap(
        AddOrEditHostPage(
          hostId: 'existing-host-id',
          service: service,
          onSaved: (host) => saved = host,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('编辑电脑'), findsOneWidget);
    final nameField = editableOf(tester, const ValueKey('host-name-field'));
    expect(nameField.controller.text, '旧主机名');
    expect(
      editableOf(tester, const ValueKey('host-lan-url-field')).controller.text,
      'http://192.168.31.47:18800',
    );
    await tester.enterText(
      find.byKey(const ValueKey('host-name-field')),
      '新主机名',
    );
    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await settle(tester);
    expect(saved!.hostId, 'existing-host-id');
    expect(saved!.name, '新主机名');
    expect(await repo.listHosts(), hasLength(1));
    expect((await repo.getHost('existing-host-id'))!.name, '新主机名');
  });

  testWidgets(
    'dispose while test connection pending completes without exception',
    (tester) async {
      final completer = Completer<HostProbeResult>();
      probe.onProbe = (url, token, timeout) => completer.future;
      await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('host-lan-url-field')),
        'http://192.168.31.47:18800',
      );
      await tapVisible(tester, find.byKey(const ValueKey('host-test-button')));
      await tester.pump();
      expect(probe.callCount, 1);
      await tester.pumpWidget(const SizedBox());
      completer.complete(const HostProbeResult(reachable: true, latencyMs: 10));
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('填写表单与检查连接不落库，只有点保存才写入一次', (tester) async {
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-name-field')),
      '书房电脑',
    );
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      '192.168.31.47:18800',
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-more-options-toggle')),
    );
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.byKey(const ValueKey('host-public-url-field')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('host-test-button')));
    await settle(tester);
    expect(probe.callCount, 1);
    expect(repo.upsertCalls, 0);
    expect(await repo.listHosts(), isEmpty);

    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await settle(tester);
    expect(repo.upsertCalls, 1);
    final saved = await repo.listHosts();
    expect(saved, hasLength(1));
    expect(saved.single.lanBaseUrl, 'http://192.168.31.47:18800');
  });

  testWidgets('更多选项折叠后再次展开，已填密钥内容保留', (tester) async {
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('host-mode-direct')));
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byKey(const ValueKey('host-token-field')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('host-token-field')),
      'KEEP-ME-KEY',
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-more-options-toggle')),
    );
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byKey(const ValueKey('host-token-field')), findsNothing);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-more-options-toggle')),
    );
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byKey(const ValueKey('host-token-field')), findsOneWidget);
    final editable = editableOf(tester, const ValueKey('host-token-field'));
    expect(editable.controller.text, 'KEEP-ME-KEY');
    expect(editable.obscureText, isTrue);
  });

  testWidgets('手机 390x844 与平板 1400x1000 添加页展开更多选项无 overflow', (tester) async {
    for (final size in const [Size(390, 844), Size(1400, 1000)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
      await tester.pump();
      await tapVisible(tester, find.byKey(const ValueKey('host-mode-direct')));
      await tester.pump(const Duration(milliseconds: 260));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('host-import-text-toggle')),
      );
      await tester.pump(const Duration(milliseconds: 260));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('dispose while save pending completes without exception', (
    tester,
  ) async {
    final completer = Completer<HostProbeResult>();
    probe.onProbe = (url, token, timeout) => completer.future;
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      'http://192.168.31.47:18800',
    );
    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await tester.pump();
    expect(probe.callCount, 1);
    await tester.pumpWidget(const SizedBox());
    completer.complete(
      const HostProbeResult(
        reachable: true,
        isGateway: true,
        gatewayInstanceId: 'gw-1',
        latencyMs: 10,
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('保存时自动补全协议与端口，写库地址完整', (tester) async {
    await tester.pumpWidget(wrap(AddOrEditHostPage(service: service)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      '192.168.31.47',
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('将连接到 http://192.168.31.47:18800'), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await settle(tester);
    final saved = await repo.listHosts();
    expect(saved, hasLength(1));
    expect(saved.single.lanBaseUrl, 'http://192.168.31.47:18800');
    expect(saved.single.activeBaseUrl, 'http://192.168.31.47:18800');
  });

  testWidgets('添加页地址输入防抖校验：失败提示并可重试成功', (tester) async {
    final probed = <String>[];
    var ok = false;
    await tester.pumpWidget(
      wrap(
        AddOrEditHostPage(
          service: service,
          addressProbe: (url) async {
            probed.add(url);
            return ok;
          },
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      '192.168.31.47',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(probed, ['http://192.168.31.47:18800']);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('暂时连不上，点图标重试'), findsOneWidget);

    ok = true;
    await tapVisible(
      tester,
      find.byKey(const ValueKey('host-lan-url-probe-status')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
  });

  testWidgets('重复添加同一地址显示已存在提示与直达按钮，修改地址后按钮消失', (tester) async {
    await service.saveHost(
      name: '原来的电脑',
      mode: HostMode.gateway,
      lanBaseUrl: 'http://192.168.31.47:18800',
      validateAddresses: false,
    );
    await tester.pumpWidget(
      wrap(AddOrEditHostPage(service: service, addressProbe: null)),
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      '192.168.31.47',
    );
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('save-host-button')));
    await settle(tester);

    expect((await service.listHosts()).length, 1);
    final errorText = tester.widget<Text>(
      find.byKey(const ValueKey('host-form-error-text')),
    );
    expect(errorText.data, contains('已在列表中'));
    expect(errorText.data, contains('原来的电脑'));
    expect(
      find.byKey(const ValueKey('host-open-existing-duplicate-button')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('host-lan-url-field')),
      '192.168.31.48',
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('host-open-existing-duplicate-button')),
      findsNothing,
    );
  });
}
