import 'package:flutter/foundation.dart';

/// 预览渲染类别（与 Gateway `PreviewKind` 枚举对齐）。
///
/// 旧客户端遇到未知 kind 不抛异常，统一落到 [PreviewKind.unknown] 走
/// 不支持占位卡；这样未来 Gateway 新增 office/cad/pdf 或全新类型都不会
/// 让客户端崩溃。
enum PreviewKind {
  markdown('markdown'),
  image('image'),
  source('source'),
  officeDoc('office_doc'),
  officeSheet('office_sheet'),
  officeSlide('office_slide'),
  cadDrawing('cad_drawing'),
  pdf('pdf'),
  unknown('unknown');

  const PreviewKind(this.wireName);

  final String wireName;

  static PreviewKind fromWire(Object? raw) {
    final value = raw is String ? raw.trim() : '';
    for (final kind in PreviewKind.values) {
      if (kind != PreviewKind.unknown && kind.wireName == value) return kind;
    }
    return PreviewKind.unknown;
  }

  bool get isOffice =>
      this == PreviewKind.officeDoc ||
      this == PreviewKind.officeSheet ||
      this == PreviewKind.officeSlide;

  bool get isReserved =>
      isOffice ||
      this == PreviewKind.cadDrawing ||
      this == PreviewKind.pdf ||
      this == PreviewKind.unknown;
}

/// 未知 kind 的语义别名，便于外部代码按设计文档命名引用。
// ignore: constant_identifier_names
const PreviewKind PreviewKindUnknown = PreviewKind.unknown;

/// 预览来源判别联合（与 Gateway `PreviewSource.kind` 对齐）。
enum PreviewSourceKind {
  sessionPath('session_path'),
  workspaceAbsPath('workspace_abs_path'),
  fileId('file_id'),
  fileHistory('file_history'),
  externalUrl('external_url'),
  unknown('unknown');

  const PreviewSourceKind(this.wireName);

  final String wireName;

  static PreviewSourceKind fromWire(Object? raw) {
    final value = raw is String ? raw.trim() : '';
    for (final kind in PreviewSourceKind.values) {
      if (kind != PreviewSourceKind.unknown && kind.wireName == value) {
        return kind;
      }
    }
    return PreviewSourceKind.unknown;
  }
}

enum PreviewSuggestedAction {
  download('download'),
  openExternal('open_external'),
  retry('retry'),
  unknown('unknown');

  const PreviewSuggestedAction(this.wireName);

  final String wireName;

  static PreviewSuggestedAction? fromWire(Object? raw) {
    if (raw is! String) return null;
    final value = raw.trim();
    if (value.isEmpty) return null;
    for (final action in PreviewSuggestedAction.values) {
      if (action != PreviewSuggestedAction.unknown &&
          action.wireName == value) {
        return action;
      }
    }
    return PreviewSuggestedAction.unknown;
  }
}

enum PreviewConversionState {
  queued('queued'),
  converting('converting'),
  ready('ready'),
  failed('failed'),
  unknown('unknown');

  const PreviewConversionState(this.wireName);

  final String wireName;

  static PreviewConversionState fromWire(Object? raw) {
    final value = raw is String ? raw.trim() : '';
    for (final state in PreviewConversionState.values) {
      if (state != PreviewConversionState.unknown && state.wireName == value) {
        return state;
      }
    }
    return PreviewConversionState.unknown;
  }
}

const Object _sentinel = Object();

Map<String, dynamic>? _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return null;
}

String? _asString(Object? raw) {
  if (raw == null) return null;
  if (raw is String) return raw;
  return raw.toString();
}

int? _asInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

double? _asDouble(Object? raw) {
  if (raw is double) return raw;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim());
  return null;
}

bool? _asBool(Object? raw) {
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  if (raw is String) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
  }
  return null;
}

List<String>? _asStringList(Object? raw) {
  if (raw is! List) return null;
  return <String>[
    for (final item in raw)
      if (item != null) item.toString(),
  ];
}

List<Map<String, dynamic>>? _asMapList(Object? raw) {
  if (raw is! List) return null;
  final result = <Map<String, dynamic>>[];
  for (final item in raw) {
    final map = _asMap(item);
    if (map != null) result.add(map);
  }
  return result;
}

@immutable
class PreviewSourceModel {
  const PreviewSourceModel({
    required this.kind,
    this.sessionId,
    this.workspaceId,
    this.path,
    this.fileId,
    this.name,
    this.mime,
    this.turnNumber,
    this.phase,
    this.url,
    this.rawKind,
  });

