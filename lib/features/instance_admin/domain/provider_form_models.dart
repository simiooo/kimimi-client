import 'package:kimi_client/l10n/l10n.dart';

const String kManagedKimiProviderId = 'managed:kimi-code';
const String kDefaultFetchedContextSize = '256000';

const List<String> kProviderWireTypes = <String>[
  'kimi',
  'openai',
  'openai_responses',
  'anthropic',
  'google-genai',
  'vertexai',
];

const List<String> kManagedModelCapabilities = <String>[
  'image_in',
  'video_in',
  'dynamically_loaded_tools',
];

final RegExp kProviderIdPattern = RegExp(
  r'^[\p{L}\p{N}][\p{L}\p{N}\-_ ]*$',
  unicode: true,
);

bool isManagedOAuthProviderId(String id, String type) =>
    id == kManagedKimiProviderId && type == 'kimi';

String providerTypeLabel(String type) {
  switch (type) {
    case 'kimi':
      return 'Kimi';
    case 'openai':
      return 'OpenAI';
    case 'openai_responses':
      return 'OpenAI Responses';
    case 'anthropic':
      return 'Anthropic';
    case 'google-genai':
      return 'Google GenAI';
    case 'vertexai':
      return 'Vertex AI';
    default:
      return type;
  }
}

class RegistryRef {
  const RegistryRef({
    required this.id,
    required this.url,
    this.excluded = const <String>[],
  });

  final String id;
  final String url;
  final List<String> excluded;

  String get host {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.host.isNotEmpty) return uri.host;
    return url;
  }

  static RegistryRef? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = (raw['id'] ?? '').toString();
    final url = (raw['url'] ?? '').toString();
    if (id.isEmpty || url.isEmpty) return null;
    final ex = <String>[];
    final rawEx = raw['excluded'];
    if (rawEx is List) {
      for (final e in rawEx) {
        ex.add(e.toString());
      }
    }
    return RegistryRef(
      id: id,
      url: url,
      excluded: List<String>.unmodifiable(ex),
    );
  }
}

class ProviderSummary {
  const ProviderSummary({
    required this.id,
    this.displayName,
    required this.type,
    this.baseUrl,
    this.defaultModel,
    this.apiKeyEnv,
    this.hasApiKey = false,
    this.status = 'unconfigured',
    this.models = const <String>[],
    this.registry,
  });

  final String id;
  final String? displayName;
  final String type;
  final String? baseUrl;
  final String? defaultModel;
  final String? apiKeyEnv;
  final bool hasApiKey;
  final String status;
  final List<String> models;
  final RegistryRef? registry;

  bool get isManagedOAuth => isManagedOAuthProviderId(id, type);

  String get effectiveName {
    final d = displayName?.trim() ?? '';
    if (d.isNotEmpty) return d;
    if (isManagedOAuth) return L10n.current.providerKimiSubscriptionName;
    return id;
  }

  String get providerDefaultBareModel {
    final raw = defaultModel?.trim() ?? '';
    if (raw.isEmpty) return '';
    final idx = raw.indexOf('/');
    return idx >= 0 ? raw.substring(idx + 1) : raw;
  }

  static ProviderSummary fromJson(Map<String, dynamic> raw) {
    final models = <String>[];
    final rawModels = raw['models'];
    if (rawModels is List) {
      for (final m in rawModels) {
        final s = m.toString();
        if (s.isNotEmpty) models.add(s);
      }
    }
    return ProviderSummary(
      id: (raw['id'] ?? '').toString(),
      displayName: (raw['display_name'] ?? raw['displayName'])?.toString(),
      type: (raw['type'] ?? 'openai').toString(),
      baseUrl: (raw['base_url'] ?? raw['baseUrl'])?.toString(),
      defaultModel: (raw['default_model'] ?? raw['defaultModel'])?.toString(),
      apiKeyEnv: (raw['api_key_env'] ?? raw['apiKeyEnv'])?.toString(),
      hasApiKey: (raw['has_api_key'] ?? raw['hasApiKey']) == true,
      status: (raw['status'] ?? 'unconfigured').toString(),
      models: List<String>.unmodifiable(models),
      registry: RegistryRef.fromJson(raw['registry']),
    );
  }
}

