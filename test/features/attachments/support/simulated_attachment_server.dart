import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

/// 已记录的单次 HTTP 请求（真实字节级捕获）。
class SimulatedRequest {
  SimulatedRequest(this.options, this.bodyBytes);

  final RequestOptions options;
  final Uint8List bodyBytes;

  String get method => options.method.toUpperCase();
  Uri get uri => options.uri;

  String? header(String name) {
    for (final entry in options.headers.entries) {
      if (entry.key.toLowerCase() == name.toLowerCase()) {
        return entry.value?.toString();
      }
    }
    return null;
  }

  String? query(String name) {
    final params = uri.queryParametersAll[name];
    if (params == null || params.isEmpty) return null;
    return params.first;
  }

  String get path => uri.path;
}

/// 模拟服务端附件行（严格对齐 Gateway `store_fs.go` 语义）。
class SimulatedAttachmentRow {
  SimulatedAttachmentRow({
    required this.clientFileId,
    this.expectedSize,
    this.fileName,
    this.mimeType,
    this.kind,
  });

  final String clientFileId;
  final List<int> bytes = <int>[];
  int? expectedSize;

  /// wire `upload_state`：uploading/stored/transferring/ready/failed/expired。
  String state = 'uploading';
  String? upstreamFileId;
  String? fileName;
  String? mimeType;
  String? kind;
  int transferringGetsLeft = 0;
  int transferGetsServed = 0;
  int? errorCode;
  String? errorMessage;
  bool errorRetryable = false;
}

class _ErrorBox {
  _ErrorBox(this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}

class _CancelledMarker {
  const _CancelledMarker();
}

/// 测试用 [HttpClientAdapter]：模拟真实 Gateway 附件存储状态机。
///
/// 严格实现：
/// - PUT 校验 `Upload-Offset == committedBytes.length`，不符返回 409 code 42014；
/// - `Upload-Length` / `expected_size` 达到才转 `stored`；
/// - 转存阶段按配置经若干次 GET `transferring` 后变 `ready` + `upstream_file_id`；
/// - GET 返回 `upload_offset` / `upload_state` / `error`；
/// - `/thumb` `/raw` 返回字节与 ETag；
/// - `POST /api/v1/files` multipart 直连上传；
/// - 可注入钩子模拟网络丢包、提交后响应丢失、超时等弱网场景。
class SimulatedAttachmentServer implements HttpClientAdapter {
  SimulatedAttachmentServer({
    this.token = 'test-token',
    this.requireAuth = false,
  });

  final Map<String, SimulatedAttachmentRow> rows =
      <String, SimulatedAttachmentRow>{};
  final Map<String, Uint8List> thumbs = <String, Uint8List>{};
  final List<SimulatedRequest> requests = <SimulatedRequest>[];

  String token;
  bool requireAuth;
  int maxBytes = 64 * 1024 * 1024;

  /// PUT 达到 expected_size 后，GET 需要经历多少次 `transferring` 才变 `ready`。
  int transferringGetsBeforeReady = 0;
  bool autoTransfer = true;

  /// 42014 冲突响应中是否在 `data` / `details` 放 `upload_offset`。
  bool mismatchOffsetInData = true;
  bool mismatchOffsetInDetails = false;

  int totalAppendedBytes = 0;
  int directUploadCount = 0;
  final List<String> directUploadFilenames = <String>[];
  final List<Uint8List> directUploadBodies = <Uint8List>[];

  /// PUT 前置钩子（抛异常 = 请求未到达服务端即失败）。
  FutureOr<void> Function(SimulatedRequest request)? onBeforePut;

  /// 返回非空 `ResponseBody` 可直接短路 PUT 处理。
  FutureOr<ResponseBody?> Function(SimulatedRequest request)? overridePut;

  /// PUT 正常处理后钩子（抛异常 = 服务端已提交但响应丢失）。
  FutureOr<ResponseBody> Function(
    SimulatedRequest request,
    ResponseBody normal,
  )?
  onAfterPut;

  /// PUT 处理前等待（用于并发/取消测试门控）。
  Future<void>? Function(SimulatedRequest request)? putGate;