  factory PreviewSourceModel.fromJson(Map<String, dynamic> json) {
    final rawKind = _asString(json['kind']);
    return PreviewSourceModel(
      kind: PreviewSourceKind.fromWire(rawKind),
      sessionId: _asString(json['session_id']),
      workspaceId: _asString(json['workspace_id']),
      path: _asString(json['path']),
      fileId: _asString(json['file_id']),
      name: _asString(json['name']),
      mime: _asString(json['mime']),
      turnNumber: _asInt(json['turn_number']),
      phase: _asString(json['phase']),
      url: _asString(json['url']),
      rawKind: rawKind,
    );
  }

  final PreviewSourceKind kind;
  final String? sessionId;
  final String? workspaceId;
  final String? path;
  final String? fileId;
  final String? name;
  final String? mime;
  final int? turnNumber;
  final String? phase;
  final String? url;
  final String? rawKind;

  String get kindWireName => kind == PreviewSourceKind.unknown
      ? (rawKind ?? 'unknown')
      : kind.wireName;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'kind': kindWireName,
      if (sessionId != null) 'session_id': sessionId,
      if (workspaceId != null) 'workspace_id': workspaceId,
      if (path != null) 'path': path,
      if (fileId != null) 'file_id': fileId,
      if (name != null) 'name': name,
      if (mime != null) 'mime': mime,
      if (turnNumber != null) 'turn_number': turnNumber,
      if (phase != null) 'phase': phase,
      if (url != null) 'url': url,
    };
  }

  PreviewSourceModel copyWith({
    PreviewSourceKind? kind,
    String? sessionId,
    String? workspaceId,
    String? path,
    String? fileId,
    String? name,
    String? mime,
    int? turnNumber,
    String? phase,
    String? url,
    String? rawKind,
  }) {
    return PreviewSourceModel(
      kind: kind ?? this.kind,
      sessionId: sessionId ?? this.sessionId,
      workspaceId: workspaceId ?? this.workspaceId,
      path: path ?? this.path,
      fileId: fileId ?? this.fileId,
      name: name ?? this.name,
      mime: mime ?? this.mime,
      turnNumber: turnNumber ?? this.turnNumber,
      phase: phase ?? this.phase,
      url: url ?? this.url,
      rawKind: rawKind ?? this.rawKind,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PreviewSourceModel &&
        other.kind == kind &&
        other.sessionId == sessionId &&
        other.workspaceId == workspaceId &&
        other.path == path &&
        other.fileId == fileId &&
        other.name == name &&
        other.mime == mime &&
        other.turnNumber == turnNumber &&
        other.phase == phase &&
        other.url == url &&
        other.rawKind == rawKind;
  }

  @override
  int get hashCode => Object.hash(
    kind,
    sessionId,
    workspaceId,
    path,
    fileId,
    name,
    mime,
    turnNumber,
    phase,
    url,
    rawKind,
  );

  @override
  String toString() =>
      'PreviewSourceModel(kind: $kindWireName, path: $path, name: $name)';
}

@immutable
class PreviewClientCapsModel {
  const PreviewClientCapsModel({
    this.supportedKinds = const <String>['markdown', 'image', 'source'],
    this.devicePixelRatio,
  });

  factory PreviewClientCapsModel.fromJson(Map<String, dynamic> json) {
    return PreviewClientCapsModel(
      supportedKinds:
          _asStringList(json['supported_kinds']) ??
          const <String>['markdown', 'image', 'source'],
      devicePixelRatio: _asDouble(json['device_pixel_ratio']),
    );
  }

  final List<String> supportedKinds;
  final double? devicePixelRatio;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'supported_kinds': supportedKinds,
      if (devicePixelRatio != null) 'device_pixel_ratio': devicePixelRatio,
    };
  }
}

@immutable
class PreviewTargetModel {
  const PreviewTargetModel({
    required this.kind,
    required this.source,
    this.line,
    this.urlSuffix,
    this.clientCaps,
    this.rawKind,
  });

  factory PreviewTargetModel.fromJson(Map<String, dynamic> json) {
    final rawKind = _asString(json['kind']);
    final sourceMap = _asMap(json['source']) ?? const <String, dynamic>{};
    final capsMap = _asMap(json['client_caps']);
    final line = _asInt(json['line']);
    return PreviewTargetModel(
      kind: PreviewKind.fromWire(rawKind),
      source: PreviewSourceModel.fromJson(sourceMap),
      line: line != null && line > 0 ? line : null,
      urlSuffix: _asString(json['url_suffix']),
      clientCaps: capsMap == null
          ? null
          : PreviewClientCapsModel.fromJson(capsMap),
      rawKind: rawKind,
    );
  }