class ModelRowDraft {
  const ModelRowDraft({
    required this.model,
    this.maxContextSize = '',
    this.displayName = '',
    this.capabilities = const <String>['tool_use', 'thinking'],
    this.supportEfforts = const <String>[],
    this.offEffort,
    this.adaptiveThinking = true,
    this.protocol,
    this.maxOutputSize = '',
  });

  final String model;
  final String maxContextSize;
  final String displayName;
  final List<String> capabilities;
  final List<String> supportEfforts;
  final String? offEffort;
  final bool? adaptiveThinking;
  final String? protocol;
  final String maxOutputSize;

  static ModelRowDraft empty() => const ModelRowDraft(model: '');

  ModelRowDraft copyWith({
    String? model,
    String? maxContextSize,
    String? displayName,
    List<String>? capabilities,
    List<String>? supportEfforts,
    String? offEffort,
    bool clearOffEffort = false,
    bool? adaptiveThinking,
    String? protocol,
    bool clearProtocol = false,
    String? maxOutputSize,
  }) {
    return ModelRowDraft(
      model: model ?? this.model,
      maxContextSize: maxContextSize ?? this.maxContextSize,
      displayName: displayName ?? this.displayName,
      capabilities: capabilities ?? this.capabilities,
      supportEfforts: supportEfforts ?? this.supportEfforts,
      offEffort: clearOffEffort ? null : (offEffort ?? this.offEffort),
      adaptiveThinking: adaptiveThinking ?? this.adaptiveThinking,
      protocol: clearProtocol ? null : (protocol ?? this.protocol),
      maxOutputSize: maxOutputSize ?? this.maxOutputSize,
    );
  }

  Map<String, dynamic> toRequestJson() {
    final caps = List<String>.from(capabilities);
    if (supportEfforts.isNotEmpty &&
        !caps.contains('thinking') &&
        !caps.contains('always_thinking')) {
      caps.add('thinking');
    }
    final out = <String, dynamic>{
      'model': model.trim(),
      'max_context_size': int.tryParse(maxContextSize.trim()) ?? 0,
    };
    if (displayName.trim().isNotEmpty) {
      out['display_name'] = displayName.trim();
    }
    if (caps.isNotEmpty) out['capabilities'] = caps;
    if (supportEfforts.isNotEmpty) out['support_efforts'] = supportEfforts;
    if (offEffort != null && offEffort!.trim().isNotEmpty) {
      out['off_effort'] = offEffort!.trim();
    }
    if (adaptiveThinking != null) out['adaptive_thinking'] = adaptiveThinking;
    if (protocol != null && protocol!.isNotEmpty) out['protocol'] = protocol;
    final maxOut = int.tryParse(maxOutputSize.trim());
    if (maxOutputSize.trim().isNotEmpty && maxOut != null) {
      out['max_output_size'] = maxOut;
    }
    return out;
  }
}

List<String> _stringList(Object? raw) {
  if (raw is! List) return const <String>[];
  return <String>[
    for (final e in raw)
      if (e.toString().isNotEmpty) e.toString(),
  ];
}

ModelRowDraft modelRowFromConfigEntry(
  Map<String, dynamic> record, {
  String defaultContext = '',
}) {
  String? s(Object? a, Object? b) => (a ?? b)?.toString();
  final rawMaxOut = record['max_output_size'] ?? record['maxOutputSize'];
  final maxOut = rawMaxOut is num
      ? rawMaxOut.toInt().toString()
      : (rawMaxOut?.toString() ?? '');
  final overrides = record['overrides'];
  String display = s(record['display_name'], record['displayName']) ?? '';
  if (overrides is Map && overrides['displayName'] is String) {
    display = overrides['displayName'] as String;
  }
  return ModelRowDraft(
    model: s(record['model'], null) ?? '',
    maxContextSize:
        s(record['max_context_size'], record['maxContextSize']) ??
        defaultContext,
    displayName: display,
    capabilities: _stringList(record['capabilities']),
    supportEfforts: _stringList(
      record['support_efforts'] ?? record['supportEfforts'],
    ),
    offEffort: s(record['off_effort'], record['offEffort']),
    adaptiveThinking:
        (record['adaptive_thinking'] ?? record['adaptiveThinking']) as bool? ??
        true,
    protocol: s(record['protocol'], null),
    maxOutputSize: maxOut,
  );
}