  FutureOr<void> Function(SimulatedRequest request)? onBeforeGet;
  FutureOr<ResponseBody?> Function(
    SimulatedRequest request,
    SimulatedAttachmentRow row,
  )?
  overrideGet;

  FutureOr<void> Function(SimulatedRequest request)? onBeforeThumb;
  FutureOr<void> Function(SimulatedRequest request)? onBeforeRaw;

  List<SimulatedRequest> get putRequests =>
      requests.where((r) => r.method == 'PUT').toList(growable: false);

  List<SimulatedRequest> get statusGetRequests => requests
      .where(
        (r) =>
            r.method == 'GET' &&
            !r.path.endsWith('/thumb') &&
            !r.path.endsWith('/raw'),
      )
      .toList(growable: false);

  List<SimulatedRequest> get thumbRequests => requests
      .where((r) => r.method == 'GET' && r.path.endsWith('/thumb'))
      .toList(growable: false);

  List<SimulatedRequest> get rawRequests => requests
      .where((r) => r.method == 'GET' && r.path.endsWith('/raw'))
      .toList(growable: false);

  int get putCount => putRequests.length;
  int get statusGetCount => statusGetRequests.length;
  int get thumbRequestCount => thumbRequests.length;
  int get rawRequestCount => rawRequests.length;

  void seedPartial(
    String clientFileId,
    List<int> committedPrefix, {
    int? expectedSize,
    String state = 'uploading',
    String? upstreamFileId,
    String fileName = 'seeded.png',
    String mimeType = 'image/png',
    String kind = 'image',
  }) {
    final row = SimulatedAttachmentRow(
      clientFileId: clientFileId,
      expectedSize:
          expectedSize ??
          (committedPrefix.isNotEmpty ? committedPrefix.length : null),
      fileName: fileName,
      mimeType: mimeType,
      kind: kind,
    );
    row.bytes.addAll(committedPrefix);
    row.state = state;
    row.upstreamFileId = upstreamFileId;
    row.transferringGetsLeft = transferringGetsBeforeReady;
    rows[clientFileId] = row;
  }

  // ---------------------------------------------------------------------------
  // HttpClientAdapter
  // ---------------------------------------------------------------------------

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    var bytes = Uint8List(0);
    if (requestStream != null) {
      final builder = BytesBuilder(copy: false);
      await for (final chunk in requestStream) {
        builder.add(chunk);
      }
      bytes = builder.toBytes();
    }
    final req = SimulatedRequest(options, bytes);
    requests.add(req);

    final resultFuture = Future<ResponseBody>.sync(() => _handle(req)).then(
      (value) => value as Object?,
      onError: (Object error, StackTrace stackTrace) =>
          _ErrorBox(error, stackTrace),
    );
    if (cancelFuture != null) {
      final result = await Future.any<Object?>(<Future<Object?>>[
        resultFuture,
        cancelFuture.then<Object?>((_) => const _CancelledMarker()),
      ]);
      if (result is _CancelledMarker) {
        throw DioException.requestCancelled(
          requestOptions: options,
          reason: 'adapter cancelled',
        );
      }
      if (result is _ErrorBox) {
        Error.throwWithStackTrace(result.error, result.stackTrace);
      }
      return result as ResponseBody;
    }
    final awaited = await resultFuture;
    if (awaited is _ErrorBox) {
      Error.throwWithStackTrace(awaited.error, awaited.stackTrace);
    }
    return awaited as ResponseBody;
  }

  @override
  void close({bool force = false}) {}

  // ---------------------------------------------------------------------------
  // 路由
  // ---------------------------------------------------------------------------

  Future<ResponseBody> _handle(SimulatedRequest request) async {
    if (requireAuth && request.header('authorization') != 'Bearer $token') {
      return _json(401, <String, dynamic>{
        'code': 401,
        'msg': 'unauthorized',
        'data': null,
      });
    }
    final path = request.path;
    if (request.method == 'POST' && path == '/api/v1/files') {
      return _handleDirect(request);
    }
    const prefix = '/api/v1/attachments/';
    if (path.startsWith(prefix)) {
      final rest = path.substring(prefix.length);
      final segments = rest.split('/');
      final id = Uri.decodeComponent(segments.first);
      final action = segments.length > 1 ? segments[1] : '';
      if (request.method == 'PUT' && action.isEmpty) {
        return _handlePut(request, id);
      }
      if (request.method == 'GET' && action.isEmpty) {
        return _handleGet(request, id);
      }
      if (request.method == 'GET' && action == 'thumb') {
        return _handleThumb(request, id);
      }
      if (request.method == 'GET' && action == 'raw') {
        return _handleRaw(request, id);
      }
    }
    return _json(404, <String, dynamic>{
      'code': 404,
      'msg': 'not found',
      'data': null,
    });
  }