  final PreviewKind kind;
  final PreviewSourceModel source;
  final int? line;
  final String? urlSuffix;
  final PreviewClientCapsModel? clientCaps;
  final String? rawKind;

  String get kindWireName =>
      kind == PreviewKind.unknown ? (rawKind ?? 'unknown') : kind.wireName;

  /// 用于标签页去重/缓存键的规范标识（忽略 line）。
  String get tabKey {
    final s = source;
    return <String>[
      kindWireName,
      s.kindWireName,
      s.sessionId ?? '',
      s.workspaceId ?? '',
      s.path ?? '',
      s.fileId ?? '',
      s.turnNumber?.toString() ?? '',
      s.phase ?? '',
      s.url ?? '',
    ].join('|');
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'kind': kindWireName,
      'source': source.toJson(),
      if (line != null) 'line': line,
      if (urlSuffix != null) 'url_suffix': urlSuffix,
      if (clientCaps != null) 'client_caps': clientCaps!.toJson(),
    };
  }

  PreviewTargetModel copyWith({
    PreviewKind? kind,
    PreviewSourceModel? source,
    Object? line = _sentinel,
    Object? urlSuffix = _sentinel,
    PreviewClientCapsModel? clientCaps,
    String? rawKind,
  }) {
    return PreviewTargetModel(
      kind: kind ?? this.kind,
      source: source ?? this.source,
      line: identical(line, _sentinel) ? this.line : line as int?,
      urlSuffix: identical(urlSuffix, _sentinel)
          ? this.urlSuffix
          : urlSuffix as String?,
      clientCaps: clientCaps ?? this.clientCaps,
      rawKind: rawKind ?? this.rawKind,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PreviewTargetModel &&
        other.kind == kind &&
        other.source == source &&
        other.line == line &&
        other.urlSuffix == urlSuffix &&
        other.rawKind == rawKind &&
        other.clientCaps?.devicePixelRatio == clientCaps?.devicePixelRatio &&
        listEquals(
          other.clientCaps?.supportedKinds,
          clientCaps?.supportedKinds,
        );
  }

  @override
  int get hashCode => Object.hash(
    kind,
    source,
    line,
    urlSuffix,
    rawKind,
    clientCaps?.devicePixelRatio,
    Object.hashAll(clientCaps?.supportedKinds ?? const <String>[]),
  );
}

@immutable
class PreviewArtifactUrlModel {
  const PreviewArtifactUrlModel({
    this.url,
    this.thumbUrl,
    this.mime,
    this.etag,
    this.size,
    this.width,
    this.height,
  });

  factory PreviewArtifactUrlModel.fromJson(Map<String, dynamic> json) {
    return PreviewArtifactUrlModel(
      url: _asString(json['url']),
      thumbUrl: _asString(json['thumb_url']),
      mime: _asString(json['mime']),
      etag: _asString(json['etag']),
      size: _asInt(json['size']),
      width: _asInt(json['width']),
      height: _asInt(json['height']),
    );
  }

  final String? url;
  final String? thumbUrl;
  final String? mime;
  final String? etag;
  final int? size;
  final int? width;
  final int? height;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (url != null) 'url': url,
      if (thumbUrl != null) 'thumb_url': thumbUrl,
      if (mime != null) 'mime': mime,
      if (etag != null) 'etag': etag,
      if (size != null) 'size': size,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
    };
  }
}

@immutable
class PreviewTextArtifactModel {
  const PreviewTextArtifactModel({
    this.url,
    this.chunkSize,
    this.totalBytes,
    this.etag,
  });

  factory PreviewTextArtifactModel.fromJson(Map<String, dynamic> json) {
    return PreviewTextArtifactModel(
      url: _asString(json['url']),
      chunkSize: _asInt(json['chunk_size']),
      totalBytes: _asInt(json['total_bytes']),
      etag: _asString(json['etag']),
    );
  }

  final String? url;
  final int? chunkSize;
  final int? totalBytes;
  final String? etag;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (url != null) 'url': url,
      if (chunkSize != null) 'chunk_size': chunkSize,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (etag != null) 'etag': etag,
    };
  }
}