List<ModelRowDraft> providerModelRowsFor(
  String providerId,
  Map<String, dynamic>? configModels, {
  List<String> fallbackModels = const <String>[],
}) {
  final keyed = <String, ModelRowDraft>{};
  if (configModels != null) {
    for (final entry in configModels.entries) {
      final value = entry.value;
      if (value is! Map) continue;
      final record = Map<String, dynamic>.from(value);
      final belongs =
          record['provider'] == providerId ||
          entry.key.startsWith('$providerId/');
      if (!belongs) continue;
      final row = modelRowFromConfigEntry(record);
      if (row.model.isNotEmpty) keyed[entry.key] = row;
    }
  }
  final keys = keyed.keys.toList()..sort();
  if (keys.isNotEmpty) return <ModelRowDraft>[for (final k in keys) keyed[k]!];
  if (fallbackModels.isNotEmpty) {
    return <ModelRowDraft>[
      for (final m in fallbackModels)
        ModelRowDraft(model: m, maxContextSize: kDefaultFetchedContextSize),
    ];
  }
  return const <ModelRowDraft>[];
}

class CatalogModelInfo {
  const CatalogModelInfo({
    required this.id,
    this.name,
    required this.maxContextSize,
    this.capabilities = const <String>[],
    this.reasoning = false,
    this.maxOutputSize,
    this.supportEfforts,
    this.offEffort,
  });

  final String id;
  final String? name;
  final int maxContextSize;
  final List<String> capabilities;
  final bool reasoning;
  final int? maxOutputSize;
  final List<String>? supportEfforts;
  final String? offEffort;

  static CatalogModelInfo fromJson(Map<String, dynamic> raw) {
    final eff = raw['support_efforts'] ?? raw['supportEfforts'];
    final out = raw['max_output_size'] ?? raw['maxOutputSize'];
    return CatalogModelInfo(
      id: (raw['id'] ?? '').toString(),
      name: (raw['name'])?.toString(),
      maxContextSize:
          (raw['max_context_size'] as num?)?.toInt() ??
          (raw['maxContextSize'] as num?)?.toInt() ??
          0,
      capabilities: _stringList(raw['capabilities']),
      reasoning: raw['reasoning'] == true,
      maxOutputSize: out is num ? out.toInt() : null,
      supportEfforts: eff is List ? _stringList(eff) : null,
      offEffort: (raw['off_effort'] ?? raw['offEffort'])?.toString(),
    );
  }
}

class CatalogProviderInfo {
  const CatalogProviderInfo({
    required this.id,
    required this.name,
    this.wireType,
    this.baseUrl,
    this.guessed = false,
    this.needsBaseUrl = false,
    this.rejected = false,
    this.rejectReason,
    this.models = const <CatalogModelInfo>[],
  });

  final String id;
  final String name;
  final String? wireType;
  final String? baseUrl;
  final bool guessed;
  final bool needsBaseUrl;
  final bool rejected;
  final String? rejectReason;
  final List<CatalogModelInfo> models;

  static CatalogProviderInfo fromJson(Map<String, dynamic> raw) {
    final models = <CatalogModelInfo>[];
    final rawModels = raw['models'];
    if (rawModels is List) {
      for (final m in rawModels) {
        if (m is Map) {
          models.add(CatalogModelInfo.fromJson(Map<String, dynamic>.from(m)));
        }
      }
    }
    return CatalogProviderInfo(
      id: (raw['id'] ?? '').toString(),
      name: (raw['name'] ?? raw['id'] ?? '').toString(),
      wireType: raw['wire_type']?.toString(),
      baseUrl: raw['base_url']?.toString(),
      guessed: raw['guessed'] == true,
      needsBaseUrl: raw['needs_base_url'] == true,
      rejected: raw['rejected'] == true,
      rejectReason: raw['reject_reason']?.toString(),
      models: List<CatalogModelInfo>.unmodifiable(models),
    );
  }
}

class FetchModelsResult {
  const FetchModelsResult({
    required this.ok,
    this.models = const <({String id, String? ownedBy})>[],
    this.kind,
    this.status,
    this.detail,
  });

  final bool ok;
  final List<({String id, String? ownedBy})> models;
  final String? kind;
  final int? status;
  final String? detail;

