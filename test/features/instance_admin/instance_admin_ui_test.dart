import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/app/theme/kimi_theme.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/core/api/retry_policy.dart';
import 'package:kimi_client/features/instance_admin/ui/kimi_account_page.dart';
import 'package:kimi_client/features/instance_admin/ui/provider_form_page.dart';
import 'package:kimi_client/features/instance_admin/ui/providers_overview_page.dart';
import 'package:kimi_client/features/instance_admin/application/instance_admin_providers.dart';
import 'package:kimi_client/features/instance_admin/data/instance_admin_api.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/fake_http_client_adapter.dart';

class _FakeKimiServer {
  _FakeKimiServer() {
    _resetDefault();
  }

  bool adminOk = true;
  bool failNextProvidersList = false;
  int revCounter = 1;
  int createCalls = 0;
  int putCalls = 0;
  int putAttempts = 0;
  bool failNextPut = false;
  int deleteCalls = 0;
  int logoutCalls = 0;
  int loginStartCalls = 0;
  int resetCardUseCalls = 0;

  late Map<String, Map<String, dynamic>> providers;
  late Map<String, dynamic> configModels;
  String defaultModel = 'managed:kimi-code/k3';
  Map<String, dynamic>? userInfoPayload;
  Map<String, dynamic>? pendingFlow;
  late Map<String, dynamic> usagePayload;

  void _resetDefault() {
    providers = <String, Map<String, dynamic>>{
      'managed:kimi-code': <String, dynamic>{
        'id': 'managed:kimi-code',
        'display_name': 'Kimi 订阅',
        'type': 'kimi',
        'base_url': 'https://api.kimi.com/coding/v1',
        'default_model': 'managed:kimi-code/k3',
        'has_api_key': false,
        'status': 'connected',
        'models': <String>['k3'],
      },
      'alibaba': <String, dynamic>{
        'id': 'alibaba',
        'display_name': 'Alibaba (China)',
        'type': 'openai',
        'base_url': 'https://dashscope.aliyuncs.com/compatible-mode/v1',
        'has_api_key': true,
        'status': 'connected',
        'models': <String>['qwen-max'],
      },
    };
    configModels = <String, dynamic>{
      'managed:kimi-code/k3': <String, dynamic>{
        'provider': 'managed:kimi-code',
        'model': 'k3',
        'max_context_size': 1048576,
        'display_name': 'Kimi K3',
      },
      'alibaba/qwen-max': <String, dynamic>{
        'provider': 'alibaba',
        'model': 'qwen-max',
        'max_context_size': 32768,
        'display_name': 'Qwen Max',
      },
    };
    userInfoPayload = <String, dynamic>{
      'kind': 'ok',
      'userInfo': <String, dynamic>{
        'userId': 'u1',
        'nickname': 'SiiiMio',
        'userLevelName': 'Max',
        'userLevel': 30,
      },
    };
    usagePayload = <String, dynamic>{
      'kind': 'ok',
      'quota': <String, dynamic>{
        'usages': <String, dynamic>{
          'limit5h': <String, dynamic>{
            'usedRatio': 0.0,
            'resetAt': DateTime.now()
                .add(const Duration(hours: 5))
                .toUtc()
                .toIso8601String(),
          },
          'monthTotal': <String, dynamic>{
            'usedRatio': 0.06,
            'resetAt': DateTime.now()
                .add(const Duration(days: 28))
                .toUtc()
                .toIso8601String(),
          },
          'monthCode': <String, dynamic>{'usedRatio': 0.04},
        },
        'extraUsage': null,
      },
    };
  }