  Future<ResponseBody> _handlePut(SimulatedRequest request, String id) async {
    final gate = putGate?.call(request);
    if (gate != null) await gate;
    final before = onBeforePut;
    if (before != null) await before(request);
    final override = overridePut;
    if (override != null) {
      final overridden = await override(request);
      if (overridden != null) return overridden;
    }

    final offsetHeader = request.header('Upload-Offset');
    int? headerOffset;
    if (offsetHeader != null) {
      headerOffset = int.tryParse(offsetHeader.trim());
      if (headerOffset == null || headerOffset < 0) {
        return _json(400, <String, dynamic>{
          'code': 40001,
          'msg': 'invalid upload offset',
          'details': <String, dynamic>{'reason': 'INVALID_UPLOAD_OFFSET'},
        });
      }
    }
    final sizeRaw =
        request.query('expected_size') ?? request.header('Upload-Length');
    int? expectedSize;
    if (sizeRaw != null && sizeRaw.trim().isNotEmpty) {
      expectedSize = int.tryParse(sizeRaw.trim());
      if (expectedSize == null || expectedSize <= 0) {
        return _json(400, <String, dynamic>{
          'code': 40001,
          'msg': 'invalid expected_size',
          'details': <String, dynamic>{'reason': 'INVALID_EXPECTED_SIZE'},
        });
      }
      if (expectedSize > maxBytes) {
        return _json(413, <String, dynamic>{
          'code': 42008,
          'msg': 'upload too large',
          'data': null,
          'details': <String, dynamic>{
            'reason': 'UPLOAD_TOO_LARGE',
            'max_bytes': maxBytes,
          },
        });
      }
    }

    final body = request.bodyBytes;
    final fileName =
        request.query('name') ?? request.header('X-File-Name') ?? '';
    final mime =
        request.query('mime_type') ?? request.header('X-Mime-Type') ?? '';
    final kind = request.query('kind') ?? request.header('X-Kind') ?? '';

    final existing = rows[id];
    final exists = existing != null;
    final dbOffset = existing?.bytes.length ?? 0;
    final completeState =
        exists &&
        (existing.state == 'stored' ||
            existing.state == 'transferring' ||
            existing.state == 'ready');

    if (completeState) {
      if (headerOffset == null) {
        if (body.length != existing.bytes.length ||
            !_bytesEqual(body, existing.bytes)) {
          return _mismatch(id, dbOffset);
        }
        return _statusJson(existing);
      }
      if (headerOffset != 0 && headerOffset != dbOffset) {
        return _mismatch(id, dbOffset);
      }
      final allowEmpty = headerOffset == dbOffset;
      final matched =
          (allowEmpty && body.isEmpty) || _bytesEqual(body, existing.bytes);
      if (!matched) return _mismatch(id, dbOffset);
      return _statusJson(existing);
    }

    int startOffset;
    var needReset = false;
    if (headerOffset != null) {
      if (!exists) {
        if (headerOffset != 0) return _mismatch(id, 0);
        startOffset = 0;
      } else {
        if (headerOffset != dbOffset) return _mismatch(id, dbOffset);
        startOffset = dbOffset;
      }
    } else {
      if (exists && dbOffset > 0) needReset = true;
      startOffset = 0;
    }
    final effectiveExpected =
        expectedSize ?? (exists && !needReset ? existing.expectedSize : null);
    if (effectiveExpected != null && startOffset > effectiveExpected) {
      return _mismatch(id, dbOffset);
    }
    if (effectiveExpected != null && effectiveExpected > maxBytes) {
      return _json(413, <String, dynamic>{
        'code': 42008,
        'msg': 'upload too large',
        'data': null,
        'details': <String, dynamic>{'reason': 'UPLOAD_TOO_LARGE'},
      });
    }

    final row = existing ?? SimulatedAttachmentRow(clientFileId: id);
    if (!exists) rows[id] = row;
    if (exists && needReset) {
      row.bytes.clear();
      row.state = 'uploading';
      row.upstreamFileId = null;
      row.transferringGetsLeft = 0;
      row.transferGetsServed = 0;
    }
    if (effectiveExpected != null) row.expectedSize = effectiveExpected;
    if (fileName.isNotEmpty) row.fileName = fileName;
    if (mime.isNotEmpty) row.mimeType = mime;
    if (kind.isNotEmpty) row.kind = kind;
    row.errorCode = null;
    row.errorMessage = null;
    row.errorRetryable = false;

    final maxAllowed = effectiveExpected ?? maxBytes;
    final newLength = startOffset + body.length;
    if (newLength > maxAllowed) {
      if (newLength > maxBytes) {
        return _json(413, <String, dynamic>{
          'code': 42008,
          'msg': 'upload too large',
          'data': null,
          'details': <String, dynamic>{'reason': 'UPLOAD_TOO_LARGE'},
        });
      }
      return _json(400, <String, dynamic>{
        'code': 40001,
        'msg': 'upload body exceeds declared expected size',
        'details': <String, dynamic>{'reason': 'EXCEEDS_EXPECTED_SIZE'},
      });
    }

    row.bytes.addAll(body);
    totalAppendedBytes += body.length;
    final complete = effectiveExpected != null
        ? row.bytes.length == effectiveExpected
        : true;
    if (complete) {
      final digest = sha256.convert(row.bytes).toString();
      final want = request.header('X-Content-SHA256')?.trim() ?? '';
      if (want.isNotEmpty && want.toLowerCase() != digest) {
        row.bytes.clear();
        row.state = 'uploading';
        return _json(400, <String, dynamic>{
          'code': 40001,
          'msg': 'content sha256 mismatch',
          'details': <String, dynamic>{'reason': 'CHECKSUM_MISMATCH'},
        });
      }
      row.state = 'stored';
      row.transferringGetsLeft = transferringGetsBeforeReady;
      row.transferGetsServed = 0;
    } else {
      row.state = 'uploading';
    }

    final normal = _statusJson(row);
    final after = onAfterPut;
    if (after != null) return await after(request, normal);
    return normal;
  }