  static FetchModelsResult fromJson(Map<String, dynamic> raw) {
    if (raw['ok'] == true) {
      final list = <({String id, String? ownedBy})>[];
      final items = raw['models'];
      if (items is List) {
        for (final item in items) {
          if (item is Map && item['id'] != null) {
            list.add((
              id: item['id'].toString(),
              ownedBy: item['owned_by']?.toString(),
            ));
          }
        }
      }
      return FetchModelsResult(ok: true, models: list);
    }
    return FetchModelsResult(
      ok: false,
      kind: raw['kind']?.toString() ?? 'request',
      status: (raw['status'] as num?)?.toInt(),
      detail: raw['detail']?.toString(),
    );
  }
}

String uniqueProviderId(String base, Set<String> takenIds) {
  final normalized = base.trim().isEmpty ? 'provider' : base.trim();
  if (!takenIds.contains(normalized)) return normalized;
  var i = 2;
  while (takenIds.contains('$normalized-$i')) {
    i++;
  }
  return '$normalized-$i';
}

String providerIdFromName(String name, Set<String> takenIds) {
  var cleaned = name.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  cleaned = cleaned.replaceAll(
    RegExp(r'[^\p{L}\p{N}\-_ ]+', unicode: true),
    ' ',
  );
  cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  cleaned = cleaned.replaceAll(RegExp(r'^[-_ ]+|[-_ ]+$'), '');
  final base = kProviderIdPattern.hasMatch(cleaned) && cleaned.isNotEmpty
      ? cleaned
      : 'provider';
  return uniqueProviderId(base, takenIds);
}

String adaptBaseUrlForType(String baseUrl, String type) {
  if (type == 'anthropic') {
    return baseUrl.replaceFirst(RegExp(r'/v1/?$'), '');
  }
  return baseUrl;
}

ModelRowDraft catalogModelToRow(CatalogModelInfo model) {
  return ModelRowDraft(
    model: model.id,
    maxContextSize: model.maxContextSize > 0
        ? model.maxContextSize.toString()
        : '',
    displayName: model.name ?? '',
    capabilities: model.capabilities.isNotEmpty
        ? List<String>.unmodifiable(model.capabilities)
        : const <String>['tool_use', 'thinking'],
    supportEfforts: List<String>.unmodifiable(model.supportEfforts ?? const []),
    maxOutputSize: model.maxOutputSize != null ? '${model.maxOutputSize}' : '',
    offEffort: model.offEffort,
  );
}

List<String> normalizeEfforts(Iterable<String> values) {
  final out = <String>[];
  for (final value in values) {
    for (final part in value.split(RegExp(r'[,，]'))) {
      final e = part.trim().toLowerCase();
      if (e.isNotEmpty && !out.contains(e)) out.add(e);
    }
  }
  return out;
}

List<String> setManagedCapabilities(
  List<String> capabilities,
  Set<String> enabled,
) {
  final managed = kManagedModelCapabilities.toSet();
  final next = <String>[
    for (final c in capabilities)
      if (!managed.contains(c) || enabled.contains(c)) c,
  ];
  for (final cap in kManagedModelCapabilities) {
    if (enabled.contains(cap) && !next.contains(cap)) next.add(cap);
  }
  return next;
}

ModelRowDraft applyCatalogDefaults(
  ModelRowDraft row,
  CatalogModelInfo model, {
  bool capabilities = true,
}) {
  var next = row;
  if (next.maxContextSize.trim().isEmpty && model.maxContextSize > 0) {
    next = next.copyWith(maxContextSize: '${model.maxContextSize}');
  }
  if (next.maxOutputSize.trim().isEmpty && model.maxOutputSize != null) {
    next = next.copyWith(maxOutputSize: '${model.maxOutputSize}');
  }
  if (next.supportEfforts.isEmpty && model.supportEfforts != null) {
    next = next.copyWith(supportEfforts: model.supportEfforts);
  }
  if (next.offEffort == null && model.offEffort != null) {
    next = next.copyWith(offEffort: model.offEffort);
  }
  if (capabilities) {
    final declared = model.capabilities.toSet();
    var caps = setManagedCapabilities(next.capabilities, declared);
    if (model.reasoning &&
        !caps.contains('thinking') &&
        !caps.contains('always_thinking')) {
      caps = <String>[...caps, 'thinking'];
    }
    next = next.copyWith(capabilities: caps);
  }
  return next;
}

