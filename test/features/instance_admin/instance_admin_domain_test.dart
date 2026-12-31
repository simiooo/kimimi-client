import 'package:flutter_test/flutter_test.dart';
import 'package:kimi_client/features/instance_admin/domain/kimi_account_models.dart';
import 'package:kimi_client/features/instance_admin/domain/provider_form_models.dart';

void main() {
  group('providerIdFromName 与表单校验边界', () {
    test('名称转 ID 清洗非法字符、去括号并处理重名唯一性', () {
      expect(providerIdFromName('My OpenAI (China)!', <String>{}), 'My OpenAI');
      expect(
        providerIdFromName('My OpenAI (China)!', <String>{'My OpenAI'}),
        'My OpenAI-2',
      );
      expect(providerIdFromName('!!!', <String>{}), 'provider');
      expect(providerIdFromName('---lead', <String>{}), 'lead');
    });

    test('官方对齐的字段校验顺序与边界码', () {
      const baseRow = ModelRowDraft(model: 'm1', maxContextSize: '1048576');
      String? code(ProviderValidationIssue? i) => i?.code;

      expect(
        code(
          validateProviderForm(
            displayName: '  ',
            id: 'p1',
            apiKey: '',
            baseUrl: '',
            models: const [baseRow],
            editing: false,
            requireApiKey: true,
          ),
        ),
        'nameRequired',
      );
      expect(
        code(
          validateProviderForm(
            displayName: 'P',
            id: '-bad',
            apiKey: 'k',
            baseUrl: 'https://a.com/v1',
            models: const [baseRow],
            editing: false,
          ),
        ),
        'idInvalid',
      );
      expect(
        code(
          validateProviderForm(
            displayName: 'P',
            id: 'dup',
            apiKey: 'k',
            baseUrl: 'https://a.com/v1',
            models: const [baseRow],
            editing: false,
            takenIds: {'dup'},
          ),
        ),
        'idDuplicate',
      );
      expect(
        code(
          validateProviderForm(
            displayName: 'P',
            id: 'p1',
            apiKey: '  ',
            baseUrl: 'https://a.com/v1',
            models: const [baseRow],
            editing: false,
            requireApiKey: true,
          ),
        ),
        'apiKeyRequired',
      );
      expect(
        validateProviderForm(
          displayName: 'P',
          id: 'p1',
          apiKey: '',
          baseUrl: 'https://a.com/v1',
          models: const [baseRow],
          editing: true,
          requireApiKey: false,
        ),
        isNull,
      );
      for (final url in ['', 'ftp://a.com', 'https://\${HOST}/v1']) {
        final issue = validateProviderForm(
          displayName: 'P',
          id: 'p1',
          apiKey: 'k',
          baseUrl: url,
          models: const [baseRow],
          editing: true,
        );
        expect(issue, isNotNull, reason: url);
        expect(issue!.code, url.isEmpty ? 'baseUrlRequired' : 'baseUrlInvalid');
      }

      expect(
        code(
          validateProviderForm(
            displayName: 'P',
            id: 'p1',
            apiKey: '',
            baseUrl: 'https://a.com',
            models: const [
              baseRow,
              ModelRowDraft(model: 'm1', maxContextSize: '1024'),
            ],
            editing: true,
          ),
        ),
        'modelDuplicate',
      );
      expect(
        code(
          validateProviderForm(
            displayName: 'P',
            id: 'p1',
            apiKey: '',
            baseUrl: 'https://a.com',
            models: const [ModelRowDraft(model: 'm1', maxContextSize: '0')],
            editing: true,
          ),
        ),
        'contextSizeInvalid',
      );
      expect(
        code(
          validateProviderForm(
            displayName: 'P',
            id: 'p1',
            apiKey: '',
            baseUrl: 'https://a.com',
            models: const [
              ModelRowDraft(
                model: 'm1',
                maxContextSize: '1024',
                maxOutputSize: '-3',
              ),
            ],
            editing: true,
          ),
        ),
        'maxOutputSizeInvalid',
      );
      expect(
        code(
          validateProviderForm(
            displayName: 'P',
            id: 'p1',
            apiKey: '',
            baseUrl: 'https://a.com',
            models: const [],
            editing: true,
          ),
        ),
        'modelRequired',
      );
    });

    test('Base URL 适配、构建报文与 config 模型行解析', () {
      expect(
        adaptBaseUrlForType('https://api.anthropic.com/v1/', 'anthropic'),
        'https://api.anthropic.com',
      );
      expect(
        adaptBaseUrlForType('https://api.openai.com/v1', 'openai'),
        'https://api.openai.com/v1',
      );

      final body = buildCreateProviderBody(
        id: 'my-openai',
        displayName: 'my-openai',
        type: 'openai',
        apiKey: ' sk-key ',
        baseUrl: 'https://a.com/v1',
        models: const [
          ModelRowDraft(
            model: 'm1',
            maxContextSize: '4096',
            maxOutputSize: '1024',
            supportEfforts: ['low', 'high'],
          ),
        ],
        defaultModel: 'not-in-list',
      );
      expect(body.containsKey('display_name'), isFalse);
      expect(body['api_key'], 'sk-key');
      expect(body['models'][0]['max_context_size'], 4096);
      expect(body['models'][0]['max_output_size'], 1024);
      expect(body.containsKey('default_model'), isFalse);

      final editBody = buildReplaceProviderBody(
        id: 'p1',
        displayName: 'p1',
        type: 'openai',
        apiKey: '',
        baseUrl: 'https://a.com/v1',
        models: const [ModelRowDraft(model: 'm1', maxContextSize: '4096')],
      );
      expect(editBody['display_name'], '');
      expect(editBody.containsKey('api_key'), isFalse);

      final rows = providerModelRowsFor('p1', {
        'p1/m-b': {
          'provider': 'p1',
          'model': 'm-b',
          'max_context_size': 200,
          'support_efforts': ['high'],
          'max_output_size': 50,
        },
        'p1/m-a': {'provider': 'p1', 'model': 'm-a', 'maxContextSize': 100},
        'other/m-c': {'provider': 'other', 'model': 'm-c'},
      });
      expect(rows.map((r) => r.model).toList(), ['m-a', 'm-b']);
      expect(rows[0].maxContextSize, '100');
      expect(rows[1].maxOutputSize, '50');
    });

    test('models.dev 目录模型转换与自动补全默认值', () {
      final model = CatalogModelInfo(
        id: 'org/model-x',
        name: 'Model X',
        maxContextSize: 262144,
        capabilities: ['tool_use', 'image_in'],
        reasoning: true,
        maxOutputSize: 8192,
        supportEfforts: ['low', 'high'],
      );
      final match = findCatalogModel([model], 'org/model-x');
      expect(match, isNotNull);
      final filled = applyCatalogDefaults(
        ModelRowDraft.empty().copyWith(model: 'model-x'),
        match!,
        capabilities: true,
      );
      expect(filled.maxContextSize, '262144');
      expect(filled.displayName, isEmpty);
      expect(catalogModelToRow(model).displayName, 'Model X');
      expect(filled.maxOutputSize, '8192');
      expect(filled.capabilities, contains('image_in'));
      expect(filled.capabilities, contains('thinking'));
      expect(normalizeEfforts(['Low, HIGH', '，high ']), ['low', 'high']);
    });
  });

  group('Kimi 官方账户模型与用量格式化', () {
    test('用户信息与用量解析、月度 Kimi/Code 拆分与重置倒计时', () {
      final userRes = KimiUserInfoResult.fromJson({
        'kind': 'ok',
        'userInfo': {
          'userId': 'u1',
          'nickname': 'SiiiMio',
          'userLevelName': 'Max',
          'userLevel': 30,
          'goodsVersion': 2,
        },
      });
      expect(userRes.ok, isTrue);
      expect(userRes.userInfo!.userLevelName, 'Max');

      final usage = KimiUsageResult.fromJson({
        'kind': 'ok',
        'quota': {
          'usages': {
            'limit5h': {'usedRatio': 0.0, 'resetAt': '2026-12-31T20:00:00Z'},
            'monthTotal': {
              'usedRatio': 0.06,
              'resetAt': '2027-01-28T12:00:00Z',
            },
            'monthCode': {'usedRatio': 0.04},
          },
          'extraUsage': {
            'balanceCents': 1234,
            'monthlyChargeLimitEnabled': false,
            'monthlyChargeLimitCents': 0,
            'monthlyUsedCents': 500,
            'currency': 'CNY',
          },
        },
      });
      expect(usage.ok, isTrue);
      expect(usage.rows.map((r) => r.key).toList(), ['limit5h', 'monthTotal']);
      expect(usage.monthlyBreakdown!.codeRatio, closeTo(0.04, 1e-6));
      expect(usage.monthlyBreakdown!.kimiRatio, closeTo(0.02, 1e-6));
      expect(formatKimiMoney(1234, 'CNY'), '¥12.34');

      final now = DateTime.utc(2026, 12, 31, 15, 2, 0);
      expect(
        formatResetCountdown('2026-12-31T20:00:00Z', now, isZh: true),
        '4 小时 58 分钟',
      );
      expect(usagePercent(0.06), 6);

      final free = KimiUsageResult.fromJson({
        'kind': 'error',
        'message': 'free',
        'status': 402,
      });
      expect(free.isFreeAccountError, isTrue);
    });
  });
}
