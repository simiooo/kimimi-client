import 'package:dio/dio.dart';
import 'package:kimi_client/core/api/envelope.dart';
import 'package:kimi_client/core/api/exceptions.dart';
import 'package:kimi_client/core/api/host_api_client.dart';
import 'package:kimi_client/features/instance_admin/domain/kimi_account_models.dart';
import 'package:kimi_client/features/instance_admin/domain/provider_form_models.dart';
import 'package:kimi_client/l10n/l10n.dart';

class ProviderDetailSnapshot {
  const ProviderDetailSnapshot({
    required this.provider,
    required this.rev,
    this.configModels = const <String, dynamic>{},
    this.defaultModelAlias,
  });

  final ProviderSummary provider;
  final String? rev;
  final Map<String, dynamic> configModels;
  final String? defaultModelAlias;
}

class InstanceAdminApi {
  InstanceAdminApi({required this.client, required this.isGateway});

  final HostApiClient client;
  final bool isGateway;

  static const String _base = '/api/v1';

  Map<String, dynamic> _dataMap(EnvelopeResponse res) =>
      res.dataMap ?? <String, dynamic>{};

  List<Map<String, dynamic>> _mapList(Object? raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    return <Map<String, dynamic>>[
      for (final item in raw)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  Future<List<ProviderSummary>> listProviders() async {
    final res = await client.get('$_base/providers');
    return <ProviderSummary>[
      for (final m in _mapList(_dataMap(res)['items']))
        ProviderSummary.fromJson(m),
    ];
  }

  Future<ProviderDetailSnapshot> loadProviderSnapshot(String providerId) async {
    final results = await Future.wait(<Future<EnvelopeResponse>>[
      client.get('$_base/providers/${Uri.encodeComponent(providerId)}'),
      client.get('$_base/config'),
    ]);
    final detail = _dataMap(results[0]);
    final cfg = _dataMap(results[1]);
    final modelsRaw = cfg['models'];
    final configModels = <String, dynamic>{};
    if (modelsRaw is Map) {
      for (final e in modelsRaw.entries) {
        configModels[e.key.toString()] = e.value;
      }
    }
    final summary = ProviderSummary.fromJson(detail);
    final revRaw = detail['rev'];
    return ProviderDetailSnapshot(
      provider: summary,
      rev: revRaw is String && revRaw.isNotEmpty ? revRaw : null,
      configModels: Map<String, dynamic>.unmodifiable(configModels),
      defaultModelAlias: cfg['default_model']?.toString(),
    );
  }

  /// 一次拉取供应商列表与 `/config`（模型别名表与默认模型）。
  Future<ProvidersBundle> loadProvidersBundle() async {
    final results = await Future.wait(<Future<EnvelopeResponse>>[
      client.get('$_base/providers'),
      client.get('$_base/config'),
    ]);
    final providers = <ProviderSummary>[
      for (final m in _mapList(_dataMap(results[0])['items']))
        ProviderSummary.fromJson(m),
    ];
    final cfg = _dataMap(results[1]);
    final modelsRaw = cfg['models'];
    final configModels = <String, dynamic>{};
    if (modelsRaw is Map) {
      for (final e in modelsRaw.entries) {
        configModels[e.key.toString()] = e.value;
      }
    }
    return ProvidersBundle(
      providers: List<ProviderSummary>.unmodifiable(providers),
      configModels: Map<String, dynamic>.unmodifiable(configModels),
      defaultModelAlias: cfg['default_model']?.toString(),
      providerDefaults: Map<String, String>.unmodifiable(<String, String>{
        for (final e in providers)
          if (e.defaultModel?.isNotEmpty == true)
            e.id: e.providerDefaultBareModel,
      }),
    );
  }

  Future<void> createProvider(Map<String, dynamic> body) async {
    await client.post('$_base/providers', data: body);
  }

  Future<void> replaceProvider(
    String id,
    Map<String, dynamic> body, {
    String? ifMatch,
  }) async {
    await client.put(
      '$_base/providers/${Uri.encodeComponent(id)}',
      data: body,
      headers: <String, String>{
        if (ifMatch != null && ifMatch.isNotEmpty) 'If-Match': ifMatch,
      },
    );
  }

  Future<void> deleteProvider(String id, {String? ifMatch}) async {
    await client.delete(
      '$_base/providers/${Uri.encodeComponent(id)}',
      headers: <String, String>{
        if (ifMatch != null && ifMatch.isNotEmpty) 'If-Match': ifMatch,
      },
    );
  }

  Future<void> refreshProvider(String id) async {
    await client.post(
      '$_base/providers/${Uri.encodeComponent(id)}:refresh',
      data: const <String, dynamic>{},
    );
  }

  Future<void> refreshAllProviders() async {
    await client.post(
      '$_base/providers:refresh',
      data: const <String, dynamic>{},
    );
  }

  Future<void> importCatalogProvider({
    required String catalogId,
    required String apiKey,
    String? baseUrl,
    String? id,
    String? displayName,
  }) async {
    await client.post(
      '$_base/providers:import_catalog',
      data: <String, dynamic>{
        'catalog_id': catalogId,
        if (apiKey.isNotEmpty) 'api_key': apiKey,
        if (baseUrl != null && baseUrl.trim().isNotEmpty)
          'base_url': baseUrl.trim(),
        if (id != null && id.isNotEmpty) 'id': id,
        'display_name': ?displayName,
      },
    );
  }

  Future<int> importRegistry({required String url, String? apiKey}) async {
    final res = await client.post(
      '$_base/providers:import_registry',
      data: <String, dynamic>{
        'url': url.trim(),
        if (apiKey != null && apiKey.trim().isNotEmpty)
          'api_key': apiKey.trim(),
      },
    );
    final items = _dataMap(res)['providers'];
    return items is List ? items.length : 0;
  }

  Future<FetchModelsResult> fetchProviderModels({
    required String type,
    required String baseUrl,
    String apiKey = '',
    String? providerId,
  }) async {
    final res = await client.post(
      '$_base/providers:fetch_models',
      data: <String, dynamic>{
        'type': type,
        'base_url': baseUrl.trim(),
        if (apiKey.trim().isNotEmpty) 'api_key': apiKey.trim(),
        if (providerId != null && providerId.isNotEmpty)
          'provider_id': providerId,
      },
    );
    return FetchModelsResult.fromJson(_dataMap(res));
  }

  Future<void> setDefaultModel(String alias) async {
    final clean = alias.trim();
    if (clean.isEmpty) return;
    if (isGateway) {
      await client.post(
        '$_base/models:set_default',
        queryParameters: <String, dynamic>{'model': clean},
        data: const <String, dynamic>{},
      );
    } else {
      await client.post(
        '$_base/models/${Uri.encodeComponent(clean)}:set_default',
        data: const <String, dynamic>{},
      );
    }
  }

  Future<List<CatalogProviderInfo>> listCatalogProviders() async {
    final res = await client.get('$_base/catalog/providers');
    return <CatalogProviderInfo>[
      for (final m in _mapList(_dataMap(res)['items']))
        CatalogProviderInfo.fromJson(m),
    ];
  }

  Future<CatalogProviderInfo> getCatalogProvider(String catalogId) async {
    final res = await client.get(
      '$_base/catalog/providers/${Uri.encodeComponent(catalogId)}',
    );
    return CatalogProviderInfo.fromJson(_dataMap(res));
  }

  // -------------------------------------------------------------------------
  // Kimi 官方账户（OAuth 托管）
  // -------------------------------------------------------------------------

  Future<KimiUserInfoResult> oauthUserInfo() async {
    final res = await client.get('$_base/oauth/userinfo');
    return KimiUserInfoResult.fromJson(_dataMap(res));
  }

  Future<KimiUsageResult> oauthUsage() async {
    final res = await client.get('$_base/oauth/usage');
    return KimiUsageResult.fromJson(_dataMap(res));
  }

  Future<String> oauthRegion() async {
    try {
      final res = await client.get('$_base/oauth/region');
      return _dataMap(res)['region']?.toString() ?? 'mainland-cn';
    } catch (_) {
      return 'mainland-cn';
    }
  }

  Future<List<KimiWorkspaceItem>> oauthWorkspaces() async {
    final res = await client.get('$_base/oauth/workspaces');
    final data = _dataMap(res);
    if (data['kind'] != 'ok' || data['workspaces'] is! List) {
      return const <KimiWorkspaceItem>[];
    }
    return <KimiWorkspaceItem>[
      for (final m in _mapList(data['workspaces']))
        KimiWorkspaceItem.fromJson(m),
    ];
  }

  Future<String?> oauthSwitchWorkspace(Map<String, dynamic> target) async {
    final res = await client.post(
      '$_base/oauth/workspaces/switch',
      data: <String, dynamic>{'target': target},
    );
    final data = _dataMap(res);
    if (data['kind'] == 'ok') return null;
    return data['message']?.toString() ?? 'switch failed';
  }

  Future<OAuthFlowInfo?> oauthLoginStart({
    String? region,
    bool force = false,
  }) async {
    final res = await client.post(
      '$_base/oauth/login',
      data: <String, dynamic>{
        if (region != null && region.isNotEmpty) 'region': region,
        if (force) 'force': true,
      },
    );
    return OAuthFlowInfo.fromJson(res.dataMap?['data'] ?? res.data);
  }

  Future<OAuthFlowInfo?> oauthLoginPoll() async {
    final res = await client.get('$_base/oauth/login');
    final data = res.dataMap?['data'] ?? res.data;
    return OAuthFlowInfo.fromJson(data);
  }

  Future<void> oauthLoginCancel() async {
    await client.delete('$_base/oauth/login');
  }

  Future<void> oauthLogout() async {
    await client.post('$_base/oauth/logout', data: const <String, dynamic>{});
  }

  Future<QuotaResetCardsResult> quotaResetCards() async {
    final res = await client.get(
      '$_base/oauth/quota-reset-cards',
      queryParameters: <String, dynamic>{
        'language': L10n.current.localeName.startsWith('zh')
            ? 'zh-CN'
            : 'en-US',
        'page_size': 50,
      },
    );
    return QuotaResetCardsResult.fromJson(_dataMap(res));
  }

  Future<QuotaResetUseResult> useQuotaResetCard(String cardId) async {
    final res = await client.post(
      '$_base/oauth/quota-reset-cards/${Uri.encodeComponent(cardId)}/use',
      queryParameters: <String, dynamic>{
        'language': L10n.current.localeName.startsWith('zh')
            ? 'zh-CN'
            : 'en-US',
      },
      data: const <String, dynamic>{},
    );
    return QuotaResetUseResult.fromJson(_dataMap(res));
  }
}

class ProvidersBundle {
  const ProvidersBundle({
    required this.providers,
    required this.configModels,
    this.defaultModelAlias,
    this.providerDefaults = const <String, String>{},
  });

  final List<ProviderSummary> providers;
  final Map<String, dynamic> configModels;
  final String? defaultModelAlias;
  final Map<String, String> providerDefaults;
}

bool isAdminForbiddenError(Object error) {
  if (error is! GatewayApiException) return false;
  if (error.reason == 'ADMIN_REQUIRED') return true;
  if (error.code == 42010) return true;
  if (error.httpStatus == 403 && (error.code == 40101 || error.code == 40300)) {
    return true;
  }
  return false;
}

bool isProviderConflictError(Object error) {
  if (error is! GatewayApiException) return false;
  if (error.reason == 'PROVIDER_CONFLICT') return true;
  if (error.code == 42003 && error.httpStatus == 409) return true;
  return false;
}

bool isGatewayAuthError(Object error) {
  if (error is! GatewayApiException) return false;
  return error.httpStatus == 401 || error.code == 40100 || error.code == 40101;
}

String cleanErrorText(String raw) {
  var text = raw.trim();
  if (text.startsWith('Exception: ')) text = text.substring(11).trim();
  if (text.length > 160) text = '${text.substring(0, 160)}…';
  return text;
}

String friendlyInstanceAdminError(AppLocalizations l10n, Object error) {
  if (isProviderConflictError(error)) return l10n.providerErrorConflictTitle;
  if (isAdminForbiddenError(error)) return l10n.providerAdminOnlyHint;
  if (isGatewayAuthError(error)) return l10n.providerErrorAuthRequired;
  if (error is GatewayApiException) {
    if (error.code == 40921) return l10n.providerErrorAlreadyExists;
    if (error.code == 40412) return l10n.providerErrorNotFound;
    if (error.code == 40003) return l10n.providerErrorManagedOauth;
    if (error.code == 50004) return l10n.providerErrorCatalogUnavailable;
    if (error.isTransientNetworkFailure) return l10n.providerErrorNetwork;
    final msg = error.msg.trim();
    if (error.code == 40001) {
      if (msg.contains('duplicate model')) {
        final idx = msg.indexOf(':');
        final model = idx >= 0 ? msg.substring(idx + 1).trim() : '';
        return l10n.providerErrorModelDuplicate(model);
      }
      if (msg.contains('base_url') &&
          (msg.contains('placeholder') || msg.contains('environment'))) {
        return l10n.providerErrorBaseUrlInvalid;
      }
      if (msg.contains('default_model')) return l10n.providerErrorModelRequired;
    }
    final clean = cleanErrorText(msg.isEmpty ? error.reason ?? '' : msg);
    return clean.isEmpty
        ? l10n.providerErrorGeneric('${error.code}')
        : l10n.providerErrorGeneric(clean);
  }
  if (error is DioException ||
      error.toString().contains('SocketException') ||
      error.toString().contains('TimeoutException')) {
    return l10n.providerErrorNetwork;
  }
  return l10n.providerErrorGeneric(cleanErrorText(error.toString()));
}

String fetchModelsErrorMessage(
  AppLocalizations l10n,
  FetchModelsResult result,
) {
  switch (result.kind) {
    case 'auth':
      return l10n.providerFetchModelsAuth;
    case 'not_found':
      return l10n.providerFetchModelsNotFound;
    case 'network':
      return l10n.providerFetchModelsNetwork;
    case 'timeout':
      return l10n.providerFetchModelsTimeout;
    case 'parse':
      return l10n.providerFetchModelsParse;
    case 'too_large':
      return l10n.providerFetchModelsTooLarge;
    case 'http':
      return result.status != null
          ? l10n.providerFetchModelsHttp(result.status!)
          : l10n.providerFetchModelsRequest;
    default:
      return l10n.providerFetchModelsRequest;
  }
}