CatalogModelInfo? findCatalogModel(
  Iterable<CatalogModelInfo> models,
  String id,
) {
  final key = id.trim().toLowerCase();
  if (key.isEmpty) return null;
  for (final m in models) {
    if (m.id.toLowerCase() == key) return m;
  }
  final tail = key.contains('/')
      ? key.substring(key.lastIndexOf('/') + 1)
      : key;
  for (final m in models) {
    final mt = m.id.toLowerCase();
    final mTail = mt.contains('/') ? mt.substring(mt.lastIndexOf('/') + 1) : mt;
    if (mTail == tail) return m;
  }
  return null;
}

class ProviderValidationIssue {
  const ProviderValidationIssue(this.code, {this.rowIndex, this.field});

  final String code;
  final int? rowIndex;
  final String? field;
}

ProviderValidationIssue? validateProviderForm({
  required String displayName,
  required String id,
  required String apiKey,
  required String baseUrl,
  required List<ModelRowDraft> models,
  required bool editing,
  bool requireApiKey = false,
  bool requireBaseUrl = true,
  Set<String> takenIds = const <String>{},
}) {
  if (displayName.trim().isEmpty) {
    return const ProviderValidationIssue('nameRequired');
  }
  if (!editing) {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return const ProviderValidationIssue('idRequired');
    if (!kProviderIdPattern.hasMatch(cleanId)) {
      return const ProviderValidationIssue('idInvalid');
    }
    if (takenIds.contains(cleanId)) {
      return const ProviderValidationIssue('idDuplicate');
    }
  }
  if (requireApiKey && apiKey.trim().isEmpty) {
    return const ProviderValidationIssue('apiKeyRequired');
  }
  if (requireBaseUrl) {
    final url = baseUrl.trim();
    if (url.isEmpty) return const ProviderValidationIssue('baseUrlRequired');
    final uri = Uri.tryParse(url);
    if (url.contains(r'${') ||
        uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return const ProviderValidationIssue('baseUrlInvalid');
    }
  }
  if (models.isEmpty) return const ProviderValidationIssue('modelRequired');
  final seenModels = <String>{};
  for (var i = 0; i < models.length; i++) {
    final row = models[i];
    final modelId = row.model.trim();
    if (modelId.isEmpty) {
      return ProviderValidationIssue(
        'modelRequired',
        rowIndex: i,
        field: 'model',
      );
    }
    if (!seenModels.add(modelId)) {
      return ProviderValidationIssue(
        'modelDuplicate',
        rowIndex: i,
        field: 'model',
      );
    }
    final ctx = row.maxContextSize.trim();
    if (ctx.isEmpty) {
      return ProviderValidationIssue(
        'contextSizeRequired',
        rowIndex: i,
        field: 'context',
      );
    }
    if (!RegExp(r'^\d+$').hasMatch(ctx) || (int.tryParse(ctx) ?? 0) < 1) {
      return ProviderValidationIssue(
        'contextSizeInvalid',
        rowIndex: i,
        field: 'context',
      );
    }
    final outText = row.maxOutputSize.trim();
    if (outText.isNotEmpty &&
        (!RegExp(r'^\d+$').hasMatch(outText) ||
            (int.tryParse(outText) ?? 0) < 1)) {
      return ProviderValidationIssue(
        'maxOutputSizeInvalid',
        rowIndex: i,
        field: 'maxOutput',
      );
    }
  }
  return null;
}

String? validationErrorMessage(
  AppLocalizations l10n,
  ProviderValidationIssue? issue, {
  String? modelId,
}) {
  if (issue == null) return null;
  switch (issue.code) {
    case 'nameRequired':
      return l10n.providerErrorNameRequired;
    case 'idRequired':
      return l10n.providerErrorIdRequired;
    case 'idInvalid':
      return l10n.providerErrorIdInvalid;
    case 'idDuplicate':
      return l10n.providerErrorIdDuplicate;
    case 'apiKeyRequired':
      return l10n.providerErrorApiKeyRequired;
    case 'baseUrlRequired':
      return l10n.providerErrorBaseUrlRequired;
    case 'baseUrlInvalid':
      return l10n.providerErrorBaseUrlInvalid;
    case 'modelRequired':
      return l10n.providerErrorModelRequired;
    case 'modelDuplicate':
      return l10n.providerErrorModelDuplicate(modelId ?? '');
    case 'contextSizeRequired':
      return l10n.providerErrorContextRequired;
    case 'contextSizeInvalid':
      return l10n.providerErrorContextInvalid;
    case 'maxOutputSizeInvalid':
      return l10n.providerErrorMaxOutputInvalid;
    default:
      return l10n.providerErrorGeneric(issue.code);
  }
}