@immutable
class PreviewPageItemModel {
  const PreviewPageItemModel({
    this.page,
    this.width,
    this.height,
    this.thumbUrl,
    this.imageUrl,
    this.svgUrl,
  });

  factory PreviewPageItemModel.fromJson(Map<String, dynamic> json) {
    return PreviewPageItemModel(
      page: _asInt(json['page']),
      width: _asInt(json['width']),
      height: _asInt(json['height']),
      thumbUrl: _asString(json['thumb_url']),
      imageUrl: _asString(json['image_url']),
      svgUrl: _asString(json['svg_url']),
    );
  }

  final int? page;
  final int? width;
  final int? height;
  final String? thumbUrl;
  final String? imageUrl;
  final String? svgUrl;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (page != null) 'page': page,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (thumbUrl != null) 'thumb_url': thumbUrl,
      if (imageUrl != null) 'image_url': imageUrl,
      if (svgUrl != null) 'svg_url': svgUrl,
    };
  }
}

@immutable
class PreviewPagesModel {
  const PreviewPagesModel({
    this.count,
    this.items = const <PreviewPageItemModel>[],
  });

  factory PreviewPagesModel.fromJson(Map<String, dynamic> json) {
    final rawItems =
        _asMapList(json['items']) ?? const <Map<String, dynamic>>[];
    return PreviewPagesModel(
      count: _asInt(json['count']),
      items: <PreviewPageItemModel>[
        for (final item in rawItems) PreviewPageItemModel.fromJson(item),
      ],
    );
  }

  final int? count;
  final List<PreviewPageItemModel> items;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (count != null) 'count': count,
      'items': <Map<String, dynamic>>[for (final item in items) item.toJson()],
    };
  }
}

@immutable
class PreviewTilesModel {
  const PreviewTilesModel({this.maxZoom, this.tileSize, this.urlTemplate});

  factory PreviewTilesModel.fromJson(Map<String, dynamic> json) {
    return PreviewTilesModel(
      maxZoom: _asInt(json['max_zoom']),
      tileSize: _asInt(json['tile_size']),
      urlTemplate: _asString(json['url_template']),
    );
  }

  final int? maxZoom;
  final int? tileSize;
  final String? urlTemplate;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (maxZoom != null) 'max_zoom': maxZoom,
      if (tileSize != null) 'tile_size': tileSize,
      if (urlTemplate != null) 'url_template': urlTemplate,
    };
  }
}

@immutable
class PreviewLayerModel {
  const PreviewLayerModel({
    required this.id,
    this.name,
    this.visible = true,
    this.color,
  });

  factory PreviewLayerModel.fromJson(Map<String, dynamic> json) {
    return PreviewLayerModel(
      id: _asString(json['id']) ?? '',
      name: _asString(json['name']),
      visible: _asBool(json['visible']) ?? true,
      color: _asString(json['color']),
    );
  }

  final String id;
  final String? name;
  final bool visible;
  final String? color;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      if (name != null) 'name': name,
      'visible': visible,
      if (color != null) 'color': color,
    };
  }
}

@immutable
class PreviewArtifactsModel {
  const PreviewArtifactsModel({
    this.text,
    this.imagePreview,
    this.imageOriginal,
    this.download,
    this.pages,
    this.tiles,
    this.layers = const <PreviewLayerModel>[],
  });

  factory PreviewArtifactsModel.fromJson(Map<String, dynamic> json) {
    return PreviewArtifactsModel(
      text: _parseMap(json['text'], PreviewTextArtifactModel.fromJson),
      imagePreview: _parseMap(
        json['image_preview'],
        PreviewArtifactUrlModel.fromJson,
      ),
      imageOriginal: _parseMap(
        json['image_original'],
        PreviewArtifactUrlModel.fromJson,
      ),
      download: _parseMap(json['download'], PreviewArtifactUrlModel.fromJson),
      pages: _parseMap(json['pages'], PreviewPagesModel.fromJson),
      tiles: _parseMap(json['tiles'], PreviewTilesModel.fromJson),
      layers: <PreviewLayerModel>[
        for (final raw
            in _asMapList(json['layers']) ?? const <Map<String, dynamic>>[])
          PreviewLayerModel.fromJson(raw),
      ],
    );
  }

  final PreviewTextArtifactModel? text;
  final PreviewArtifactUrlModel? imagePreview;
  final PreviewArtifactUrlModel? imageOriginal;
  final PreviewArtifactUrlModel? download;
  final PreviewPagesModel? pages;
  final PreviewTilesModel? tiles;
  final List<PreviewLayerModel> layers;