  static const Map<String, dynamic> deepseekCatalog = <String, dynamic>{
    'id': 'deepseek',
    'name': 'DeepSeek',
    'wire_type': 'openai',
    'base_url': 'https://api.deepseek.com',
    'guessed': false,
    'needs_base_url': false,
    'rejected': false,
    'reject_reason': null,
    'env_key': 'DEEPSEEK_API_KEY',
    'models': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'deepseek-chat',
        'name': 'DeepSeek Chat',
        'max_context_size': 65536,
        'capabilities': <String>['tool_use', 'thinking', 'image_in'],
        'reasoning': true,
        'max_output_size': 8192,
        'support_efforts': <String>['low', 'high'],
      },
    ],
  };

  static const Map<String, dynamic> rejectedCatalog = <String, dynamic>{
    'id': 'bad-sdk',
    'name': 'Proprietary SDK',
    'wire_type': null,
    'base_url': null,
    'guessed': false,
    'needs_base_url': false,
    'rejected': true,
    'reject_reason': 'proprietary-sdk',
    'models': <Map<String, dynamic>>[],
  };

  ResponseBody respond(
    Object? data, {
    int status = 200,
    int code = 0,
    String msg = 'ok',
    Map<String, dynamic>? details,
  }) {
    return FakeHttpClientAdapter.responseJson(<String, dynamic>{
      'code': code,
      'msg': msg,
      'data': data,
      'details': ?details,
      'request_id': 'req-test',
    }, statusCode: status);
  }

  ResponseBody handle(RecordedRequest req) {
    if (!adminOk) {
      return respond(
        null,
        status: 403,
        code: 42010,
        msg: 'forbidden',
        details: <String, dynamic>{'reason': 'ADMIN_REQUIRED'},
      );
    }
    final method = req.method.toUpperCase();
    final path = req.uri.path.replaceFirst('/api/v1', '');
    final bodyMap = req.bodyText.trim().isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(req.bodyText) as Map);

    if (method == 'GET' && path == '/providers') {
      if (failNextProvidersList) {
        failNextProvidersList = false;
        return respond(null, status: 503, code: 50000, msg: 'server busy');
      }
      return respond(<String, dynamic>{'items': providers.values.toList()});
    }
    if (method == 'GET' && path == '/config') {
      return respond(<String, dynamic>{
        'models': configModels,
        'default_model': defaultModel,
      });
    }
    if (method == 'GET' && path.startsWith('/providers/')) {
      final id = Uri.decodeComponent(path.substring('/providers/'.length));
      final p = providers[id];
      if (p == null) {
        return respond(null, status: 200, code: 40412, msg: 'not found');
      }
      final detail = Map<String, dynamic>.from(p)..['rev'] = '$revCounter';
      return respond(detail);
    }
    if (method == 'POST' && path == '/providers') {
      final id = (bodyMap['id'] ?? '').toString();
      if (providers.containsKey(id)) {
        return respond(null, status: 409, code: 40921, msg: 'exists');
      }
      createCalls++;
      revCounter++;
      _upsertProvider(id, bodyMap);
      return respond(providers[id], status: 201);
    }
    if (method == 'PUT' && path.startsWith('/providers/')) {
      final id = Uri.decodeComponent(path.substring('/providers/'.length));
      putAttempts++;
      if (failNextPut) {
        failNextPut = false;
        return respond(
          null,
          status: 503,
          code: 50000,
          msg: 'temporarily unavailable',
        );
      }
      final headerVal = req.headers.entries
          .firstWhere(
            (e) => e.key.toLowerCase() == 'if-match',
            orElse: () => const MapEntry('', null),
          )
          .value
          ?.toString()
          .replaceAll('"', '');
      if (headerVal != null &&
          headerVal.isNotEmpty &&
          headerVal != '$revCounter') {
        return respond(
          null,
          status: 409,
          code: 42003,
          msg: 'conflict',
          details: <String, dynamic>{
            'reason': 'PROVIDER_CONFLICT',
            'current_rev': '$revCounter',
          },
        );
      }
      putCalls++;
      revCounter++;
      _upsertProvider(id, bodyMap);
      return respond(<String, dynamic>{'provider': providers[id]});
    }
    if (method == 'DELETE' && path.startsWith('/providers/')) {
      final id = Uri.decodeComponent(path.substring('/providers/'.length));
      deleteCalls++;
      revCounter++;
      providers.remove(id);
      configModels.removeWhere(
        (k, v) => k.startsWith('$id/') || (v is Map && v['provider'] == id),
      );
      return FakeHttpClientAdapter.responseText('', statusCode: 204);
    }
    if (method == 'POST' && path.endsWith(':refresh')) {
      return respond(<String, dynamic>{
        'changed': <dynamic>[],
        'unchanged': <dynamic>[],
        'failed': <dynamic>[],
      });
    }
    if (method == 'POST' && path == '/models:set_default') {
      defaultModel = req.uri.queryParameters['model'] ?? defaultModel;
      return respond(<String, dynamic>{'default_model': defaultModel});
    }
    if (method == 'POST' && path == '/providers:fetch_models') {
      return respond(<String, dynamic>{
        'ok': true,
        'models': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'qwen-max'},
          <String, dynamic>{'id': 'qwen-new-plus'},
        ],
      });
    }
    if (method == 'GET' && path == '/catalog/providers') {
      return respond(<String, dynamic>{
        'items': <Map<String, dynamic>>[deepseekCatalog, rejectedCatalog],
      });
    }
    if (method == 'GET' && path.startsWith('/catalog/providers/')) {
      final id = Uri.decodeComponent(
        path.substring('/catalog/providers/'.length),
      );
      return respond(id == 'deepseek' ? deepseekCatalog : rejectedCatalog);
    }
    if (method == 'GET' && path == '/oauth/userinfo') {
      return respond(
        userInfoPayload ??
            <String, dynamic>{
              'kind': 'error',
              'message': 'not signed in',
              'status': 401,
            },
      );
    }
    if (method == 'GET' && path == '/oauth/usage') {
      return respond(usagePayload);
    }
    if (method == 'GET' && path == '/oauth/region') {
      return respond(<String, dynamic>{'region': 'mainland-cn'});
    }
    if (method == 'GET' && path == '/oauth/workspaces') {
      return respond(<String, dynamic>{
        'kind': 'ok',
        'workspaces': <Map<String, dynamic>>[
          <String, dynamic>{
            'kind': 'personal',
            'key': 'p',
            'name': '个人空间',
            'current': true,
            'switchable': true,
            'disabled': false,
          },
          <String, dynamic>{
            'kind': 'business',
            'business_id': 'biz1',
            'key': 'b1',
            'name': 'company',
            'current': false,
            'switchable': true,
            'disabled': false,
          },
        ],
      });
    }
    if (method == 'POST' && path == '/oauth/workspaces/switch') {
      return respond(<String, dynamic>{
        'kind': 'ok',
        'provider': 'managed:kimi-code',
        'target': bodyMap['target'],
      });
    }
    if (method == 'POST' && path == '/oauth/logout') {
      logoutCalls++;
      userInfoPayload = <String, dynamic>{
        'kind': 'error',
        'message': 'signed out',
        'status': 401,
      };
      providers.remove('managed:kimi-code');
      return respond(<String, dynamic>{
        'logged_out': true,
        'provider': 'managed:kimi-code',
      });
    }
    if (method == 'POST' && path == '/oauth/login') {
      loginStartCalls++;
      pendingFlow ??= <String, dynamic>{};
      pendingFlow = <String, dynamic>{
        'flow_id': 'flow-$loginStartCalls',
        'provider': 'managed:kimi-code',
        'status': 'pending',
        'verification_uri': 'https://kimi.com/device',
        'verification_uri_complete': 'https://kimi.com/device?user_code=WXYZ',
        'user_code': 'WXYZ',
        'expires_in': 300,
        'interval': 1,
        'expires_at': DateTime.now()
            .add(const Duration(minutes: 5))
            .toUtc()
            .toIso8601String(),
      };
      return respond(pendingFlow);
    }
    if (method == 'GET' && path == '/oauth/login') {
      return respond(pendingFlow);
    }
    if (method == 'DELETE' && path == '/oauth/login') {
      if (pendingFlow != null) pendingFlow!['status'] = 'cancelled';
      return respond(<String, dynamic>{
        'cancelled': true,
        'status': 'cancelled',
      });
    }
    if (method == 'GET' && path == '/oauth/quota-reset-cards') {
      return respond(<String, dynamic>{
        'kind': 'ok',
        'available_cards': <Map<String, dynamic>>[],
        'history_cards': <Map<String, dynamic>>[],
      });
    }
    return respond(<String, dynamic>{});
  }

  void _upsertProvider(String id, Map<String, dynamic> body) {
    final models = (body['models'] as List? ?? const []).cast<Map>();
    final modelIds = <String>[for (final m in models) m['model'].toString()];
    configModels.removeWhere(
      (k, v) => k.startsWith('$id/') || (v is Map && v['provider'] == id),
    );
    for (final m in models) {
      configModels['$id/${m['model']}'] = <String, dynamic>{
        'provider': id,
        'model': m['model'],
        'max_context_size': m['max_context_size'],
        'display_name': ?m['display_name'],
        if (m['support_efforts'] != null)
          'support_efforts': m['support_efforts'],
      };
    }
    providers[id] = <String, dynamic>{
      'id': id,
      if (body['display_name'] != null &&
          (body['display_name'] as String).isNotEmpty)
        'display_name': body['display_name'],
      'type': body['type'],
      'base_url': body['base_url'],
      'has_api_key':
          body['api_key'] != null && (body['api_key'] as String).isNotEmpty ||
          (id == 'alibaba'),
      'status': 'connected',
      'models': modelIds,
    };
  }
}