Map<String, dynamic> buildCreateProviderBody({
  required String id,
  required String displayName,
  required String type,
  required String apiKey,
  required String baseUrl,
  required List<ModelRowDraft> models,
  String defaultModel = '',
}) {
  final cleanId = id.trim();
  final cleanName = displayName.trim();
  final cleanKey = apiKey.trim();
  final cleanUrl = adaptBaseUrlForType(baseUrl.trim(), type);
  return <String, dynamic>{
    'id': cleanId,
    if (cleanName.isNotEmpty && cleanName != cleanId) 'display_name': cleanName,
    'type': type,
    if (cleanKey.isNotEmpty) 'api_key': cleanKey,
    if (cleanUrl.isNotEmpty) 'base_url': cleanUrl,
    'models': <Map<String, dynamic>>[for (final r in models) r.toRequestJson()],
    if (defaultModel.trim().isNotEmpty &&
        models.any((m) => m.model.trim() == defaultModel.trim()))
      'default_model': defaultModel.trim(),
  };
}

Map<String, dynamic> buildReplaceProviderBody({
  required String id,
  required String displayName,
  required String type,
  required String apiKey,
  required String baseUrl,
  required List<ModelRowDraft> models,
  String defaultModel = '',
}) {
  final cleanName = displayName.trim();
  final cleanKey = apiKey.trim();
  final cleanUrl = adaptBaseUrlForType(baseUrl.trim(), type);
  return <String, dynamic>{
    if (cleanName.isNotEmpty) 'display_name': cleanName == id ? '' : cleanName,
    'type': type,
    if (cleanKey.isNotEmpty) 'api_key': cleanKey,
    if (cleanUrl.isNotEmpty) 'base_url': cleanUrl,
    'models': <Map<String, dynamic>>[for (final r in models) r.toRequestJson()],
    if (defaultModel.trim().isNotEmpty &&
        models.any((m) => m.model.trim() == defaultModel.trim()))
      'default_model': defaultModel.trim(),
  };
}

class ProviderPreset {
  const ProviderPreset({
    required this.key,
    required this.catalogId,
    required this.catalogIds,
    required this.providerId,
    required this.name,
    required this.descZh,
    required this.descEn,
    required this.tagZh,
    required this.tagEn,
  });

  final String key;
  final String catalogId;
  final List<String> catalogIds;
  final String providerId;
  final String name;
  final String descZh;
  final String descEn;
  final String tagZh;
  final String tagEn;

  bool isZh(AppLocalizations l10n) => l10n.localeName.startsWith('zh');
  String descFor(AppLocalizations l10n) => isZh(l10n) ? descZh : descEn;
  String tagFor(AppLocalizations l10n) => isZh(l10n) ? tagZh : tagEn;
}