  PreviewArtifactUrlModel? get primaryImage => imagePreview ?? imageOriginal;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (text != null) 'text': text!.toJson(),
      if (imagePreview != null) 'image_preview': imagePreview!.toJson(),
      if (imageOriginal != null) 'image_original': imageOriginal!.toJson(),
      if (download != null) 'download': download!.toJson(),
      if (pages != null) 'pages': pages!.toJson(),
      if (tiles != null) 'tiles': tiles!.toJson(),
      if (layers.isNotEmpty)
        'layers': <Map<String, dynamic>>[
          for (final layer in layers) layer.toJson(),
        ],
    };
  }
}

T? _parseMap<T>(Object? raw, T Function(Map<String, dynamic>) parser) {
  final map = _asMap(raw);
  if (map == null) return null;
  return parser(map);
}

@immutable
class PreviewLimitsModel {
  const PreviewLimitsModel({
    this.loadedBytesCap,
    this.totalBytes,
    this.truncatedByCap = false,
    this.highlightEnabled = true,
    this.maxLineChars = 2000,
  });

  factory PreviewLimitsModel.fromJson(Map<String, dynamic> json) {
    return PreviewLimitsModel(
      loadedBytesCap: _asInt(json['loaded_bytes_cap']),
      totalBytes: _asInt(json['total_bytes']),
      truncatedByCap: _asBool(json['truncated_by_cap']) ?? false,
      highlightEnabled: _asBool(json['highlight_enabled']) ?? true,
      maxLineChars: _asInt(json['max_line_chars']) ?? 2000,
    );
  }

  final int? loadedBytesCap;
  final int? totalBytes;
  final bool truncatedByCap;
  final bool highlightEnabled;
  final int maxLineChars;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (loadedBytesCap != null) 'loaded_bytes_cap': loadedBytesCap,
      if (totalBytes != null) 'total_bytes': totalBytes,
      'truncated_by_cap': truncatedByCap,
      'highlight_enabled': highlightEnabled,
      'max_line_chars': maxLineChars,
    };
  }
}

@immutable
class PreviewUnsupportedModel {
  const PreviewUnsupportedModel({
    this.code,
    this.message,
    this.suggestedAction,
  });

  factory PreviewUnsupportedModel.fromJson(Map<String, dynamic> json) {
    return PreviewUnsupportedModel(
      code: _asString(json['code']),
      message: _asString(json['message']),
      suggestedAction: PreviewSuggestedAction.fromWire(
        json['suggested_action'],
      ),
    );
  }

  final String? code;
  final String? message;
  final PreviewSuggestedAction? suggestedAction;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (code != null) 'code': code,
      if (message != null) 'message': message,
      if (suggestedAction != null &&
          suggestedAction != PreviewSuggestedAction.unknown)
        'suggested_action': suggestedAction!.wireName,
    };
  }
}

@immutable
class PreviewConversionErrorModel {
  const PreviewConversionErrorModel({this.code, this.message});

  factory PreviewConversionErrorModel.fromJson(Map<String, dynamic> json) {
    return PreviewConversionErrorModel(
      code: _asString(json['code']),
      message: _asString(json['message']),
    );
  }

  final String? code;
  final String? message;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (code != null) 'code': code,
      if (message != null) 'message': message,
    };
  }
}

@immutable
class PreviewConversionModel {
  const PreviewConversionModel({
    required this.state,
    this.progress,
    this.engine,
    this.pollAfterMs,
    this.error,
  });

  factory PreviewConversionModel.fromJson(Map<String, dynamic> json) {
    return PreviewConversionModel(
      state: PreviewConversionState.fromWire(json['state']),
      progress: _asInt(json['progress']),
      engine: _asString(json['engine']),
      pollAfterMs: _asInt(json['poll_after_ms']),
      error: _parseMap(json['error'], PreviewConversionErrorModel.fromJson),
    );
  }

  final PreviewConversionState state;
  final int? progress;
  final String? engine;
  final int? pollAfterMs;
  final PreviewConversionErrorModel? error;

  int get effectivePollAfterMs =>
      pollAfterMs != null && pollAfterMs! > 0 ? pollAfterMs! : 2000;