void main() {
  late _FakeKimiServer server;
  late FakeHttpClientAdapter adapter;
  late HostApiClient client;

  Future<void> pumpUi(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          instanceAdminApiProvider.overrideWith(
            (ref, hostId) => InstanceAdminApi(client: client, isGateway: true),
          ),
        ],
        child: MaterialApp(theme: KimiTheme.light(), home: home),
      ),
    );
  }

  Future<void> settleBounded(WidgetTester tester, [int rounds = 12]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await settleBounded(tester, 16);
  }

  setUp(() {
    server = _FakeKimiServer();
    adapter = FakeHttpClientAdapter()..fallback = server.handle;
    client = HostApiClient(
      baseUrl: 'http://127.0.0.1:18800',
      httpClientAdapter: adapter,
      retryConfig: const RetryConfig(maxAttempts: 1),
    );
  });

  tearDown(() async {
    client.close(force: true);
  });

  testWidgets('供应商总览：Kimi 订阅内置卡与自定义供应商分离展示并可进入添加页', (tester) async {
    await pumpUi(tester, const ProvidersOverviewPage(hostId: 'h1'));
    await settleBounded(tester, 15);

    expect(find.byKey(const Key('kimi-subscription-card')), findsOneWidget);
    expect(find.text('Kimi 订阅'), findsOneWidget);
    expect(find.text('内置'), findsOneWidget);
    expect(find.text('OAuth'), findsOneWidget);
    expect(find.byKey(const Key('provider-row-alibaba')), findsOneWidget);
    expect(find.text('Alibaba (China)'), findsOneWidget);
    expect(find.text('openai'), findsWidgets);

    await tapAndSettle(tester, find.byKey(const Key('provider-add-button')));
    expect(find.byKey(const Key('provider-source-dropdown')), findsOneWidget);
    // 默认预选 Kimi For Coding 来源并自动填充 Base URL。
    final baseField = tester.widget<TextField>(
      find.byKey(const Key('provider-baseurl-field')),
    );
    expect(baseField.controller?.text, 'https://api.kimi.com/coding/v1');
  });

  testWidgets('添加供应商：models.dev 快速补全、拒绝项不可选、校验缺失 API Key 拦截并成功保存', (
    tester,
  ) async {
    await pumpUi(tester, const ProviderFormPage(hostId: 'h1'));
    await settleBounded(tester, 20);

    await tapAndSettle(
      tester,
      find.byKey(const Key('provider-catalog-quickfill')),
    );
    expect(find.byKey(const Key('models-dev-item-deepseek')), findsOneWidget);
    expect(find.byKey(const Key('models-dev-item-bad-sdk')), findsOneWidget);

    // 不可导入项点击不关闭弹层。
    await tester.tap(find.byKey(const Key('models-dev-item-bad-sdk')));
    await settleBounded(tester, 4);
    expect(find.byKey(const Key('models-dev-list')), findsOneWidget);

    await tapAndSettle(
      tester,
      find.byKey(const Key('models-dev-item-deepseek')),
    );
    expect(find.byKey(const Key('models-dev-list')), findsNothing);
    expect(find.text('DeepSeek'), findsWidgets);
    expect(find.text('deepseek-chat'), findsWidgets);

    // 不填 API Key 直接保存：显示校验错误且不发起创建。
    await tapAndSettle(tester, find.byKey(const Key('provider-form-save')));
    expect(server.createCalls, 0);
    expect(find.text('API Key 不能为空'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('provider-apikey-field')),
      'sk-test-key',
    );
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const Key('provider-form-save')));
    expect(server.createCalls, 1);
    expect(server.providers.containsKey('deepseek'), isTrue);
    final savedModels = (server.providers['deepseek']!['models'] as List)
        .cast<String>();
    expect(savedModels, contains('deepseek-chat'));
  });

  testWidgets('编辑供应商：高级模型配置、拉取模型列表合并、失败保留草稿可重试', (tester) async {
    await pumpUi(
      tester,
      const ProviderFormPage(hostId: 'h1', providerId: 'alibaba'),
    );
    await settleBounded(tester, 15);
    expect(find.byKey(const Key('model-row-card-1')), findsOneWidget);

    // 高级弹窗修改最大输出 Token。
    await tapAndSettle(tester, find.byKey(const Key('model-row-advanced-1')));
    expect(find.byKey(const Key('model-advanced-dialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('model-advanced-max-output')),
      '8192',
    );
    await tester.tap(find.byKey(const Key('model-advanced-confirm')));
    await settleBounded(tester, 12);

    // 拉取模型列表合并新模型（qwen-max 已存在不重复）。
    await tapAndSettle(
      tester,
      find.byKey(const Key('provider-fetch-models-button')),
    );
    expect(find.text('qwen-new-plus'), findsOneWidget);
    expect(server.putCalls, 0);

    // 直接改上下文为小值再保存（拉取的新行上下文已补 256000）。
    await tapAndSettle(tester, find.byKey(const Key('provider-form-save')));
    expect(server.putCalls, 1);
    final savedModels = (server.providers['alibaba']!['models'] as List)
        .cast<String>();
    expect(savedModels, contains('qwen-max'));
    expect(savedModels, contains('qwen-new-plus'));
  });

  testWidgets('多人协同 CAS：后台远端变更不覆盖未保存输入，保存冲突弹窗支持强制覆盖', (tester) async {
    await pumpUi(
      tester,
      const ProviderFormPage(hostId: 'h1', providerId: 'alibaba'),
    );
    await settleBounded(tester, 15);

    // 模拟另一个管理员在远端修改了该供应商。
    server.revCounter += 5;
    server.providers['alibaba']!['display_name'] = '别的管理员改的名字';

    // 本地用户未保存修改了自己的名称。
    await tester.enterText(
      find.byKey(const Key('provider-name-field')),
      '我的本地新名字',
    );
    await tester.pump();

    // 推进时间触发后台轮询：本地未保存文字绝不能被冲掉。
    await tester.pump(const Duration(seconds: 26));
    await settleBounded(tester, 8);
    final nameField = tester.widget<TextField>(
      find.byKey(const Key('provider-name-field')),
    );
    expect(nameField.controller?.text, '我的本地新名字');
    expect(find.byKey(const Key('provider-remote-load')), findsOneWidget);

    // 点保存触发 If-Match 冲突 → 弹出协同冲突对话框。
    await tapAndSettle(tester, find.byKey(const Key('provider-form-save')));
    expect(
      find.byKey(const Key('provider-conflict-overwrite')),
      findsOneWidget,
    );

    await tapAndSettle(
      tester,
      find.byKey(const Key('provider-conflict-overwrite')),
    );
    expect(server.putCalls, 1);
    expect(server.providers['alibaba']!['display_name'], '我的本地新名字');
  });

  testWidgets('弱网加载失败显示重试入口且重试恢复', (tester) async {
    server.failNextProvidersList = true;
    await pumpUi(tester, const ProvidersOverviewPage(hostId: 'h1'));
    await settleBounded(tester, 15);
    expect(
      find.byKey(const Key('admin-inline-error-retry')),
      findsNothing,
    ); // 初始空数据走锁态卡片按钮
    expect(find.byKey(const Key('admin-lock-retry')), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('admin-lock-retry')));
    expect(find.byKey(const Key('provider-row-alibaba')), findsOneWidget);
  });

  testWidgets('非管理员访问返回友好权限锁定态而非报错崩溃', (tester) async {
    server.adminOk = false;
    await pumpUi(tester, const ProvidersOverviewPage(hostId: 'h1'));
    await settleBounded(tester, 12);
    expect(find.text('此页面仅对这台电脑的 Gateway 管理员开放'), findsOneWidget);
    expect(find.byKey(const Key('admin-lock-retry')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Kimi 官方账户：套餐用量条、Kimi/Code 图例、重置卡与退出登录耦合确认', (tester) async {
    await pumpUi(tester, const KimiOfficialAccountPage(hostId: 'h1'));
    await settleBounded(tester, 15);

    expect(find.text('SiiiMio'), findsOneWidget);
    expect(find.text('Max'), findsOneWidget);
    expect(find.text('5 小时限额'), findsOneWidget);
    expect(find.text('已使用 0%'), findsOneWidget);
    expect(find.text('每月限额'), findsOneWidget);
    expect(find.byKey(const Key('kimi-legend-label')), findsOneWidget);
    expect(find.byKey(const Key('code-legend-label')), findsOneWidget);
    expect(find.text('暂无可用重置卡'), findsOneWidget);

    await tapAndSettle(
      tester,
      find.byKey(const Key('kimi-account-logout-button')),
    );
    expect(
      find.text('退出后，这台电脑上的 Kimi 订阅模型将断开，所有使用订阅模型的会话都会受影响。'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('admin-confirm-cancel')));
    await settleBounded(tester, 10);
    expect(server.logoutCalls, 0);

    await tapAndSettle(
      tester,
      find.byKey(const Key('kimi-account-logout-button')),
    );
    await tester.tap(find.byKey(const Key('admin-confirm-accept')));
    await settleBounded(tester, 20);
    expect(server.logoutCalls, 1);
    expect(server.providers.containsKey('managed:kimi-code'), isFalse);
    expect(find.byKey(const Key('kimi-account-login-button')), findsOneWidget);
  });

  testWidgets('OAuth 多管理员：发现他人进行中流程并接续，授权成功自动关闭且同步账户', (tester) async {
    server.userInfoPayload = null;
    server.pendingFlow = <String, dynamic>{
      'flow_id': 'flow-shared',
      'provider': 'managed:kimi-code',
      'status': 'pending',
      'verification_uri': 'https://kimi.com/device',
      'verification_uri_complete': 'https://kimi.com/device?user_code=SHARED',
      'user_code': 'SHARED',
      'expires_in': 300,
      'interval': 2,
      'expires_at': DateTime.now()
          .add(const Duration(minutes: 5))
          .toUtc()
          .toIso8601String(),
    };
    await pumpUi(tester, const KimiOfficialAccountPage(hostId: 'h1'));
    await settleBounded(tester, 15);
    expect(find.byKey(const Key('kimi-shared-login-banner')), findsOneWidget);
    expect(server.loginStartCalls, 0);

    await tapAndSettle(tester, find.byKey(const Key('kimi-join-flow-button')));
    expect(find.byKey(const Key('oauth-user-code')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('oauth-user-code'))).data,
      'SHARED',
    );
    expect(server.loginStartCalls, 0);

    server.userInfoPayload = <String, dynamic>{
      'kind': 'ok',
      'userInfo': <String, dynamic>{
        'userId': 'u1',
        'nickname': 'SiiiMio',
        'userLevelName': 'Max',
      },
    };
    server.pendingFlow!['status'] = 'authenticated';
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await settleBounded(tester, 15);
    expect(find.byKey(const Key('oauth-user-code')), findsNothing);
    expect(find.byKey(const Key('kimi-account-user-name')), findsOneWidget);
    expect(server.loginStartCalls, 0);
  });

  testWidgets('OAuth 设备码登录：未登录账户从头发起并轮询成功', (tester) async {
    server.userInfoPayload = null;
    server.pendingFlow = null;
    await pumpUi(tester, const KimiOfficialAccountPage(hostId: 'h1'));
    await settleBounded(tester, 15);
    await tapAndSettle(
      tester,
      find.byKey(const Key('kimi-account-login-button')),
    );
    expect(server.loginStartCalls, 1);
    expect(
      tester.widget<Text>(find.byKey(const Key('oauth-user-code'))).data,
      'WXYZ',
    );
    server.userInfoPayload = <String, dynamic>{
      'kind': 'ok',
      'userInfo': <String, dynamic>{'userId': 'u1', 'nickname': 'SiiiMio'},
    };
    server.pendingFlow!['status'] = 'authenticated';
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await settleBounded(tester, 15);
    expect(find.byKey(const Key('kimi-account-user-name')), findsOneWidget);
  });

  testWidgets('保存接口 503 失败保留本地草稿并可通过内联重试保存成功', (tester) async {
    await pumpUi(
      tester,
      const ProviderFormPage(hostId: 'h1', providerId: 'alibaba'),
    );
    await settleBounded(tester, 15);
    await tester.enterText(
      find.byKey(const Key('provider-name-field')),
      '断网前编辑的名字',
    );
    await tester.pump();
    server.failNextPut = true;

    await tapAndSettle(tester, find.byKey(const Key('provider-form-save')));
    expect(server.putAttempts, 1);
    expect(server.putCalls, 0);
    expect(find.byKey(const Key('admin-inline-error-retry')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('provider-name-field')))
          .controller
          ?.text,
      '断网前编辑的名字',
    );
    expect(find.byKey(const Key('provider-form-save')), findsOneWidget);

    await tapAndSettle(
      tester,
      find.byKey(const Key('admin-inline-error-retry')),
    );
    expect(server.putAttempts, 2);
    expect(server.putCalls, 1);
    expect(server.providers['alibaba']!['display_name'], '断网前编辑的名字');
  });
}