const List<ProviderPreset> kProviderPresets = <ProviderPreset>[
  ProviderPreset(
    key: 'kimi-for-coding',
    catalogId: 'kimi-code-plan-cn',
    catalogIds: <String>['kimi-code-plan-cn', 'kimi-for-coding'],
    providerId: 'kimi-for-coding',
    name: 'Kimi For Coding (kimi.com)',
    descZh: 'Coding Plan 订阅，API Key 接入',
    descEn: 'Coding Plan subscription via API Key',
    tagZh: 'Coding Plan',
    tagEn: 'Coding Plan',
  ),
  ProviderPreset(
    key: 'kimi-global',
    catalogId: 'kimi-code-plan-global',
    catalogIds: <String>['kimi-code-plan-global', 'kimi-for-coding-global'],
    providerId: 'kimi-for-coding-global',
    name: 'Kimi For Coding (kimi.ai)',
    descZh: 'Coding Plan 订阅 · kimi.ai',
    descEn: 'Coding Plan subscription · kimi.ai',
    tagZh: 'Coding Plan',
    tagEn: 'Coding Plan',
  ),
  ProviderPreset(
    key: 'zai-intl',
    catalogId: 'zai-coding-plan',
    catalogIds: <String>['zai-coding-plan'],
    providerId: 'zai-coding-plan',
    name: 'Z.ai Coding Plan',
    descZh: 'GLM 系列模型 · Coding Plan · z.ai',
    descEn: 'GLM models · Coding Plan · z.ai',
    tagZh: 'Coding Plan',
    tagEn: 'Coding Plan',
  ),
  ProviderPreset(
    key: 'zai-cn',
    catalogId: 'zhipuai-coding-plan',
    catalogIds: <String>['zhipuai-coding-plan'],
    providerId: 'zhipuai-coding-plan',
    name: 'BigModel Coding Plan',
    descZh: 'GLM 系列模型 · Coding Plan · bigmodel.cn',
    descEn: 'GLM models · Coding Plan · bigmodel.cn',
    tagZh: 'Coding Plan',
    tagEn: 'Coding Plan',
  ),
  ProviderPreset(
    key: 'deepseek',
    catalogId: 'deepseek',
    catalogIds: <String>['deepseek'],
    providerId: 'deepseek',
    name: 'DeepSeek',
    descZh: '深度求索官方 API',
    descEn: 'DeepSeek official API',
    tagZh: '按量 API',
    tagEn: 'Pay as you go',
  ),
  ProviderPreset(
    key: 'minimax-intl',
    catalogId: 'minimax-coding-plan',
    catalogIds: <String>['minimax-coding-plan'],
    providerId: 'minimax-coding-plan',
    name: 'MiniMax Global',
    descZh: 'M 系列模型 · Token Plan · minimax.io',
    descEn: 'M-series models · Token Plan · minimax.io',
    tagZh: 'Token Plan',
    tagEn: 'Token Plan',
  ),
  ProviderPreset(
    key: 'minimax-cn',
    catalogId: 'minimax-cn-coding-plan',
    catalogIds: <String>['minimax-cn-coding-plan'],
    providerId: 'minimax-cn-coding-plan',
    name: 'MiniMax',
    descZh: 'M 系列模型 · Token Plan · minimaxi.com',
    descEn: 'M-series models · Token Plan · minimaxi.com',
    tagZh: 'Token Plan',
    tagEn: 'Token Plan',
  ),
  ProviderPreset(
    key: 'alibaba-intl',
    catalogId: 'alibaba-coding-plan',
    catalogIds: <String>['alibaba-coding-plan'],
    providerId: 'alibaba-coding-plan',
    name: 'Alibaba Coding Plan (alibabacloud.com)',
    descZh: 'Qwen 系列模型 · Coding Plan',
    descEn: 'Qwen models · Coding Plan',
    tagZh: 'Coding Plan',
    tagEn: 'Coding Plan',
  ),
  ProviderPreset(
    key: 'alibaba-cn',
    catalogId: 'alibaba-coding-plan-cn',
    catalogIds: <String>['alibaba-coding-plan-cn'],
    providerId: 'alibaba-coding-plan-cn',
    name: 'Alibaba Coding Plan (aliyun.com)',
    descZh: 'Qwen 系列模型 · Coding Plan',
    descEn: 'Qwen models · Coding Plan',
    tagZh: 'Coding Plan',
    tagEn: 'Coding Plan',
  ),
];

({String type, String baseUrl})? kimiCodingProviderFor(String catalogId) {
  switch (catalogId) {
    case 'kimi-code-plan-cn':
    case 'kimi-for-coding':
      return (type: 'kimi', baseUrl: 'https://api.kimi.com/coding/v1');
    case 'kimi-code-plan-global':
    case 'kimi-for-coding-global':
      return (type: 'kimi', baseUrl: 'https://api.kimi.ai/coding/v1');
    default:
      return null;
  }
}

String catalogRejectReasonLabel(AppLocalizations l10n, String? reason) {
  switch (reason) {
    case 'unknown-explicit-type':
      return l10n.providerCatalogRejectedTag;
    case 'proprietary-sdk':
      return l10n.providerCatalogRejectedTag;
    case 'empty-base-url':
      return l10n.providerCatalogNeedsUrlTag;
    case 'placeholder-base-url':
      return l10n.providerErrorBaseUrlInvalid;
    default:
      return l10n.providerCatalogRejectedTag;
  }
}