  bool get isInProgress =>
      state == PreviewConversionState.queued ||
      state == PreviewConversionState.converting;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'state': state.wireName,
      if (progress != null) 'progress': progress,
      if (engine != null) 'engine': engine,
      if (pollAfterMs != null) 'poll_after_ms': pollAfterMs,
      if (error != null) 'error': error!.toJson(),
    };
  }
}

@immutable
class PreviewManifestModel {
  const PreviewManifestModel({
    required this.kind,
    this.renderer = 'builtin',
    this.mime,
    this.size,
    this.etag,
    this.modifiedAt,
    this.encoding,
    this.languageId,
    this.isBinary = false,
    this.supported = false,
    this.unsupported,
    this.modes,
    this.limits,
    this.artifacts = const PreviewArtifactsModel(),
    this.conversion,
    this.expiresAtMs,
    this.rawKind,
  });

  factory PreviewManifestModel.fromJson(Map<String, dynamic> json) {
    final rawKind = _asString(json['kind']);
    final modes = _asStringList(json['modes']);
    final renderer = _asString(json['renderer']);
    return PreviewManifestModel(
      kind: PreviewKind.fromWire(rawKind),
      rawKind: rawKind,
      renderer: (renderer == null || renderer.trim().isEmpty)
          ? 'builtin'
          : renderer.trim(),
      mime: _asString(json['mime']),
      size: _asInt(json['size']),
      etag: _asString(json['etag']),
      modifiedAt: _asString(json['modified_at']),
      encoding: _asString(json['encoding']),
      languageId: _asString(json['language_id']),
      isBinary: _asBool(json['is_binary']) ?? false,
      supported: _asBool(json['supported']) ?? false,
      unsupported: _parseMap(
        json['unsupported'],
        PreviewUnsupportedModel.fromJson,
      ),
      modes: modes == null || modes.isEmpty ? null : modes,
      limits: _parseMap(json['limits'], PreviewLimitsModel.fromJson),
      artifacts:
          _parseMap(json['artifacts'], PreviewArtifactsModel.fromJson) ??
          const PreviewArtifactsModel(),
      conversion: _parseMap(
        json['conversion'],
        PreviewConversionModel.fromJson,
      ),
      expiresAtMs: _asInt(json['expires_at_ms']),
    );
  }

  final PreviewKind kind;
  final String? rawKind;
  final String renderer;
  final String? mime;
  final int? size;
  final String? etag;
  final String? modifiedAt;
  final String? encoding;
  final String? languageId;
  final bool isBinary;
  final bool supported;
  final PreviewUnsupportedModel? unsupported;
  final List<String>? modes;
  final PreviewLimitsModel? limits;
  final PreviewArtifactsModel artifacts;
  final PreviewConversionModel? conversion;
  final int? expiresAtMs;

  String get kindWireName =>
      kind == PreviewKind.unknown ? (rawKind ?? 'unknown') : kind.wireName;

  bool get isBuiltinRenderer => renderer.isEmpty || renderer == 'builtin';

  bool get hasConversionInProgress => conversion?.isInProgress ?? false;

  bool get hasConversionFailed =>
      conversion?.state == PreviewConversionState.failed;

  int get maxLineChars => limits?.maxLineChars ?? 2000;

  /// 是否应按“不支持/二进制”占位卡处理（图片的 is_binary 是正常值）。
  bool get shouldShowUnsupportedCard {
    if (!supported) return true;
    if (isBinary && kind != PreviewKind.image) return true;
    if (kind == PreviewKind.unknown) return true;
    if (kind == PreviewKind.officeDoc ||
        kind == PreviewKind.officeSheet ||
        kind == PreviewKind.officeSlide ||
        kind == PreviewKind.cadDrawing ||
        kind == PreviewKind.pdf) {
      return true;
    }
    return false;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'kind': kindWireName,
      'renderer': renderer,
      if (mime != null) 'mime': mime,
      if (size != null) 'size': size,
      if (etag != null) 'etag': etag,
      if (modifiedAt != null) 'modified_at': modifiedAt,
      if (encoding != null) 'encoding': encoding,
      if (languageId != null) 'language_id': languageId,
      'is_binary': isBinary,
      'supported': supported,
      if (unsupported != null) 'unsupported': unsupported!.toJson(),
      if (modes != null) 'modes': modes,
      if (limits != null) 'limits': limits!.toJson(),
      'artifacts': artifacts.toJson(),
      if (conversion != null) 'conversion': conversion!.toJson(),
      if (expiresAtMs != null) 'expires_at_ms': expiresAtMs,
    };
  }
}