  Future<ResponseBody> _handleGet(SimulatedRequest request, String id) async {
    final before = onBeforeGet;
    if (before != null) await before(request);
    final row = rows[id];
    if (row == null) {
      return _json(404, <String, dynamic>{
        'code': 40404,
        'msg': 'attachment not found',
        'data': null,
        'details': <String, dynamic>{'reason': 'ATTACHMENT_NOT_FOUND'},
      });
    }
    final override = overrideGet;
    if (override != null) {
      final overridden = await override(request, row);
      if (overridden != null) return overridden;
    }
    if (row.state == 'stored' && autoTransfer) {
      row.state = 'transferring';
      row.transferringGetsLeft = transferringGetsBeforeReady;
      row.transferGetsServed = 0;
    }
    if (row.state == 'transferring') {
      if (row.transferringGetsLeft > 0) {
        row.transferringGetsLeft--;
        row.transferGetsServed++;
      } else {
        row.state = 'ready';
        row.upstreamFileId = 'up_${row.clientFileId}';
      }
    }
    return _statusJson(row);
  }

  Future<ResponseBody> _handleThumb(SimulatedRequest request, String id) async {
    final before = onBeforeThumb;
    if (before != null) await before(request);
    final bytes = thumbs[id];
    if (bytes == null) {
      return _json(404, <String, dynamic>{
        'code': 40404,
        'msg': 'thumbnail not available',
        'data': null,
        'details': <String, dynamic>{'reason': 'THUMBNAIL_UNAVAILABLE'},
      });
    }
    return ResponseBody.fromBytes(
      bytes,
      200,
      headers: <String, List<String>>{
        'content-type': <String>['image/jpeg'],
        'etag': <String>['"thumb-$id"'],
      },
    );
  }

  Future<ResponseBody> _handleRaw(SimulatedRequest request, String id) async {
    final before = onBeforeRaw;
    if (before != null) await before(request);
    final row = rows[id];
    if (row == null) {
      return _json(404, <String, dynamic>{
        'code': 40404,
        'msg': 'attachment not found',
        'data': null,
        'details': <String, dynamic>{'reason': 'ATTACHMENT_NOT_FOUND'},
      });
    }
    final bytes = Uint8List.fromList(row.bytes);
    return ResponseBody.fromBytes(
      bytes,
      200,
      headers: <String, List<String>>{
        'content-type': <String>[row.mimeType ?? 'application/octet-stream'],
        'etag': <String>['"raw-$id"'],
      },
    );
  }

  Future<ResponseBody> _handleDirect(SimulatedRequest request) async {
    final contentType = request.header('content-type') ?? '';
    if (!contentType.toLowerCase().startsWith('multipart/form-data')) {
      return _json(400, <String, dynamic>{
        'code': 40001,
        'msg': 'multipart required',
        'data': null,
      });
    }
    directUploadCount++;
    final latin = latin1.decode(request.bodyBytes);
    final fileField = latin.contains('name="file"');
    final filenameMatch = RegExp(r'filename="([^"]*)"').firstMatch(latin);
    final filename = filenameMatch?.group(1) ?? '';
    directUploadFilenames.add(filename);
    directUploadBodies.add(request.bodyBytes);
    if (!fileField) {
      return _json(400, <String, dynamic>{
        'code': 40001,
        'msg': 'missing file field',
        'data': null,
      });
    }
    final id = 'up_direct_$directUploadCount';
    return _json(200, <String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'id': id,
        'name': filename,
        'media_type': 'image/png',
        'size': request.bodyBytes.length,
        'created_at': '2026-12-30T00:00:00Z',
        'expires_at': '2026-12-31T00:00:00Z',
      },
    });
  }

  ResponseBody _statusJson(SimulatedAttachmentRow row) {
    final hasError = row.errorCode != null || row.errorMessage != null;
    final total =
        row.expectedSize ?? (row.bytes.isNotEmpty ? row.bytes.length : 0);
    final progress = row.state == 'uploading' && total > 0
        ? (row.bytes.length / total).clamp(0.0, 1.0).toDouble()
        : 1.0;
    return _json(200, <String, dynamic>{
      'code': 0,
      'msg': 'ok',
      'data': <String, dynamic>{
        'client_file_id': row.clientFileId,
        'size': total,
        'bytes_received': row.bytes.length,
        'upload_offset': row.bytes.length,
        'upload_state': row.state,
        if (row.upstreamFileId != null) 'upstream_file_id': row.upstreamFileId,
        if (row.upstreamFileId != null) 'file_id': row.upstreamFileId,
        if (row.fileName != null) 'name': row.fileName,
        if (row.mimeType != null) 'media_type': row.mimeType,
        if (row.kind != null) 'kind': row.kind,
        'upload_progress': progress,
        if (hasError)
          'error': <String, dynamic>{
            'code': row.errorCode ?? 500,
            'message': row.errorMessage ?? 'error',
            'retryable': row.errorRetryable,
          },
      },
    });
  }

  ResponseBody _mismatch(String id, int currentOffset) {
    final details = <String, dynamic>{'reason': 'UPLOAD_OFFSET_MISMATCH'};
    if (mismatchOffsetInDetails) {
      details['upload_offset'] = currentOffset;
    }
    final data = <String, dynamic>{'client_file_id': id};
    if (mismatchOffsetInData) {
      data['upload_offset'] = currentOffset;
    }
    return _json(409, <String, dynamic>{
      'code': 42014,
      'msg': 'upload offset mismatch',
      'data': data,
      'details': details,
    });
  }

  ResponseBody _json(int status, Map<String, dynamic> envelope) {
    return ResponseBody.fromString(
      jsonEncode(envelope),
      status,
      headers: <String, List<String>>{
        'content-type': <String>['application/json'],
      },
    );
  }

  bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
